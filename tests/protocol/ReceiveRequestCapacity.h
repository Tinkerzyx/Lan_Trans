// TEST ONLY. Production request construction with public fixture keys, no sends.
static void receiveRequestCapacity(const Fields &keys) {
    Context sender(keys.at("sender.private_blob")), recipient(keys.at("recipient.private_blob"));
    const int full = IPMSG_RSA_2048 | IPMSG_AES_256 | IPMSG_SIGN_SHA256 |
        IPMSG_PACKETNO_IV | IPMSG_ENCODE_BASE64;
    sender.cfg.pub[KEY_2048].SetCapa(full);
    recipient.cfg.pub[KEY_2048].SetCapa(full);
    sender.cfg.priorityHosts.Enable(THosts::NAME, true);
    recipient.cfg.priorityHosts.Enable(THosts::NAME, true);
    struct Cleanup { ~Cleanup() { MsgMng::WSockCleanup(); } } cleanup;
    MsgMng a(Addr("127.0.0.1"), 0, &sender.cfg), b(Addr("127.0.0.1"), 0, &recipient.cfg);
    require(a.GetStatus() && b.GetStatus(), "Initialize isolated request contexts");
    auto local = MsgMng::GetLocalHost();
    strncpyz(local->u.userName, ("LT3-" + std::string(64, 'a')).c_str(), sizeof(local->u.userName));
    strncpyz(local->u.hostName, "CAPACITY-LOCAL", sizeof(local->u.hostName));

    auto peer = new Host;
    peer->hostSub = *local;
    strncpyz(peer->hostSub.u.userName, ("LT3-" + std::string(64, 'b')).c_str(), sizeof(peer->hostSub.u.userName));
    strncpyz(peer->hostSub.u.hostName, "CAPACITY-PEER", sizeof(peer->hostSub.u.hostName));
    peer->hostStatus = IPMSG_CAPUTF8OPT | IPMSG_CAPFILEENCOPT;
    peer->pubKey = recipient.cfg.pub[KEY_2048];
    require(sender.cfg.priorityHosts.AddHost(peer), "Store synthetic peer key in in-memory priority hosts");
    auto verifier = new Host;
    verifier->hostSub = *local;
    verifier->pubKey = sender.cfg.pub[KEY_2048];
    require(recipient.cfg.priorityHosts.AddHost(verifier), "Store synthetic request signing key");

    const int cap = MsgMng::RECV_REQUEST_CAPACITY;
    require(cap == MAX_UDPBUF, "Receive request capacity must match the encoder contract");
    auto guarded = [](const Bytes &bytes, size_t capacity, size_t written) {
        return std::all_of(bytes.begin(), bytes.begin() + 16, [](BYTE c) { return c == 0xa5; }) &&
            std::all_of(bytes.begin() + 16 + written, bytes.begin() + 16 + capacity + 16,
                [](BYTE c) { return c == 0xa5; });
    };
    int cases = 0;
    for (int state = 0; state < 3; ++state) {
        const bool base64 = state == 0;
        peer->pubKey.SetCapa(base64 ? full : full & ~IPMSG_ENCODE_BASE64);
        if (state == 2) {
            // Existing authenticated 2048-bit key retains its prior capability
            // in CheckVerify even when a new signed message advertises base64.
            auto offer = message(false);
            offer.put_str("UID", peer->hostSub.u.userName);
            require(b.SignIPDict(&offer), "Sign current capability with fixture key");
            MsgBuf incoming;
            incoming.hostSub = peer->hostSub;
            incoming.ipdict = offer;
            require(a.CheckVerify(&incoming, &incoming.ipdict), "Authenticate message with an existing peer key");
            require(!(peer->pubKey.Capa() & IPMSG_ENCODE_BASE64), "Cached capability scenario was not retained");
        }
        int previousLength = 0;
        for (int fileSize : {0, 900}) {
            // FS and file content are not serialized in a receive request.
            // Empty and synthetic-JSON offers use the same packet/FI here.
            FileInfo file(0x123);
            file.SetSize(fileSize);
            file.SetAttr(IPMSG_FILE_REGULAR);
            file.SetFname(fileSize ? "synthetic-900.json" : "empty.bin");
            const ULONG packetNo = 0x12345678;
            const ULONG command = IPMSG_GETDIRFILES | IPMSG_UTF8OPT | IPMSG_ENCRYPTOPT | IPMSG_ENCFILEOPT;
            const std::string body = "34567890:" + std::string("123:900000:") + std::string(64, '0') + ":12345678";
            std::vector<char> plain(body.begin(), body.end()); plain.push_back(0);
            Bytes storage(size_t(cap) + 32, 0xa5);
            char *out = reinterpret_cast<char *>(storage.data() + 16);
            int length = -1;
            require(a.MakeRecvPacket(peer, packetNo, command, plain.data(), out, cap, &length), "Production receive packet construction");
            require(length > 0 && length <= cap && size_t(length) == strlen(out) + 1, "Complete request must include exactly its NUL");
            require(guarded(storage, cap, length), "Request output crossed its capacity or wrote beyond its NUL");
            if (previousLength) require(previousLength == length, "File bytes incorrectly changed request wire length");
            previousLength = length;

            std::vector<char> frame(out, out + length);
            MsgBuf decoded;
            require(b.ResolveMsg(frame.data(), length, &decoded), "Parse actual v1 request");
            decoded.hostSub.addr = verifier->hostSub.addr;
            decoded.hostSub.portNo = verifier->hostSub.portNo;
            UINT actualCapa = 0, log = 0;
            require(b.DecryptMsg(&decoded, &actualCapa, &log), "Decrypt actual receive request");
            require((log & LOG_SIGN2_OK) && !(log & (LOG_SIGN_ERR | LOG_SIGN_NOKEY)), "Request SHA256 signature must verify");
            require(bool(actualCapa & IPMSG_ENCODE_BASE64) == base64, "Request encoding differs from negotiated peer capability");
            require(std::string(decoded.msgBuf.s()) == body, "Decrypted request fields were truncated or altered");

            Bytes shortBuffer(size_t(length) + 32, 0xa5);
            int rejectedLength = 99;
            require(!a.MakeRecvPacket(peer, packetNo, command, plain.data(),
                reinterpret_cast<char *>(shortBuffer.data() + 16), size_t(length - 1), &rejectedLength),
                "One-byte-short output must be rejected");
            require(rejectedLength == 0 && shortBuffer[16] == 0 && guarded(shortBuffer, size_t(length), 1),
                "Short output failure must not publish a partial request");

            Bytes exact(size_t(length) + 32, 0xa5);
            int exactLength = 0;
            require(a.MakeRecvPacket(peer, packetNo, command, plain.data(),
                reinterpret_cast<char *>(exact.data() + 16), size_t(length), &exactLength) && exactLength == length,
                "Exactly sufficient output capacity must succeed");
            require(guarded(exact, size_t(length), size_t(length)), "Exact output crossed its boundary");
            if (!base64) {
                require(length > MAX_BUF, "Hex request must prove former 1024-byte capacity insufficient");
                Bytes former(size_t(MAX_BUF) + 32, 0xa5);
                int formerLength = 7;
                require(!a.MakeRecvPacket(peer, packetNo, command, plain.data(),
                    reinterpret_cast<char *>(former.data() + 16), MAX_BUF, &formerLength),
                    "Former capacity must be safely rejected, not overrun");
                require(formerLength == 0 && former[16] == 0 && guarded(former, MAX_BUF, 1),
                    "Former capacity check wrote a partial packet or corrupted guard bytes");
            }
            std::cout << "PASS receive request state=" << (state == 0 ? "base64" : state == 1 ? "hex" : "cached-hex")
                << " file_bytes=" << file.Size() << " wire_bytes_with_nul=" << length
                << " capacity=" << cap << " signature=SHA256_OK exact/short/guards=OK\n";
            ++cases;
        }
    }
    peer->pubKey.SetCapa(full & ~IPMSG_ENCODE_BASE64);
    std::string longest(MAX_PATH_U8 - 1, 'a');
    std::vector<char> longBody(longest.begin(), longest.end()); longBody.push_back(0);
    strncpyz(local->u.userName, std::string(MAX_NAMEBUF - 1, 'u').c_str(), sizeof(local->u.userName));
    strncpyz(local->u.hostName, std::string(MAX_NAMEBUF - 1, 'h').c_str(), sizeof(local->u.hostName));
    Bytes storage(size_t(cap) + 32, 0xa5);
    int length = 0;
    const ULONG command = IPMSG_GETDIRFILES | IPMSG_UTF8OPT | IPMSG_ENCRYPTOPT | IPMSG_ENCFILEOPT;
    require(a.MakeRecvPacket(peer, 0xffffffffUL, command, longBody.data(),
        reinterpret_cast<char *>(storage.data() + 16), cap, &length), "Maximum bounded ASCII body/header construction");
    // 779-byte body + NUL -> at most 784 CBC bytes; hex key/signature
    // each 512 chars. 8 hex capability chars, 3 colons and NUL = 12.
    const int envelopeBound = 784 * 2 + 512 * 2 + 12;
    const int headerBound = 1 + 10 + 2 * (MAX_NAMEBUF - 1) + 10 + 5;
    require(length <= envelopeBound + headerBound && length <= cap && guarded(storage, cap, length),
        "Maximum request exceeded the header/envelope bound");
    std::cout << "PASS bounded maximum request wire_bytes_with_nul=" << length
        << " envelope_bound=" << envelopeBound << " header_bound=" << headerBound << " capacity=" << cap << '\n';
    std::vector<char> overlong(MAX_PATH_U8 + 1, 'a'); overlong.back() = 0;
    require(!a.MakeRecvPacket(peer, 1, command, overlong.data(), reinterpret_cast<char *>(storage.data() + 16), cap, &length)
        && length == 0, "Overlong body must be rejected before construction");
    peer->pubKey.SetCapa(0);
    char body[] = "1:1:";
    require(!a.MakeRecvPacket(peer, 1, command, body, reinterpret_cast<char *>(storage.data() + 16), cap, &length)
        && length == 0 && storage[16] == 0, "Unsupported crypto must fail without a partial request");
    std::cout << "PASS " << cases << " production empty/900-byte request cases, cached key, safe former-capacity rejection; no files sent\n";
}

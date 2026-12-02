// TEST ONLY: public fixture keys and production encoders; never sends packets.
#include "../../core/FileCapabilities.h"
static void capabilityReference(const Fields &keys, const char *path) {
    Context sender(keys.at("sender.private_blob")), recipient(keys.at("recipient.private_blob"));
    for(auto *c:{&sender,&recipient}) {
        c->cfg.pub[KEY_1024].SetCapa(IPMSG_RSA_1024|IPMSG_BLOWFISH_128|IPMSG_PACKETNO_IV|IPMSG_ENCODE_BASE64);
        c->cfg.pub[KEY_2048].SetCapa(IPMSG_RSA_2048|IPMSG_AES_256|IPMSG_SIGN_SHA1|IPMSG_SIGN_SHA256|IPMSG_PACKETNO_IV|IPMSG_NOENC_FILEBODY|IPMSG_ENCODE_BASE64);
    }
    require(sender.cfg.GetCapa()==0x65920006,"SetupRSAKey capability model changed");
    std::ofstream out(path,std::ios::binary);require(bool(out),"Open capability vectors");
    out<<"# Public TEST keys; in-memory production encoders, NOT a capture.\n";
    auto text=[&](const std::string &name,const std::string &value){emit(out,name,Bytes(value.begin(),value.end()));};
    text("local.capa","65920006");
    // Same body formatting as TMainWin::MsgGetPubKey; no Send()/window invocation.
    char answer[1024];sprintf(answer,"%X:%X-",sender.cfg.GetCapa(),sender.cfg.pub[KEY_2048].Exponent());
    bin2hexstr_revendian(sender.cfg.pub[KEY_2048].Key(),sender.cfg.pub[KEY_2048].KeyLen(),answer+strlen(answer));
    text("v1.answer-body",answer);
    struct Cleanup { ~Cleanup(){MsgMng::WSockCleanup();} } cleanup;
    MsgMng a(Addr("127.0.0.1"),0,&sender.cfg,&sender.cfg.priorityHosts),b(Addr("127.0.0.1"),0,&recipient.cfg,&recipient.cfg.priorityHosts);
    require(a.GetStatus()&&b.GetStatus(),"Isolated loopback encoder contexts");
    auto signedMessage=message(false);require(a.SignIPDict(&signedMessage),"Production signed EC");
    emit(out,"modern.signed",pack(signedMessage));
    IPDict envelope;require(a.EncIPDict(&signedMessage,&recipient.cfg.pub[KEY_2048],&envelope),"Production modern EF");
    emit(out,"modern.envelope",pack(envelope));
    sender.cfg.priorityHosts.Enable(THosts::NAME,true);recipient.cfg.priorityHosts.Enable(THosts::NAME,true);
    auto local=MsgMng::GetLocalHost();
    strncpyz(local->u.userName,("LT3-"+std::string(64,'a')).c_str(),sizeof(local->u.userName));
    strncpyz(local->u.hostName,"CAPABILITY-TEST",sizeof(local->u.hostName));
    auto peer=new Host;peer->hostSub=*local;
    strncpyz(peer->hostSub.u.userName,("LT3-"+std::string(64,'b')).c_str(),sizeof(peer->hostSub.u.userName));
    peer->pubKey=recipient.cfg.pub[KEY_2048];require(sender.cfg.priorityHosts.AddHost(peer),"Test recipient cache");
    auto verifier=new Host;verifier->hostSub=*local;verifier->pubKey=sender.cfg.pub[KEY_2048];
    require(recipient.cfg.priorityHosts.AddHost(verifier),"Test signing cache");
    for(bool base64:{true,false}) for(ULONG mode:{ULONG(IPMSG_GETFILEDATA),ULONG(IPMSG_GETDIRFILES)}) {
        peer->pubKey.SetCapa(recipient.cfg.pub[KEY_2048].Capa() & (base64?~0:~IPMSG_ENCODE_BASE64));
        const ULONG packet=0x12345678;
        const std::string body=std::string("34567890:123:")+(mode==IPMSG_GETFILEDATA?"0:":"")+"900000:"+std::string(64,'0')+":12345678";
        std::vector<char> input(body.begin(),body.end());input.push_back(0);
        Bytes storage(MsgMng::RECV_REQUEST_CAPACITY);int n=0;
        require(a.MakeRecvPacket(peer,packet,mode|IPMSG_UTF8OPT|IPMSG_ENCRYPTOPT|IPMSG_ENCFILEOPT,input.data(),reinterpret_cast<char*>(storage.data()),storage.size(),&n),"Production file request");
        storage.resize(n);
        const std::string prefix=std::string(base64?"base64.":"hex.")+(mode==IPMSG_GETFILEDATA?"60.":"62.");
        emit(out,prefix+"wire",storage);text(prefix+"body",body);
        auto copy=storage;MsgBuf decoded;require(b.ResolveMsg(reinterpret_cast<char*>(copy.data()),n,&decoded),"Parse request");
        decoded.hostSub.addr=verifier->hostSub.addr;decoded.hostSub.portNo=verifier->hostSub.portNo;
        UINT capa=0,log=0;require(b.DecryptMsg(&decoded,&capa,&log)&&(log&LOG_SIGN2_OK),"Production request signature/decrypt");
        require(capa==(base64?0x41900004u:0x40900004u)&&std::string(decoded.msgBuf.s())==body,"Request suite/body");
    }
    // Public TEST-only branch audit: exercise the production encoder with
    // fresh/stale peer capabilities. These are not captured user requests.
    *MsgMng::GetLocalHostA()=*MsgMng::GetLocalHost();
    struct AuditCase {const char *name;ULONG options,crypto,offer;};
    const AuditCase cases[]={
        {"fresh",0x03e40000,0x41d00004,0x00e00120},
        {"stale-key",0x03e40000,0x40500004,0x00e00120},
        {"stale-presence",0x03c00000,0x41d00004,0x00e00120},
        {"no-utf8",0x03e40000,0x41d00004,0x00600120},
        {"fresh-hex",0x03e40000,0x40d00004,0x00e00120}
    };
    for(const auto &test:cases) {
        peer->pubKey.SetCapa(test.crypto);
        ULONG command=IPMSG_GETFILEDATA;
        Host *encryptHost=nullptr;
        std::string body="34567890:123:";
        // recvdlg.cpp StartRecvFile predicates for a known LT3 ordinary file.
        if(test.options&IPMSG_CAPFILEENCOPT) {
            command=IPMSG_GETDIRFILES|IPMSG_ENCRYPTOPT;encryptHost=peer;
            const ULONG capa=test.crypto&sender.cfg.GetCapa();
            if((capa&IPMSG_AES_256)&&(capa&IPMSG_PACKETNO_IV)&&
                (capa&(IPMSG_SIGN_SHA1|IPMSG_SIGN_SHA256))) {
                command|=IPMSG_ENCFILEOPT;
                body+="900000:"+std::string(64,'0')+":12345678";
            }
        } else body+="0:";
        if(test.offer&IPMSG_UTF8OPT)command|=IPMSG_UTF8OPT;
        Bytes wire(MsgMng::RECV_REQUEST_CAPACITY);int n=0;
        std::vector<char> input(body.begin(),body.end());input.push_back(0);
        require(a.MakeRecvPacket(encryptHost,0x12345678,command,input.data(),
            reinterpret_cast<char*>(wire.data()),wire.size(),&n),"Audit production request");
        wire.resize(n);const std::string prefix=std::string("audit.")+test.name+".";
        emit(out,prefix+"wire",wire);text(prefix+"body",body);
        for(auto pair:{std::make_pair("options",test.options),std::make_pair("crypto",test.crypto),
            std::make_pair("offer",test.offer),std::make_pair("command",command)}) {
            char hex[32];sprintf(hex,"%08x",pair.second);text(prefix+pair.first,hex);
        }
    }
    // Exercise the real signed-IPDict receive path with a restored old suite.
    // A valid same-key modern message need not refresh its legacy key cache.
    verifier->pubKey.SetCapa(0x40500004);
    BYTE serialized[1024];int serializedLength=verifier->pubKey.Serialize(serialized,sizeof(serialized));
    require(serializedLength>0,"Serialize public TEST cache");
    PubKey restored;require(restored.DeSerialize(serialized,serializedLength),"Restore public TEST cache");
    verifier->pubKey=restored;
    auto advertised=message(false);advertised.put_str("HID",local->u.hostName);
    require(a.SignIPDict(&advertised),"Sign new advertised capabilities");
    IPDict advertisedEnvelope;
    require(a.EncIPDict(&advertised,&recipient.cfg.pub[KEY_2048],&advertisedEnvelope),"Seal advertised capabilities");
    auto received=pack(advertisedEnvelope);auto receivedCopy=received;
    MsgBuf observed;observed.hostSub=verifier->hostSub;
    require(b.ResolveMsg(reinterpret_cast<char*>(receivedCopy.data()),int(receivedCopy.size()),&observed),"Resolve production signed capability message");
    require(observed.signMode==MsgBuf::SIGN_OK,"Verify known TEST peer signature");
    int64 declared=0;require(observed.ipdict.get_int("EC",&declared)&&declared==0x65920006,"Read authenticated new suite");
    require(verifier->pubKey.Capa()==0x40500004,"Known peer retains old legacy capability cache");
    emit(out,"cache.signed-new-capabilities",received);
    text("cache.authenticated-ec","65920006");text("cache.restored-capa","40500004");text("cache.after-receive-capa","40500004");
    // The repair uses authenticated, same-key file-only authority per offer,
    // leaving the old global cache and unrelated chat EC untouched.
    auto fileMessage=message(false);fileMessage.put_str("HID",local->u.hostName);
    fileMessage.put_int("FLG",0xe00100);
    IPDictList fileList;auto metadata=std::make_shared<IPDict>();
    metadata->put_int("FI",0x123);metadata->put_str("FN","fixture.json");metadata->put_int("FS",900);
    metadata->put_int("MT",0);metadata->put_int("FA",IPMSG_FILE_REGULAR);fileList.push_back(metadata);
    fileMessage.put_dict_list("FILE",fileList);
    auto receiveSigned=[&](IPDict value,bool foreignSource=false){
        value.put_str("HID",local->u.hostName);
        require(a.SignIPDict(&value),"Sign scoped file capabilities");IPDict envelope;
        require(a.EncIPDict(&value,&recipient.cfg.pub[KEY_2048],&envelope),"Seal scoped file offer");
        auto wire=pack(envelope);MsgBuf received;received.hostSub=verifier->hostSub;
        if(foreignSource)received.hostSub.addr=Addr("127.0.0.2");
        require(b.ResolveMsg(reinterpret_cast<char*>(wire.data()),int(wire.size()),&received),"Receive scoped signed offer");
        return received;
    };
    auto fileReceived=receiveSigned(fileMessage);PubKey selected;
    verifier->hostStatus=0x03e40000;verifier->active=true;
    require(lt_file_caps::Prepare(fileReceived,verifier,selected),"Authenticated same-key file authority repairs old cache selection");
    require(verifier->pubKey.Capa()==0x40500004&&selected.Capa()==0x65920006,"Scoped selection does not overwrite global cache");
    require(lt_file_caps::Current(fileReceived,verifier,selected,1,120000),"Offer valid before boundary");
    auto foreignReceived=receiveSigned(fileMessage,true);PubKey foreignSelected;
    require(foreignReceived.signMode==MsgBuf::SIGN_OK&&!foreignReceived.knownFileSource&&!lt_file_caps::Prepare(foreignReceived,verifier,foreignSelected),"Valid signature from unbound source cannot prepare even after legacy source rebind");
    ++verifier->fileCapabilityEpoch;
    require(!lt_file_caps::Current(fileReceived,verifier,selected,1,2),"Restored capability cannot revive revoked epoch");
    --verifier->fileCapabilityEpoch;
    require(!lt_file_caps::Current(fileReceived,verifier,selected,1,120001),"Offer expires at 120 seconds");
    require(!lt_file_caps::Current(fileReceived,verifier,selected,1,2,true),"Cancellation cannot revive offer");
    verifier->hostStatus&=~IPMSG_CAPFILEENCOPT;
    require(!lt_file_caps::Current(fileReceived,verifier,selected,1,2),"Real capability withdrawal revokes lease");verifier->hostStatus|=IPMSG_CAPFILEENCOPT;
    auto originalSource=fileReceived.hostSub;fileReceived.hostSub.addr=Addr("127.0.0.2");
    require(!lt_file_caps::Prepare(fileReceived,verifier,selected),"Source mismatch cannot prepare");fileReceived.hostSub=originalSource;
    PubKey wrong=recipient.cfg.pub[KEY_2048];
    require(!lt_file_caps::Current(fileReceived,verifier,wrong,1,2),"Different key cannot use offer");
    require(!lt_file_caps::LegacyReplyMatches(verifier,originalSource,wrong.Key(),wrong.KeyLen(),wrong.Exponent()),"Unsigned foreign key reply rejected");
    for(int i=0;i<6;i++){auto chat=receiveSigned(message(false));PubKey unused;
        require(!lt_file_caps::Prepare(chat,verifier,unused),"Chat capability is not file authority");
        require(lt_file_caps::Current(fileReceived,verifier,selected,1,2),"Chat/file alternation preserves scoped file authority");}
    auto unauthenticated=fileReceived;unauthenticated.signMode=MsgBuf::SIGN_NG;
    require(!lt_file_caps::Prepare(unauthenticated,verifier,wrong),"Unverified capability cannot prepare");
    auto full2048=sender.cfg.pub[KEY_2048].Capa(),full1024=sender.cfg.pub[KEY_1024].Capa();
    sender.cfg.pub[KEY_1024].SetCapa(0);sender.cfg.pub[KEY_2048].SetCapa(0x40500004);auto downgrade=receiveSigned(fileMessage);
    require(!lt_file_caps::Prepare(downgrade,verifier,wrong),"Authenticated file downgrade cannot be ORed with old capability");
    sender.cfg.pub[KEY_2048].SetCapa(full2048);sender.cfg.pub[KEY_1024].SetCapa(full1024);
    auto reverseOffer=fileMessage;reverseOffer.put_str("UID",peer->hostSub.u.userName);reverseOffer.put_str("HID",peer->hostSub.u.hostName);
    require(b.SignIPDict(&reverseOffer),"Sign actual recipient file offer");IPDict reverseEnvelope;
    require(b.EncIPDict(&reverseOffer,&sender.cfg.pub[KEY_2048],&reverseEnvelope),"Seal actual recipient file offer");
    auto reverseWire=pack(reverseEnvelope);MsgBuf reverseReceived;reverseReceived.hostSub=peer->hostSub;
    require(a.ResolveMsg(reinterpret_cast<char*>(reverseWire.data()),int(reverseWire.size()),&reverseReceived),"Actual sender receives recipient file authority");
    PubKey reverseSelected;peer->hostStatus=0x03e40000;peer->active=true;
    require(lt_file_caps::Prepare(reverseReceived,peer,reverseSelected),"Prepare actual recipient file authority");
    Host repaired;repaired.hostSub=peer->hostSub;repaired.pubKey=reverseSelected;repaired.hostStatus=0x03e40000;
    std::string repairedBody="34567890:123:900000:"+std::string(64,'0')+":12345678";
    std::vector<char> repairedInput(repairedBody.begin(),repairedBody.end());repairedInput.push_back(0);
    Bytes repairedWire(MsgMng::RECV_REQUEST_CAPACITY);int repairedLength=0;
    require(a.MakeRecvPacket(&repaired,0x12345678,0xc00862,repairedInput.data(),reinterpret_cast<char*>(repairedWire.data()),repairedWire.size(),&repairedLength),"Actual repaired request generator");
    repairedWire.resize(repairedLength);emit(out,"audit.repaired.wire",repairedWire);text("audit.repaired.body",repairedBody);
    text("audit.repaired.command","00c00862");
    text("repair.global-cache","40500004");text("repair.selected-capa","65920006");
    std::cout<<"PASS per-offer authenticated capabilities: old cache repaired, chat/downgrade/key/source/cancel/expiry rejected\n";
    std::map<int,unsigned> attempts;
    require(lt_file_caps::TakeAttempt(attempts,1)&&lt_file_caps::TakeAttempt(attempts,2)&&
        lt_file_caps::TakeAttempt(attempts,1)&&lt_file_caps::TakeAttempt(attempts,2)&&
        !lt_file_caps::TakeAttempt(attempts,1)&&!lt_file_caps::TakeAttempt(attempts,2),"Interleaved files cannot reset per-file attempt budget");
    for(unsigned i=0;i<200;i++)lt_transfer::Record(lt_transfer::Selected,i,1,0xc00862);
    auto traces=lt_transfer::SnapshotXml();size_t traceCount=0,traceAt=0;
    while((traceAt=traces.find("<trace ",traceAt))!=std::string::npos){++traceCount;++traceAt;}
    require(traceCount==128&&traces.find("LT3-")==std::string::npos,"Native numeric diagnostic ring bounded under pressure");
    auto lostAt=traces.find("dropped=\"");require(lostAt!=std::string::npos&&strtoull(traces.c_str()+lostAt+9,nullptr,10)>=72,"Native ring overwrite count explicit");
    out.flush();require(bool(out),"Write vectors");
    std::cout<<"PASS capability EC/EF and four production file request vectors; no packets sent\n";
}

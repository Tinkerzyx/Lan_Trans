"""Windows recvdlg capability selection driven by actual Mac discovery output.

The predicates mirror recvdlg.cpp::StartRecvFile and msgmng.cpp::MakeEncryptMsg;
this is an independent Python oracle, not execution of the Windows binary.
The resulting CBC request is consumed by the real Mac parser/grant/CTR sender.
"""
from OriginalCoreLegacyFileOracle import LegacyFileOracle


def windows_request(options, crypto):
    # Known LT3 identity/key, ordinary file, encrypt-body policy enabled.
    command = 0x60
    if options & 0x00040000:
        command = 0x62 | 0x00400000
        if crypto & 0x00900000 == 0x00900000 and crypto & 0x40000000:
            command |= 0x800
    if options & 0x00800000:
        command |= 0x00800000
    return command, crypto & 0x41900004


class WindowsFileOracle(LegacyFileOracle):
    def __init__(self, peer):
        super().__init__(peer)
        self.options = 0
        self.crypto = 0
        # Pin the observed failure and the independent second omission.
        assert windows_request(0x03c00001, 0x40500004)[0] == 0x800060
        assert not windows_request(0x03e40001, 0x40500004)[0] & 0x800

    def observe(self, packet):
        fields = packet.split(b':', 5)
        command = int(fields[4])
        if command & 255 in (1, 3, 4):
            self.options = command & ~255
        elif command & 255 == 0x73:
            self.crypto = int(fields[5].split(b':')[0], 16)

    def download(self, offer):
        # FILEATTACH gates Windows EngineService before any ordinary send;
        # CAPFILEENC and PACKETNO_IV gate Windows's encrypted receive request.
        assert self.options & 0x00200000, 'actual Mac presence omits FILEATTACH'
        command, suite = windows_request(self.options, self.crypto)
        assert command & 0xc008ff == 0xc00862, 'actual Mac capabilities select incompatible Windows request'
        assert suite == 0x41900004, 'actual Mac crypto reply must select supported CBC/packet-IV/SHA256'
        super().download(offer)

    def request(self, body, packet, mode, encoding, **kwargs):
        request = super().request(body, packet, mode, encoding, **kwargs)
        if mode == 0x62:
            command, _ = windows_request(self.options, self.crypto)
            fields = request.split(b':', 5)
            fields[4] = str(command).encode()
            request = b':'.join(fields)
        return request

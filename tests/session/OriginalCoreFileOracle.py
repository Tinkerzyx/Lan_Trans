"""Independent Python file peer for the live original-core Swift adapter.

Only temporary test identities, paths and loopback endpoints. Reuses the existing
protocol oracle's framing/signature primitives, never the product file codec.
"""
import os
import socket
import time
from ChatPeerTests import LOCAL, REMOTE, pack, parse, open_envelope, Cipher, algorithms, modes, padding, hashes


class FileOracle:
    payload = b'online-save-data!'
    names = ['core-reject.bin', 'core-save.bin', 'core-existing.bin', 'core-reconnect.bin', 'checked-reject.bin', 'checked-save.bin', 'checked-queued.bin', 'checked-reuse.bin']
    triggers = ['ready-incoming', 'rejected-incoming', 'saved-incoming', 'ready-reconnected', 'checked-incoming', 'checked-rejected', 'checked-saved', 'checked-reused']

    def __init__(self, peer, root):
        self.peer, self.root = peer, root
        self.stage, self.wire, self.last_send, self.saved = -1, None, 0, 0
        self.server = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        self.server.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        self.server.bind(peer.sock.getsockname())
        self.server.listen(1)
        self.server.setblocking(False)

    def offer(self, packet=None):
        offer = 0x773300 + self.stage if packet is None else packet
        item = pack([(b'FI', b'42'), (b'FN', self.names[self.stage].encode()),
                     (b'FS', f'{getattr(self,"expected_total",0) if getattr(self,"directory",False) else len(self.payload):x}'.encode()), (b'MT', b'123'), (b'FA', getattr(self,'attribute',b'2' if getattr(self,"directory",False) else b'1'))])
        bare = item[item.index(b':', 4) + 1:-2]
        entries = [(b'VER', b'3'), (b'PKT', f'{offer:x}'.encode()), (b'UID', REMOTE.encode()),
                   (b'HID', b'Independent file peer'), (b'CMD', b'20'), (b'FLG', b'e00100'),
                   (b'BODY', b''), (b'FILE', f'{len(bare):x}:'.encode() + bare)]
        numbers = self.peer.key.public_key().public_numbers()
        entries += [(b'PUBE', b'10001'), (b'PUBN', numbers.n.to_bytes(256, 'big')),
                    (b'EF', b'40000000'), (b'EC', b'41d00004')]
        signed = pack(entries + [(b'SIGN', self.peer.key.sign(pack(entries), padding.PKCS1v15(), hashes.SHA256()))])
        key, iv = os.urandom(32), os.urandom(16)
        encoder = Cipher(algorithms.AES(key), modes.CTR(iv)).encryptor()
        return pack([(b'EF', b'500004'), (b'EI', iv),
                     (b'EK', self.peer.public.encrypt(key, padding.PKCS1v15())),
                     (b'EB', encoder.update(signed) + encoder.finalize())])

    def pump(self):
        if self.stage + 1 < len(self.triggers) and (self.root / self.triggers[self.stage + 1]).exists():
            self.stage += 1
            self.wire, self.last_send = self.offer(), 0
        if self.stage == 2 and (self.root / 'existing-finished').exists():
            self.wire = None
        if self.stage == 6 and (self.root / 'checked-revoke').exists():self.wire = None
        now = time.monotonic()
        if self.wire is not None and now - self.last_send >= .3:
            self.peer.sock.sendto(self.wire, self.peer.target)
            self.last_send = now
            if self.stage == 6:(self.root / "checked-queued-sent").touch()
        if (self.root / "directory-start").exists():return
        try:
            connection, source = self.server.accept()
        except BlockingIOError:
            return
        with connection:
            assert source[0] == '127.0.0.1' and self.stage in (1, 3, 5, 7), 'unauthorized TCP request'
            marker = {1:'save-authorized',3:'reconnect-authorized',5:'checked-save-authorized',7:'checked-reuse-authorized'}[self.stage]
            assert (self.root / marker).exists(), 'TCP opened before explicit Save'
            connection.settimeout(3)
            frame = bytearray()
            while True:
                chunk = connection.recv(1)
                assert chunk and len(frame) < 60000, 'bounded complete TCP frame required'
                frame.extend(chunk)
                colon = frame.find(b':', 4)
                if frame.startswith(b'IP2:') and colon > 0 and len(frame) == colon + 1 + int(frame[4:colon], 16) + 2:
                    break
            signed, _ = open_envelope(bytes(frame), self.peer.key, self.peer.public)
            fields = dict(parse(signed))
            assert fields[b'UID'] == LOCAL.encode()
            assert int(fields[b'CMD'], 16) == 0x60
            parts = fields[b'BODY'].split(b':')
            assert len(parts) == 6 and int(parts[0], 16) == 0x773300 + self.stage
            assert int(parts[1], 16) == 0x42 and int(parts[2], 16) == 0
            key = bytes.fromhex(parts[4].decode())
            assert len(key) == 32
            packet = int(fields[b'PKT'], 16)
            encoder = Cipher(algorithms.AES(key), modes.CTR(str(packet).encode().ljust(16, b'\0'))).encryptor()
            ciphertext = encoder.update(self.payload) + encoder.finalize()
            for byte in ciphertext:
                connection.sendall(bytes([byte]))
            self.saved += 1
            self.wire = None

    def close(self):
        self.server.close()

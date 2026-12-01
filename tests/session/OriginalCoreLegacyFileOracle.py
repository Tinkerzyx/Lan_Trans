"""Independent CBC request / continuous CTR download oracle for the original adapter."""
import base64
import os
import socket
from cryptography.hazmat.primitives import padding as blocks
from ChatPeerTests import LOCAL, REMOTE, parse, Cipher, algorithms, modes, padding, hashes


class LegacyFileOracle:
    def __init__(self, peer):
        self.peer = peer
        self.completed = set()
        self.packet = 800000

    @staticmethod
    def read(connection, size):
        result = bytearray()
        while len(result) < size:
            chunk = connection.recv(size - len(result))
            assert chunk, 'early EOF in authenticated legacy stream'
            result.extend(chunk)
        return bytes(result)

    def request(self, body, packet, mode, encoding, identity=REMOTE, bad_signature=False):
        plain, key = body + b'\0', os.urandom(32)
        padder = blocks.PKCS7(128).padder()
        padded = padder.update(plain) + padder.finalize()
        cipher = Cipher(algorithms.AES(key), modes.CBC(str(packet).encode().ljust(16, b'\0'))).encryptor()
        signature = self.peer.key.sign(plain, padding.PKCS1v15(), hashes.SHA256())
        if bad_signature:
            signature = bytes([signature[0] ^ 1]) + signature[1:]
        encode = base64.b64encode if encoding == 'base64' else lambda data: data.hex().upper().encode() if mode == 0x60 else data.hex().encode()
        fields = [b'41900004' if encoding == 'base64' else b'40900004',
                  encode(self.peer.public.encrypt(key, padding.PKCS1v15())),
                  encode(cipher.update(padded) + cipher.finalize()), encode(signature)]
        prefix = f'1:{packet}:{identity}:Legacy oracle:{0xc00800 | mode}:'.encode()
        return prefix + b':'.join(fields) + b'\0'

    def rejected(self, request):
        with socket.create_connection(self.peer.target, timeout=3) as connection:
            connection.sendall(request)
            connection.settimeout(3)
            try:
                assert connection.recv(1) == b'', 'invalid request leaked source bytes'
            except ConnectionResetError:
                pass

    def download(self, offer):
        raw = offer[b'FILE']
        colon = raw.index(b':')
        item = dict(parse(b'IP2:' + raw[:colon] + b':' + raw[colon + 1:] + b':Z'))
        name, size = item[b'FN'].decode(), int(item[b'FS'], 16)
        if not name.startswith('request-') or name in self.completed:
            return
        _, encoding, mode_text, size_text = name[:-5].split('-')
        mode = int(mode_text, 16)
        assert encoding in ('base64', 'hex') and mode in (0x60, 0x62) and size == int(size_text)
        packet = self.packet = self.packet + 1
        transfer_key = os.urandom(32)
        offer_id, file_id = int(offer[b'PKT'], 16), int(item[b'FI'], 16)
        body = f'{offer_id:x}:{file_id:x}:'.encode() + (b'0:' if mode == 0x60 else b'') + f'900000:{transfer_key.hex()}:{packet:x}'.encode()
        request = self.request(body, packet, mode, encoding)
        if encoding == 'hex' and mode == 0x62 and size == 900:
            prefix, encoded = request.split(b':', 5)[:5], request.split(b':', 5)[5][:-1].split(b':')
            for case in ('odd', 'character', 'size', 'cipher-limit', 'suite', 'base64-label', 'signature', 'identity'):
                fields = list(encoded)
                if case == 'odd': fields[1] = fields[1][:-1]
                elif case == 'character': fields[1] = b'g' + fields[1][1:]
                elif case == 'size': fields[1] += b'00'
                elif case == 'cipher-limit': fields[2] = b'00' * 1025
                elif case == 'suite': fields[0] = b'40900005'
                elif case == 'base64-label': fields[0] = b'41900004'
                if case == 'signature': bad = self.request(body, packet, mode, encoding, bad_signature=True)
                elif case == 'identity': bad = self.request(body, packet, mode, encoding, identity=LOCAL)
                else: bad = b':'.join(prefix) + b':' + b':'.join(fields) + b'\0'
                self.rejected(bad)
        decoder = Cipher(algorithms.AES(transfer_key), modes.CTR(str(packet).encode().ljust(16, b'\0'))).decryptor()
        with socket.create_connection(self.peer.target, timeout=3) as connection:
            connection.settimeout(3)
            connection.sendall(request[:17])
            connection.sendall(request[17:])
            if mode == 0x62:
                start = decoder.update(self.read(connection, 4))
                length = int(start, 16)
                header = start + decoder.update(self.read(connection, length - 4))
                assert header.split(b':')[1].decode() == name
            payload = decoder.update(self.read(connection, size))
            assert payload == bytes(index % 256 for index in range(size)), 'file bytes differ'
        self.rejected(request)  # A consumed grant cannot read the source again.
        self.peer.v1(0x21, str(offer_id).encode())
        self.completed.add(name)
        print(f'PASS independent legacy {encoding} {mode:#x} bytes={size}, same continuous CTR/header and one-shot grant', flush=True)

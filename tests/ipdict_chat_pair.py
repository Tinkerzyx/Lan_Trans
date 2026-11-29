"""Actual Windows engine <-> independent IPDict peer, loopback/temporary ports only."""
import os
import hashlib
from pathlib import Path
import socket
import sys
import time
sys.path.insert(0, str(Path(__file__).resolve().parent/'protocol'))
from verify_crypto_reference import pack, parse, open_envelope, verify_signed, Cipher, algorithms, modes
from cryptography.hazmat.primitives.asymmetric import rsa, padding
from cryptography.hazmat.primitives import hashes
import integration as win

CAPS = 0x40500004
HOST_FLAGS = 0x00800000 | 0x01000000 | 0x00400000 | 0x02000000


class Peer:
    def __init__(self):
        self.key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
        self.sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.sock.bind(('127.0.0.1', win.PEER_PORT))
        self.sock.settimeout(.1)

    def public_reply(self):
        p = self.key.public_key().public_numbers()
        win.send(self.sock, 0x73, f'{CAPS:x}:{p.e:x}-{p.n:0512x}')

    def receive(self, predicate, timeout=10):
        end = time.monotonic()+timeout
        while time.monotonic() < end:
            try:
                frame, source = self.sock.recvfrom(65535)
            except (socket.timeout, ConnectionResetError):
                continue
            if source != ('127.0.0.1', win.PORT):
                continue
            if frame.startswith(b'IP2:'):
                result = ('ipdict', frame)
            else:
                fields = frame.split(b':', 5)
                if len(fields) != 6:
                    continue
                mode = int(fields[4]) & 255
                if mode == 0x72:
                    self.public_reply()
                    continue
                result = (mode, fields)
            if predicate(*result):
                return result[1]
        raise AssertionError('Timed out waiting for correlated IPDict chat event')

    def seal(self, entries, recipient):
        p = self.key.public_key().public_numbers()
        entries += [(b'PUBE', b'10001'), (b'PUBN', p.n.to_bytes(256, 'big')), (b'EF', b'40000000'), (b'EC', format(CAPS, 'x').encode())]
        covered = pack(entries)
        signed = pack(entries+[(b'SIGN', self.key.sign(covered, padding.PKCS1v15(), hashes.SHA256()))])
        session, iv = os.urandom(32), os.urandom(16)
        encryptor = Cipher(algorithms.AES(session), modes.CTR(iv)).encryptor()
        ciphertext = encryptor.update(signed)+encryptor.finalize()
        wrapped = recipient.encrypt(session, padding.PKCS1v15())
        return pack([(b'EF', b'500004'), (b'EI', iv), (b'EK', wrapped), (b'EB', ciphertext)])


def main():
    # A unique synthetic peer avoids importing another run's persisted peer key.
    win.USER = 'LT3-'+hashlib.sha256(os.urandom(32)).hexdigest()
    win.start()
    peer = Peer()
    try:
        win.send(peer.sock, 1 | HOST_FLAGS, 'IPDict Chat TEST', b'QA\0')
        contact = win.wait_for(lambda: next((h for h in win.call('STATE').find('hosts') if h.get('name') == 'IPDict Chat TEST'), None))
        peer_id = contact.get('id')
        win.send(peer.sock, 0x72, f'{CAPS:x}')
        answer = peer.receive(lambda mode, data: mode == 0x73)
        capabilities, key_text = answer[5].split(b'\0')[0].split(b':')
        exponent, modulus = key_text.split(b'-')
        public = rsa.RSAPublicNumbers(int(exponent, 16), int(modulus, 16)).public_key()
        assert public.key_size == 2048 and int(capabilities, 16) & 0x40000000
        peer.public_reply()
        print('PASS actual Windows v1 public-key negotiation with IPDict-capable test peer', flush=True)

        packet = 123456789
        body = 'IPDict 来自独立对端 👋:第一行\n第二行'
        entries = [(b'VER', b'3'), (b'PKT', format(packet, 'x').encode()), (b'UID', win.USER.encode()), (b'HID', win.HOST.encode()), (b'CMD', b'20'), (b'FLG', b'c00100'), (b'BODY', body.encode())]
        envelope = peer.seal(entries, public)
        for _ in range(2):
            peer.sock.sendto(envelope, ('127.0.0.1', win.PORT))
            peer.receive(lambda mode, data: mode == 0x21 and data[5].split(b'\0')[0] == str(packet).encode())
        incoming = win.wait_for(lambda: win.state_message(body, 'in'))
        assert incoming.get('encrypted') == '1' and incoming.get('signed') == '1'
        assert sum(m.get('direction') == 'in' and m.findtext('body') == body for m in win.call('STATE').find('messages')) == 1
        print('PASS actual Windows encrypted/signed IPDict receive, decimal v1 receipt and duplicate suppression', flush=True)

        text = 'IPDict Windows 回传 👋:保留 UTF-8\n第二行'
        sent = win.call('SEND', peer_id, text, '0')
        assert sent.get('ok') == '1' and sent.get('packet')
        number = int(sent.get('packet'))
        def outgoing(mode, frame):
            if mode != 'ipdict':
                return False
            signed, _ = open_envelope(frame, peer.key, public)
            d = dict(parse(signed))
            return int(d[b'CMD'], 16) == 0x20 and int(d[b'PKT'], 16) == number
        # Withhold the first receipt: the engine must retry the same logical packet.
        first = peer.receive(outgoing)
        second = peer.receive(outgoing)
        for frame in (first, second):
            signed, _ = open_envelope(frame, peer.key, public)
            d = dict(parse(signed))
            assert d[b'BODY'].decode() == text
            verify_signed(signed, public)
        win.send(peer.sock, 0x21, str(number))
        delivered = win.wait_for(lambda: win.state_message(text, 'out').get('delivery') == 'delivered')
        assert delivered and int(dict(parse(open_envelope(first, peer.key, public)[0]))[b'EC'], 16) != CAPS
        print('PASS actual Windows IPDict encrypted send with full EC, correlated retry and receipt delivery', flush=True)
    finally:
        peer.sock.close()


if __name__ == '__main__':
    try:
        main()
    finally:
        win.stop()

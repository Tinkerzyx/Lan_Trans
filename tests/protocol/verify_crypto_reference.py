"""Independent byte/crypto oracle for actual Windows MsgMng fixtures (no sockets)."""
import argparse
import json
import os
import struct
from pathlib import Path
from cryptography.exceptions import InvalidSignature
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding
from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes

ROOT = Path(__file__).resolve().parent
SEAL_FLAGS = 0x00400000 | 0x00100000 | 4
SIGN_FLAGS = 0x40000000


def load(path):
    result = {}
    for line in Path(path).read_text(encoding='ascii').splitlines():
        if not line or line.startswith('#'):
            continue
        name, hex_value = line.split(' ', 1)
        assert name not in result, 'duplicate fixture field'
        result[name] = bytes.fromhex(hex_value)
    return result


def pack(entries):
    body = b':'.join(k + b':' + format(len(v), 'x').encode() + b':' + v for k, v in entries)
    return b'IP2:' + format(len(body), 'x').encode() + b':' + body + b':Z'


def parse(frame):
    assert frame.startswith(b'IP2:') and len(frame) <= 65507, 'invalid frame'
    end = frame.index(b':', 4)
    size = int(frame[4:end], 16)
    assert len(frame) == end + 1 + size + 2 and frame[-2:] == b':Z', 'frame length/trailer'
    body = frame[end+1:-2]
    result = []
    while body:
        sep = body.index(b':')
        key, body = body[:sep], body[sep+1:]
        sep = body.index(b':')
        length, body = int(body[:sep], 16), body[sep+1:]
        assert key and key not in dict(result) and length <= len(body), 'entry length/duplicate'
        result.append((key, body[:length]))
        body = body[length:]
        if body:
            assert body[:1] == b':', 'entry delimiter'
            body = body[1:]
            assert body, 'trailing delimiter'
    return result


def integer(value):
    return int(value, 16)


def verify_signed(frame, trusted_public):
    entries = parse(frame)
    assert entries and entries[-1][0] == b'SIGN', 'SIGN must be last'
    d = dict(entries)
    assert len(d[b'SIGN']) == 256 and integer(d[b'EF']) == SIGN_FLAGS
    assert 0 <= integer(d[b'EC']) <= 0xffffffff, 'capability range'
    p = trusted_public.public_numbers()
    assert integer(d[b'PUBE']) == p.e and len(d[b'PUBN']) == 256
    assert int.from_bytes(d[b'PUBN'], 'big') == p.n, 'trusted peer key mismatch'
    covered = pack(entries[:-1])
    trusted_public.verify(d[b'SIGN'], covered, padding.PKCS1v15(), hashes.SHA256())
    return covered


def open_envelope(frame, recipient_key, trusted_sender):
    entries = parse(frame)
    d = dict(entries)
    assert set(d) == {b'EF', b'EI', b'EK', b'EB'}, 'unsupported outer fields'
    assert integer(d[b'EF']) == SEAL_FLAGS, 'unsupported crypto suite'
    assert len(d[b'EI']) == 16 and len(d[b'EK']) == 256 and 0 < len(d[b'EB']) <= 60000
    key = recipient_key.decrypt(d[b'EK'], padding.PKCS1v15())
    assert len(key) == 32, 'session key size'
    decryptor = Cipher(algorithms.AES(key), modes.CTR(d[b'EI'])).decryptor()
    signed = decryptor.update(d[b'EB']) + decryptor.finalize()
    verify_signed(signed, trusted_sender)
    return signed, key


def verify_keys(fields):
    keys = {}
    for name in ('sender', 'recipient'):
        key = serialization.load_der_private_key(fields[name+'.private_der'], password=None)
        pub = serialization.load_der_public_key(fields[name+'.public_der'])
        assert key.key_size == 2048 and pub.public_numbers() == key.public_key().public_numbers()
        blob = fields[name+'.private_blob']
        assert struct.unpack('<BBHIIII', blob[:20]) == (7, 2, 0, 0xa400, 0x32415352, 2048, 65537)
        numbers = key.private_numbers()
        expected = (numbers.public_numbers.n, numbers.p, numbers.q, numbers.dmp1, numbers.dmq1, numbers.iqmp, numbers.d)
        offset = 20
        for value, size in zip(expected, (256, 128, 128, 128, 128, 128, 256)):
            assert int.from_bytes(blob[offset:offset+size], 'little') == value
            offset += size
        assert offset == len(blob)
        keys[name] = key
    return keys


def negative_cases(vectors):
    source = 'sender-utf8-binary'
    signed = vectors[source+'.signed']
    envelope = vectors[source+'.envelope']
    def edit(frame, key, value):
        return pack([(k, value if k == key else v) for k, v in parse(frame)])
    d = dict(parse(signed))
    result = []
    def add(name, kind, frame, reason):
        result.append(dict(name=name, kind=kind, frame_hex=frame.hex(), reason=reason))
    add('body-tampered', 'signed', edit(signed, b'BODY', b'forged'), 'signature')
    add('signature-bit-flip', 'signed', edit(signed, b'SIGN', bytes([d[b'SIGN'][0]^1])+d[b'SIGN'][1:]), 'signature')
    add('signature-short', 'signed', edit(signed, b'SIGN', d[b'SIGN'][:-1]), 'signature-length')
    add('signature-not-last', 'signed', pack(parse(signed)+[(b'AFTER', b'1')]), 'signature-position')
    add('signature-missing', 'signed', pack(parse(signed)[:-1]), 'signature-missing')
    add('public-key-substituted', 'signed', edit(signed, b'PUBN', b'\x01'*256), 'trusted-key')
    add('signed-wrong-suite', 'signed', edit(signed, b'EF', b'0'), 'unsupported-suite')
    d = dict(parse(envelope))
    add('outer-wrong-suite', 'envelope', edit(envelope, b'EF', b'0'), 'unsupported-suite')
    add('iv-short', 'envelope', edit(envelope, b'EI', d[b'EI'][:-1]), 'iv-length')
    add('wrapped-key-short', 'envelope', edit(envelope, b'EK', d[b'EK'][:-1]), 'wrapped-key-length')
    add('ciphertext-empty', 'envelope', edit(envelope, b'EB', b''), 'ciphertext-length')
    add('ciphertext-bit-flip', 'envelope', edit(envelope, b'EB', bytes([d[b'EB'][0]^1])+d[b'EB'][1:]), 'decrypt-or-signature')
    # Preserve valid IPDict structure after decryption: Open must verify, not just decrypt/parse.
    body = dict(parse(signed))[b'BODY']
    marker = b'BODY:'+format(len(body), 'x').encode()+b':'
    offset = signed.index(marker)+len(marker)
    ciphertext = bytearray(d[b'EB'])
    ciphertext[offset] ^= 1
    add('ciphertext-body-bit-flip', 'envelope', edit(envelope, b'EB', bytes(ciphertext)), 'signature-after-decryption')
    add('frame-truncated', 'envelope', envelope[:-1], 'framing')
    add('frame-trailing-data', 'envelope', envelope+b'\0', 'framing')
    add('wrong-recipient', 'wrong-recipient', envelope, 'rsa-or-key-length')
    add('wrong-sender', 'wrong-sender', envelope, 'trusted-key')
    return result


def emit_peer(keys_path, vectors_path, output):
    """Independent Python sender, for testing the Windows reverse-acceptance entry."""
    keys = verify_keys(load(keys_path))
    original = load(vectors_path)
    result = {}
    for sender, recipient in (('sender', 'recipient'), ('recipient', 'sender')):
        for label in ('empty', 'utf8-binary'):
            prefix = sender+'-'+label+'.'
            unsigned = original[prefix+'unsigned']
            p = keys[sender].public_key().public_numbers()
            entries = parse(unsigned)+[(b'PUBE', format(p.e, 'x').encode()), (b'PUBN', p.n.to_bytes(256, 'big')), (b'EF', b'40000000'), (b'EC', b'40500004')]
            covered = pack(entries)
            signature = keys[sender].sign(covered, padding.PKCS1v15(), hashes.SHA256())
            signed = pack(entries+[(b'SIGN', signature)])
            key, iv = os.urandom(32), os.urandom(16)
            wrapped = keys[recipient].public_key().encrypt(key, padding.PKCS1v15())
            encryptor = Cipher(algorithms.AES(key), modes.CTR(iv)).encryptor()
            ciphertext = encryptor.update(signed)+encryptor.finalize()
            envelope = pack([(b'EF', b'500004'), (b'EI', iv), (b'EK', wrapped), (b'EB', ciphertext)])
            for field, value in dict(unsigned=unsigned, covered=covered, signed=signed, envelope=envelope, session_key=key, iv=iv).items():
                result[prefix+field] = value
    result['ctr.key'], result['ctr.iv'] = original['ctr.key'], original['ctr.iv']
    for n in (1, 15, 16, 17, 31, 32, 257):
        encryptor = Cipher(algorithms.AES(result['ctr.key']), modes.CTR(result['ctr.iv'])).encryptor()
        result['ctr.'+str(n)] = encryptor.update(bytes(i % 256 for i in range(n)))+encryptor.finalize()
    with Path(output).open('w', encoding='ascii', newline='\n') as f:
        f.write('# Independently generated Python TEST peer; actual Windows reverse acceptance input\n')
        for name, value in result.items():
            f.write(name+' '+value.hex()+'\n')
    print('PASS independent Python peer generated fresh signed/encrypted reference frames')


def verify(keys_path, vectors_path, negative_path=None, write_negative=False):
    keys = verify_keys(load(keys_path))
    vectors = load(vectors_path)
    for sender, recipient in (('sender', 'recipient'), ('recipient', 'sender')):
        for label in ('empty', 'utf8-binary'):
            prefix = sender+'-'+label+'.'
            unsigned = vectors[prefix+'unsigned']
            signed = vectors[prefix+'signed']
            assert pack(parse(unsigned)) == unsigned
            covered = verify_signed(signed, keys[sender].public_key())
            assert covered == vectors[prefix+'covered']
            assert parse(covered)[:len(parse(unsigned))] == parse(unsigned)
            decoded, session = open_envelope(vectors[prefix+'envelope'], keys[recipient], keys[sender].public_key())
            assert decoded == signed and session == vectors[prefix+'session_key']
            assert dict(parse(vectors[prefix+'envelope']))[b'EI'] == vectors[prefix+'iv']
    for n in (1, 15, 16, 17, 31, 32, 257):
        plain = bytes(i % 256 for i in range(n))
        encryptor = Cipher(algorithms.AES(vectors['ctr.key']), modes.CTR(vectors['ctr.iv'])).encryptor()
        assert encryptor.update(plain)+encryptor.finalize() == vectors['ctr.'+str(n)]
    expected = negative_cases(vectors)
    if write_negative:
        assert negative_path is not None
        Path(negative_path).write_text(json.dumps(expected, indent=2)+'\n', encoding='ascii')
    cases = json.loads(Path(negative_path).read_text()) if negative_path else expected
    assert cases == expected, 'negative corpus differs from documented mutations'
    for case in cases:
        frame, kind = bytes.fromhex(case['frame_hex']), case['kind']
        try:
            if kind == 'signed': verify_signed(frame, keys['sender'].public_key())
            else: open_envelope(frame, keys['sender' if kind == 'wrong-recipient' else 'recipient'], keys['recipient' if kind == 'wrong-sender' else 'sender'].public_key())
        except (AssertionError, ValueError, KeyError, IndexError, InvalidSignature):
            continue
        raise AssertionError('negative case accepted: '+case['name'])
    print(f'PASS independent Python: 4 signed/encrypted Windows frames, 7 CTR vectors, {len(cases)} fail-closed mutations and key encodings')


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--keys', type=Path, default=ROOT/'crypto-test-keys.txt')
    p.add_argument('--vectors', type=Path, default=ROOT/'crypto-reference.txt')
    p.add_argument('--negative', type=Path)
    p.add_argument('--write-negative', action='store_true')
    p.add_argument('--emit-peer', type=Path)
    a = p.parse_args()
    verify(a.keys, a.vectors, a.negative, a.write_negative)
    if a.emit_peer:
        emit_peer(a.keys, a.vectors, a.emit_peer)
        verify(a.keys, a.emit_peer)

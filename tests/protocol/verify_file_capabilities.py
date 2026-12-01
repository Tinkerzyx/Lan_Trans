"""Offline independent verification of public TEST-key Windows capability vectors."""
import base64
import sys
from cryptography.hazmat.primitives import padding as blocks
from verify_crypto_reference import load, verify_keys, parse, integer, open_envelope, verify_signed
from verify_crypto_reference import Cipher, algorithms, modes, padding, hashes


def verify(path):
    from pathlib import Path
    keys = verify_keys(load(Path(__file__).with_name('crypto-test-keys.txt')))
    rows = load(path)
    assert rows['local.capa'] == b'65920006'
    cap, key = rows['v1.answer-body'].decode('ascii').split(':')
    exponent, modulus = key.split('-')
    numbers = keys['sender'].public_key().public_numbers()
    assert int(cap, 16) == 0x65920006 and int(exponent, 16) == numbers.e
    assert int(modulus, 16) == numbers.n
    # This body uses the production handler's formatter; the handler itself is
    # not invoked because it would send a packet. EF is not an EC negotiation.
    signed, _ = open_envelope(rows['modern.envelope'], keys['recipient'], keys['sender'].public_key())
    assert signed == rows['modern.signed']
    assert integer(dict(parse(signed))[b'EC']) == 0x65920006
    assert integer(dict(parse(rows['modern.envelope']))[b'EF']) == 0x00500004
    count = 0
    for encoding in ('base64', 'hex'):
        for mode in (0x60, 0x62):
            prefix = f'{encoding}.{mode:x}.'
            wire = rows[prefix + 'wire']
            assert wire.endswith(b'\0') and b'\0' not in wire[:-1]
            version, packet, uid, host, command, envelope = wire[:-1].split(b':', 5)
            assert version == b'1' and uid == b'LT3-' + b'a' * 64
            assert int(command) == mode | 0xc00800
            suite, wrapped, encrypted, signature = envelope.split(b':')
            assert int(suite, 16) == (0x41900004 if encoding == 'base64' else 0x40900004)
            decode = (lambda v: base64.b64decode(v, validate=True)) if encoding == 'base64' else bytes.fromhex
            if encoding == 'hex':
                decode = lambda v: bytes.fromhex(v.decode('ascii'))
            session = keys['recipient'].decrypt(decode(wrapped), padding.PKCS1v15())
            assert len(session) == 32
            cipher = Cipher(algorithms.AES(session), modes.CBC(packet.ljust(16, b'\0'))).decryptor()
            padded = cipher.update(decode(encrypted)) + cipher.finalize()
            unpad = blocks.PKCS7(128).unpadder()
            plain = unpad.update(padded) + unpad.finalize()
            assert plain == rows[prefix + 'body'] + b'\0'
            keys['sender'].public_key().verify(decode(signature), plain, padding.PKCS1v15(), hashes.SHA256())
            parts = plain[:-1].split(b':')
            assert parts[:2] == [b'34567890', b'123']
            if mode == 0x60:
                assert parts[2] == b'0'
                parts = parts[1:]
            assert parts[2:] == [b'900000', b'0' * 64, b'12345678']
            count += 1
    print(f'PASS independent capability EC/EF, answer-body key and {count} signed CBC file requests: {path}')


if __name__ == '__main__':
    verify(sys.argv[1])

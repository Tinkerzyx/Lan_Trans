"""Verify public TEST-key bytes emitted by Windows MakeRecvPacket, offline."""
import base64
import sys
from pathlib import Path
from cryptography.hazmat.primitives import padding as blocks
from verify_crypto_reference import load, verify_keys, open_envelope, parse, Cipher, algorithms, modes, padding, hashes


def verify(path):
    keys = verify_keys(load(Path(__file__).with_name('crypto-test-keys.txt')))
    rows = load(path)
    signed, _ = open_envelope(rows['cache.signed-new-capabilities'], keys['recipient'], keys['sender'].public_key())
    assert int(dict(parse(signed))[b'EC'], 16) == 0x65920006
    assert rows['cache.restored-capa'] == rows['cache.after-receive-capa'] == b'40500004'
    assert rows['cache.authenticated-ec'] == b'65920006'
    print('PASS actual Windows signed receive: authenticated new EC, restored legacy capability remains old')
    expected = {
        'fresh': (0xc00862, 0x41900004, True),
        'stale-key': (0xc00062, 0x40100004, False),
        'stale-presence': (0x800060, None, False),
        'no-utf8': (0x400862, 0x41900004, False),
        'fresh-hex': (0xc00862, 0x40900004, True),
        'repaired': (0xc00862, 0x41900004, True),
    }
    for name, (command, suite, outer_ok) in expected.items():
        prefix = 'audit.' + name + '.'
        wire = rows[prefix + 'wire']
        assert wire.endswith(b'\0') and b'\0' not in wire[:-1]
        version, packet, uid, host, encoded_command, payload = wire[:-1].split(b':', 5)
        assert version == b'1' and uid == b'LT3-' + b'a' * 64
        assert packet == b'305419896' and int(encoded_command) == command
        assert int(rows[prefix + 'command'], 16) == command
        assert ((command & 0xc00800) == 0xc00800) == outer_ok
        body = rows[prefix + 'body']
        if suite is None:
            assert payload == body == b'34567890:123:0:'
        else:
            actual_suite, wrapped, encrypted, signature = payload.split(b':')
            assert int(actual_suite, 16) == suite
            decode = (lambda value: base64.b64decode(value, validate=True)) if suite & 0x1000000 else (lambda value: bytes.fromhex(value.decode()))
            secret = keys['recipient'].decrypt(decode(wrapped), padding.PKCS1v15())
            assert len(secret) == 32
            iv = packet.ljust(16, b'\0') if suite & 0x800000 else bytes(16)
            decrypt = Cipher(algorithms.AES(secret), modes.CBC(iv)).decryptor()
            padded = decrypt.update(decode(encrypted)) + decrypt.finalize()
            unpad = blocks.PKCS7(128).unpadder()
            plain = unpad.update(padded) + unpad.finalize()
            assert plain == body + b'\0'
            keys['sender'].public_key().verify(decode(signature), plain, padding.PKCS1v15(), hashes.SHA256())
            if name == 'stale-key':
                assert body == b'34567890:123:'
            else:
                assert body == b'34567890:123:900000:' + b'0' * 64 + b':12345678'
        print(f'PASS production Windows {name}: command={command:08x}, suite={suite}, Mac outer={outer_ok}')


if __name__ == '__main__':
    verify(sys.argv[1])

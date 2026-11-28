"""Explicit one-time PUBLIC TEST KEY generation. Never used by the product or CI."""
import argparse
import struct
from pathlib import Path
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.hazmat.primitives import serialization


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    # Exclusive create prevents accidental replacement of stable reference keys.
    with args.output.open('x', encoding='ascii', newline='\n') as file:
        file.write('# PUBLIC SYNTHETIC TEST PRIVATE KEYS. Never trust or deploy these keys.\n')
        for name in ('sender', 'recipient'):
            key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
            n = key.private_numbers()
            le = lambda value, size: value.to_bytes(size, 'little')
            blob = struct.pack('<BBHIIII', 7, 2, 0, 0xa400, 0x32415352, 2048, 65537)
            blob += le(n.public_numbers.n, 256)
            blob += b''.join(le(value, 128) for value in (n.p, n.q, n.dmp1, n.dmq1, n.iqmp))
            blob += le(n.d, 256)
            private = key.private_bytes(serialization.Encoding.DER, serialization.PrivateFormat.TraditionalOpenSSL, serialization.NoEncryption())
            public = key.public_key().public_bytes(serialization.Encoding.DER, serialization.PublicFormat.PKCS1)
            for field, value in (('private_blob', blob), ('private_der', private), ('public_der', public)):
                file.write(f'{name}.{field} {value.hex()}\n')
    print('Created two PUBLIC TEST key pairs; never use them for production')


if __name__ == '__main__':
    main()

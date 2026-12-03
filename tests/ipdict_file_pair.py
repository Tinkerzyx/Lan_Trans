"""Real Windows engine vs independent encrypted single-file peer, loopback only.

Uses ephemeral keys and synthetic files; never records private keys or user content.
This is the Windows compatibility oracle for the Mac GUI transfer implementation.
"""
import base64
import hashlib
import os
from pathlib import Path
import socket
import tempfile
import time

import ipdict_chat_pair as chat
from ipdict_chat_pair import win, pack, parse, open_envelope, Cipher, algorithms, modes, rsa, padding, hashes
from cryptography.hazmat.primitives import padding as block_padding
from verify_file_reference import file_list

# CBC request compatibility + CTR IPDict + packet-number file-body IV + base64.
chat.CAPS = 0x41D00004
FLAGS = chat.HOST_FLAGS | 0x00200000 | 0x00040000


def inner(number, command, flags, body, extra=()):
    return [(b'VER', b'3'), (b'PKT', f'{number:x}'.encode()),
            (b'UID', win.USER.encode()), (b'HID', win.HOST.encode()),
            (b'CMD', f'{command:x}'.encode()), (b'FLG', f'{flags:x}'.encode()),
            (b'BODY', body)] + list(extra)


def cryptor(key, packet):
    return Cipher(algorithms.AES(key), modes.CTR(str(packet).encode().ljust(16, b'\0'))).encryptor()


def read_all(connection, limit):
    result = bytearray()
    while len(result) < limit:
        chunk = connection.recv(min(65536, limit - len(result)))
        assert chunk, 'truncated TCP response'
        result.extend(chunk)
    return bytes(result)


def receive_offer(peer, public, number):
    def wanted(mode, frame):
        if mode != 'ipdict':
            return False
        data = dict(parse(open_envelope(frame, peer.key, public)[0]))
        return int(data[b'CMD'], 16) == 0x20 and int(data[b'PKT'], 16) == number
    frame = peer.receive(wanted)
    data = dict(parse(open_envelope(frame, peer.key, public)[0]))
    assert int(data[b'FLG'], 16) & 0x00200000
    win.send(peer.sock, 0x21, str(number))
    return file_list(data[b'FILE'])


def windows_to_peer(peer, public, peer_id, root, data, index):
    path = root / f'Windows 资料 👋 {index}.bin'
    path.write_bytes(data)
    sent = win.call('SEND', peer_id, f'file-out-{index}', '0', path)
    assert sent.get('ok') == '1', sent.attrib
    offer_packet = int(sent.get('packet'))
    files = receive_offer(peer, public, offer_packet)
    assert len(files) == 1 and files[0][b'FN'].decode() == path.name
    assert int(files[0][b'FS'], 16) == len(data)
    file_id = int(files[0][b'FI'], 16)
    request_packet = 0x234500 + index
    key = os.urandom(32)
    mode = 0x62 if index == 0 else 0x60
    offset = '' if mode == 0x62 else '0:'
    invalid_body = f'{offer_packet:x}:{file_id+1:x}:0:900000:{key.hex()}:{request_packet-1:x}'.encode()
    invalid = peer.seal(inner(request_packet-1, 0x60, 0x00C00800, invalid_body), public)
    with socket.create_connection(('127.0.0.1', win.PORT), timeout=5) as connection:
        connection.sendall(invalid)
        try:
            assert connection.recv(1) == b'', 'unauthorized file ID leaked data'
        except ConnectionResetError:
            pass
    body = f'{offer_packet:x}:{file_id:x}:{offset}900000:{key.hex()}:{request_packet:x}'.encode()
    request = peer.seal(inner(request_packet, mode, 0x00800000 | 0x00400000 | 0x800, body), public)
    decoder = cryptor(key, request_packet)
    with socket.create_connection(('127.0.0.1', win.PORT), timeout=5) as connection:
        # Request framing must survive a split TCP write.
        connection.sendall(request[:17])
        if index == 2:
            assert win.call('VISIBLE', 0).get('visible') == '0'
        time.sleep(.02)
        connection.sendall(request[17:])
        if mode == 0x62:
            start = decoder.update(read_all(connection, 8))
            header_length = int(start.split(b':', 1)[0], 16)
            assert 8 <= header_length <= 8192
            time.sleep(.03)
            header = start + decoder.update(read_all(connection, header_length-8))
            fields = header.split(b':')
            assert fields[1].decode() == path.name and int(fields[2], 16) == len(data)
        encrypted = read_all(connection, len(data))
    actual = decoder.update(encrypted) + decoder.finalize()
    assert actual == data and hashlib.sha256(actual).digest() == hashlib.sha256(data).digest()
    assert not data or encrypted != data, 'file body was sent in plaintext'
    if index == 2:
        assert win.call('STATE').get('visible') == '0'
        assert win.call('VISIBLE', 1).get('visible') == '1'
        print('PASS local hidden transition preserves an offered encrypted file and pending TCP request', flush=True)
    print(f'PASS Windows encrypted IPDict offer -> signed IPDict TCP {mode:#x} -> AES-CTR stream ({len(data)} file bytes)', flush=True)


def open_v1_request(request, peer, public):
    fields = request.split(b':', 5)
    assert len(fields) == 6
    packet, command = int(fields[1]), int(fields[4])
    assert command & 255 == 0x62, f'Windows ordinary encrypted file uses GETDIRFILES, got {command:x}'
    assert command & 0x00400000 and command & 0x800
    envelope = fields[5].split(b'\0')[0].split(b':')
    capability = int(envelope[0], 16)
    assert capability & 0x01000000 and capability & 0x00800000 and capability & 0x40000000
    key = peer.key.decrypt(base64.b64decode(envelope[1], validate=True), padding.PKCS1v15())
    decryptor = Cipher(algorithms.AES(key), modes.CBC(str(packet).encode().ljust(16, b'\0'))).decryptor()
    padded = decryptor.update(base64.b64decode(envelope[2], validate=True)) + decryptor.finalize()
    unpadder = block_padding.PKCS7(128).unpadder()
    body = unpadder.update(padded) + unpadder.finalize()
    public.verify(base64.b64decode(envelope[3], validate=True), body, padding.PKCS1v15(), hashes.SHA256())
    assert body.endswith(b'\0')
    return packet, body[:-1].decode().split(':')


def peer_to_windows(peer, public, root, data, index, mac_style=False):
    number, file_id = 0x345600 + index, 0x123 + index
    name = f'Mac 对照 👋 {index}.json' if mac_style else f'Mac 对照 👋 {index}.bin'
    meta = pack([(b'FI', f'{file_id:x}'.encode()), (b'FN', name.encode()),
                 (b'FS', f'{len(data):x}'.encode()), (b'MT', b'6553f100'), (b'FA', b'1')])
    bare = meta[meta.index(b':', 4)+1:-2]
    file_bytes = f'{len(bare):x}:'.encode() + bare
    text = '' if mac_style else f'file-in-{index}'
    def message_state():
        if not mac_style:
            return win.state_message(text, 'in')
        return next((m for m in win.call('STATE').find('messages') if m.get('direction') == 'in' and m.findtext('files') == name), None)
    with socket.socket() as server:
        server.settimeout(10)
        server.bind(('127.0.0.1', win.PEER_PORT))
        server.listen(1)
        offer = peer.seal(inner(number, 0x20, 0x00E00100, text.encode(), [(b'FILE', file_bytes)]), public)
        peer.sock.sendto(offer, ('127.0.0.1', win.PORT))
        message = win.wait_for(message_state)
        assert message.get('encrypted') == '1' and message.get('signed') == '1'
        destination = root / f'download-{index}'
        destination.mkdir()
        assert win.call('RECEIVE', message.get('id'), destination).get('ok') == '1'
        connection, source = server.accept()
        assert source[0] == '127.0.0.1'
        with connection:
            connection.settimeout(5)
            request = bytearray()
            while not request.endswith(b'\0'):
                chunk = connection.recv(4096)
                assert chunk, 'truncated TCP request'
                request.extend(chunk)
                assert 0 < len(request) < 65536
            packet, fields = open_v1_request(bytes(request), peer, public)
            assert [int(fields[0], 16), int(fields[1], 16)] == [number, file_id]
            assert int(fields[2], 16) == 0x900000 and int(fields[4], 16) == packet
            key = bytes.fromhex(fields[3])
            assert len(key) == 32
            if index == 2:
                assert win.call('VISIBLE', 0).get('visible') == '0'
            # 0x62 for an ordinary file has one length-prefixed directory-format
            # header, then exact file bytes. Both consume ONE continuous CTR stream.
            header = (f'0000:{name}:{len(data):x}:1:14=6553f100:' if mac_style else f'0000:{name}:0{len(data):08x}:1:14=6553f100:16=6553f100:').encode()
            header = f'{len(header):04x}'.encode() + header[4:]
            encoder = cryptor(key, packet)
            stream = encoder.update(header + data) + encoder.finalize()
            for offset in range(0, len(stream), 997):
                connection.sendall(stream[offset:offset+997])
        win.wait_for(lambda: message_state().get('transfer') == 'complete')
        actual = (destination / name).read_bytes()
        assert actual == data and hashlib.sha256(actual).digest() == hashlib.sha256(data).digest()
        if index == 2:
            assert win.call('STATE').get('visible') == '0'
            assert win.call('VISIBLE', 1).get('visible') == '1'
            print('PASS local hidden transition keeps negotiated encrypted receive/stream and exact bytes', flush=True)
    print(f'PASS {"Mac-style empty BODY/short header" if mac_style else "reference"} encrypted IPDict offer -> Windows signed v1 CBC TCP 0x62 -> continuous CTR header/body ({len(data)} bytes)', flush=True)


def main():
    win.USER = 'LT3-' + hashlib.sha256(os.urandom(32)).hexdigest()
    win.start()
    peer = chat.Peer()
    try:
        win.send(peer.sock, 1 | FLAGS, 'IPDict File TEST', b'QA\0')
        contact = win.wait_for(lambda: next((h for h in win.call('STATE').find('hosts') if h.get('name') == 'IPDict File TEST'), None))
        win.send(peer.sock, 0x72, f'{chat.CAPS:x}')
        answer = peer.receive(lambda mode, data: mode == 0x73)
        exponent, modulus = answer[5].split(b'\0')[0].split(b':')[1].split(b'-')
        public = rsa.RSAPublicNumbers(int(exponent, 16), int(modulus, 16)).public_key()
        peer.public_reply()
        with tempfile.TemporaryDirectory(prefix='LanTrans-file-oracle-') as directory:
            for index, data in enumerate((b'', bytes(range(17)), bytes(range(256))*256+b'!')):
                windows_to_peer(peer, public, contact.get('id'), Path(directory), data, index)
                peer_to_windows(peer, public, Path(directory), data, index)
            # User reported a Windows receive crash from a ~0.9KB JSON file.
            # Exercise Mac's actual empty BODY and short header form explicitly;
            # synthetic content only. This is a repro probe, not a diagnosis.
            synthetic_json = b'{"synthetic":true,"payload":"' + b'x' * 800 + b'"}'
            synthetic_json = synthetic_json.ljust(900, b' ')
            peer_to_windows(peer, public, Path(directory), synthetic_json, 10, mac_style=True)
            peer_to_windows(peer, public, Path(directory), b'', 11, mac_style=True)
            # Independently decrypt the production offer: directory FS already
            # carries the precomputed recursive total; no new wire field needed.
            folder=Path(directory)/'directory-known-total';folder.mkdir()
            (folder/'nested').mkdir()
            (folder/'nested'/'data.bin').write_bytes(bytes(range(256))*7)
            (folder/'empty').mkdir()
            sent=win.call('SEND',contact.get('id'),'directory-FS-oracle','0',folder)
            assert sent.get('ok')=='1'
            files=receive_offer(peer,public,int(sent.get('packet')))
            assert len(files)==1 and int(files[0][b'FA'],16)&255==2
            assert int(files[0][b'FS'],16)==1792
            print('PASS independently decrypted directory offer FS contains precomputed recursive 1792-byte total',flush=True)
            # Simulate a peer stopping mid-body after a valid directory request.
            (folder/'nested'/'large.bin').write_bytes(b'x'*(64*1024*1024))
            sent=win.call('SEND',contact.get('id'),'directory-partial-progress','0',folder)
            packet=int(sent.get('packet'));files=receive_offer(peer,public,packet)
            file_id=int(files[0][b'FI'],16);expected=1792+64*1024*1024
            assert int(files[0][b'FS'],16)==expected
            request_packet=0x2345f0;key=os.urandom(32)
            body=f'{packet:x}:{file_id:x}:900000:{key.hex()}:{request_packet:x}'.encode()
            request=peer.seal(inner(request_packet,0x62,0x00c00800,body),public)
            with socket.socket(socket.AF_INET,socket.SOCK_STREAM) as connection:
                connection.settimeout(5)
                connection.setsockopt(socket.SOL_SOCKET,socket.SO_RCVBUF,4096)
                connection.connect(('127.0.0.1',win.PORT))
                connection.sendall(request)
                read_all(connection,65536)
            # Snapshot's public message id encodes the packet, not a packet attribute.
            def stopped():
                return next((m for m in win.call('STATE').find('messages') if m.get('id','').startswith('s-'+str(packet)+'-') and m.get('transfer')=='error'),None)
            failed=win.wait_for(stopped)
            assert 0<int(failed.get('bytes'))<expected and int(failed.get('totalBytes'))==expected, (failed.attrib,expected)
            print('PASS failed directory sender retains partial bytes and fixed total instead of resetting progress to zero',flush=True)
            request_packet+=1
            body=f'{packet:x}:{file_id:x}:900000:{key.hex()}:{request_packet:x}'.encode()
            request=peer.seal(inner(request_packet,0x62,0x00c00800,body),public)
            decoded=bytearray();decoder=cryptor(key,request_packet)
            parsed=0;remaining=0;depth=0;closed=False
            with socket.create_connection(('127.0.0.1',win.PORT),timeout=5) as connection:
                connection.sendall(request)
                while not closed:
                    chunk=connection.recv(65536)
                    assert chunk,'unexpected EOF before directory root closure'
                    decoded.extend(decoder.update(chunk))
                    assert len(decoded)<expected+65536
                    while parsed<len(decoded):
                        if remaining:
                            n=min(remaining,len(decoded)-parsed);parsed+=n;remaining-=n
                            if remaining:break
                        else:
                            if len(decoded)-parsed<4:break
                            length=int(decoded[parsed:parsed+4],16)
                            if len(decoded)-parsed<length:break
                            fields=decoded[parsed:parsed+length].split(b':');parsed+=length
                            kind=int(fields[3],16)&255
                            if kind==1:remaining=int(fields[2],16)
                            elif kind==2:depth+=1
                            else:
                                assert kind==3;depth-=1
                                if depth==0:closed=True;break
            assert parsed==len(decoded) and remaining==0
            offset=0;actual=0
            while offset<len(decoded):
                length=int(decoded[offset:offset+4],16)
                fields=decoded[offset:offset+length].split(b':');offset+=length
                if int(fields[3],16)&255==1:
                    size=int(fields[2],16);data=decoded[offset:offset+size];offset+=size;actual+=size
                    assert len(data)==size
                    if fields[1]==b'large.bin':assert data==b'x'*(64*1024*1024)
                    else:assert fields[1]==b'data.bin' and data==bytes(range(256))*7
            assert actual==expected
            complete=win.wait_for(lambda:next((m for m in win.call('STATE').find('messages') if m.get('id','').startswith('s-'+str(packet)+'-') and m.get('transfer')=='complete'),None))
            assert int(complete.get('bytes'))==expected and int(complete.get('totalBytes'))==expected
            print('PASS retry of same directory offer counts current attempt once, exact decrypted bodies and stable final total',flush=True)
    finally:
        peer.sock.close()


if __name__ == '__main__':
    try:
        main()
    finally:
        win.stop()

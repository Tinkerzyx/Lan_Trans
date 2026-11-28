import base64
import hashlib
import os
from pathlib import Path
import socket
import tempfile
import time
import xml.etree.ElementTree as ET
from native_api import NativeEngine
from cryptography.hazmat.primitives import hashes, padding as crypto_padding
from cryptography.hazmat.primitives.asymmetric import padding, rsa
from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes

ROOT = Path(__file__).resolve().parents[1]
def available_port():
    for attempt in range(100):
        with socket.socket() as probe, socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as udp:
            probe.bind(('0.0.0.0', 0))
            port = probe.getsockname()[1]
            try:
                udp.bind(('0.0.0.0', port))
            except OSError:
                continue
            return port
    raise AssertionError('No available TCP/UDP test port')


PORT = available_port()
PEER_PORT = available_port()
ENGINE = NativeEngine()
USER = 'LT3-' + hashlib.sha256(b'LanTrans integration peer machine').hexdigest()
HOST = 'TEST-PEER'
SEQUENCE = int(time.time())


def call(command, *arguments):
    return ENGINE.call(command, *arguments)


def wait_for(predicate, timeout=15):
    deadline = time.monotonic() + timeout
    last = None
    while time.monotonic() < deadline:
        try:
            last = predicate()
            if last is not None and last is not False:
                return last
        except (FileNotFoundError, OSError):
            pass
        time.sleep(0.1)
    raise AssertionError('Timed out waiting for condition: ' + str(last))


def start():
    result = ENGINE.start(PORT)
    assert result.get('ok') == '1', ET.tostring(result)
    assert int(result.get('pid')) == os.getpid(), 'Engine must run in the host process'
    wait_for(lambda: call('STATE').tag == 'state')


def stop():
    assert ENGINE.stop().get('ok') == '1'


def packet(command, body=b'', extra=b''):
    global SEQUENCE
    SEQUENCE += 1
    if isinstance(body, str):
        body = body.encode('utf-8')
    return (f'1:{SEQUENCE}:{USER}:{HOST}:{command}:'.encode() + body + b'\0' + extra), SEQUENCE


def send(sock, command, body=b'', extra=b''):
    data, sequence = packet(command, body, extra)
    sock.sendto(data, ('127.0.0.1', PORT))
    return sequence


def receive(sock, mode, timeout=10, packet_no=None):
    expected = packet_no.encode('ascii') if isinstance(packet_no, str) else packet_no
    assert mode != 0x20 or expected is not None, 'SENDMSG checks require the SEND API packet number'
    deadline = time.monotonic() + timeout
    sock.settimeout(0.3)
    while time.monotonic() < deadline:
        try:
            data, source = sock.recvfrom(65535)
        except (socket.timeout, ConnectionResetError):
            continue
        fields = data.split(b':', 5)
        if len(fields) != 6:
            continue
        command = int(fields[4])
        # A retry can already be queued when its receipt marks the prior send delivered.
        # Match the SEND API's packet number, not merely the shared SENDMSG mode.
        if command & 255 == mode and (expected is None or fields[1] == expected):
            return fields, command
    raise AssertionError(f'No packet with mode {mode}')


def receive_correlation_test():
    # Deterministically reproduce the stale retry queue that mode-only matching accepts.
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as target, socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as source:
        target.bind(('127.0.0.1', 0))
        for data in (b'1:10:TEST:LOCAL:32:old-text\0', b'1:11:TEST:LOCAL:2097184:file-offer\0'):
            source.sendto(data, target.getsockname())
        fields, command = receive(target, 0x20, packet_no='11')
        assert fields[1] == b'11' and command & 0x00200000
        # Matching must not hide a real missing-attachment bug in the requested packet.
        source.sendto(b'1:12:TEST:LOCAL:32:broken-offer\0', target.getsockname())
        fields, command = receive(target, 0x20, packet_no='12')
        assert fields[1] == b'12' and not command & 0x00200000
    print('PASS packet correlation skips stale retries and preserves attachment assertions', flush=True)


def state_message(body, direction):
    return next((node for node in call('STATE').find('messages') if node.get('direction') == direction and node.findtext('body') == body), None)


def directory_header(name, size, attributes):
    tail = f':{name}:{size:x}:{attributes:x}:'.encode()
    return f'{len(tail)+4:04x}'.encode() + tail


def read_directory_stream(data):
    files = {}
    parents = []
    while data:
        length = int(data[:4], 16)
        header = data[:length].decode().split(':')
        data = data[length:]
        name, size, attributes = header[1], int(header[2], 16), int(header[3], 16) & 255
        if attributes == 2:
            parents.append(name)
        elif attributes == 3:
            parents.pop()
        else:
            files['/'.join(parents + [name])] = data[:size]
            data = data[size:]
    assert not parents
    return files


def encryption_test(peer, peer_id, capabilities):
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    public = key.public_key().public_numbers()
    crypto_capabilities = 0x00000004 | 0x00100000 | 0x00800000 | 0x01000000 | 0x40000000
    send(peer, 1 | capabilities | 0x00400000, '互通测试设备', b'QA\0')
    wait_for(lambda: next(host for host in call('STATE').find('hosts') if host.get('id') == peer_id).get('encryption') == '1')
    sent = call('SEND', peer_id, '加密消息：独立解密验证', '0')
    assert sent.get('ok') == '1'
    receive(peer, 0x72)
    send(peer, 0x73, f'{crypto_capabilities:x}:{public.e:x}-{public.n:0512x}')
    fields, command = receive(peer, 0x20, packet_no=sent.get('packet'))
    assert command & 0x00400000
    crypto_fields = fields[5].split(b'\0')[0].split(b':')
    assert int(crypto_fields[0], 16) & 0x00100000
    session_key = key.decrypt(base64.b64decode(crypto_fields[1]), padding.PKCS1v15())
    iv = fields[1].ljust(16, b'\0')
    decryptor = Cipher(algorithms.AES(session_key), modes.CBC(iv)).decryptor()
    plaintext = decryptor.update(base64.b64decode(crypto_fields[2])) + decryptor.finalize()
    unpadder = crypto_padding.PKCS7(128).unpadder()
    plaintext = unpadder.update(plaintext) + unpadder.finalize()
    assert plaintext == '加密消息：独立解密验证'.encode() + b'\0', plaintext
    send(peer, 0x21, fields[1])
    wait_for(lambda: state_message('加密消息：独立解密验证', 'out').get('encrypted') == '1')

    send(peer, 0x72, f'{crypto_capabilities:x}')
    core_key, _ = receive(peer, 0x73)
    exponent, modulus = core_key[5].split(b'\0')[0].split(b':')[1].split(b'-')
    core_public = rsa.RSAPublicNumbers(int(exponent, 16), int(modulus, 16)).public_key()
    core_public.verify(base64.b64decode(crypto_fields[3]), plaintext, padding.PKCS1v15(), hashes.SHA256())
    text = '来自独立客户端的加密签名消息'
    plaintext = text.encode() + b'\0'
    prefix, sequence = packet(0x20 | 0x100 | 0x00800000 | 0x00400000)
    prefix = prefix[:-1]
    session_key = os.urandom(32)
    iv = str(sequence).encode().ljust(16, b'\0')
    padder = crypto_padding.PKCS7(128).padder()
    padded = padder.update(plaintext) + padder.finalize()
    encryptor = Cipher(algorithms.AES(session_key), modes.CBC(iv)).encryptor()
    ciphertext = encryptor.update(padded) + encryptor.finalize()
    body = f'{crypto_capabilities:x}:'.encode() + base64.b64encode(core_public.encrypt(session_key, padding.PKCS1v15())) + b':' + base64.b64encode(ciphertext) + b':' + base64.b64encode(key.sign(plaintext, padding.PKCS1v15(), hashes.SHA256()))
    peer.sendto(prefix + body + b'\0', ('127.0.0.1', PORT))
    entry = wait_for(lambda: state_message(text, 'in'))
    assert entry.get('encrypted') == '1' and entry.get('signed') == '1', entry.attrib
    print('PASS RSA-2048/AES-256 bidirectional encryption and SHA-256 signatures', flush=True)


def main():
    receive_correlation_test()
    start()
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as peer:
        peer.bind(('127.0.0.1', PEER_PORT))
        capabilities = 0x01000000 | 0x00800000 | 0x00200000
        send(peer, 1 | capabilities, '互通测试设备', b'QA\0')
        contact = wait_for(lambda: next((host for host in call('STATE').find('hosts') if host.get('name') == '互通测试设备'), None))
        assert contact.get('port') == str(PEER_PORT), contact.attrib
        peer_id = contact.get('id')
        incoming = '中文消息 & <局域网>\n第二行'
        sequence = send(peer, 0x20 | 0x100 | 0x00800000, incoming)
        fields, _ = receive(peer, 0x21)
        assert fields[5].split(b'\0')[0] == str(sequence).encode()
        wait_for(lambda: state_message(incoming, 'in'))
        outgoing = '发送消息：你好世界'
        sent = call('SEND', peer_id, outgoing, '0')
        assert sent.get('ok') == '1'
        fields, command = receive(peer, 0x20, packet_no=sent.get('packet'))
        assert fields[5].split(b'\0')[0].decode() == outgoing
        send(peer, 0x21, fields[1])
        wait_for(lambda: state_message(outgoing, 'out').get('delivery') == 'delivered')
        print('PASS discovery, UTF-8 receive/send, receipt status', flush=True)

        for removed in ('LT_SetAway', 'LT_OpenMessage', 'LT_ShowAdvancedSettings'):
            assert not hasattr(ENGINE.api, removed), removed
        assert set(call('STATE').find('policy').attrib.values()) == {'0'}
        print('PASS removed advanced-settings, away and sealed-message API; restricted engine policy', flush=True)

        with tempfile.TemporaryDirectory(prefix='LanTrans-tests-') as temporary:
            directory = Path(temporary)
            original = directory / '待发送.txt'
            content = ('局域网文件传输\n' * 1000).encode()
            original.write_bytes(content)
            sent = call('SEND', peer_id, 'file-offer', '0', original)
            assert sent.get('ok') == '1'
            fields, command = receive(peer, 0x20, packet_no=sent.get('packet'))
            assert command & 0x00200000
            offer = fields[5].split(b'\0')[1].decode()
            file_id = int(offer.split(':')[0])
            send(peer, 0x21, fields[1])
            request, _ = packet(0x60, f'{int(fields[1]):x}:{file_id:x}:0:')
            with socket.create_connection(('127.0.0.1', PORT), timeout=5) as transfer:
                transfer.sendall(request)
                output = bytearray()
                while len(output) < len(content):
                    chunk = transfer.recv(65536)
                    assert chunk
                    output.extend(chunk)
            assert bytes(output) == content
            print('PASS original TCP file sending, exact bytes', flush=True)

            # A normal file remains unrestricted even when its extension is an image type.
            large_file = directory / 'ordinary-64MB.png'
            block = bytes(range(256)) * 256
            expected_hash = hashlib.sha256()
            with large_file.open('wb') as destination:
                for _ in range(1024):
                    destination.write(block)
                    expected_hash.update(block)
            sent = call('SEND', peer_id, 'unrestricted-file', '0', large_file)
            assert sent.get('ok') == '1'
            fields, _ = receive(peer, 0x20, packet_no=sent.get('packet'))
            offer = fields[5].split(b'\0')[1].decode().split(':')
            assert int(offer[2], 16) == 64 * 1024 * 1024
            assert not (int(offer[4], 16) & 0x01000000)
            send(peer, 0x21, fields[1])
            request, _ = packet(0x60, f'{int(fields[1]):x}:{int(offer[0]):x}:0:')
            received_hash, received_bytes = hashlib.sha256(), 0
            with socket.create_connection(('127.0.0.1', PORT), timeout=10) as transfer:
                transfer.sendall(request)
                while received_bytes < large_file.stat().st_size:
                    chunk = transfer.recv(65536)
                    assert chunk
                    received_hash.update(chunk)
                    received_bytes += len(chunk)
            assert received_bytes == 64 * 1024 * 1024 and received_hash.digest() == expected_hash.digest()
            print('PASS unrestricted ordinary 64 MB file with image extension: exact-byte TCP transfer', flush=True)

            picture = directory / '图片.png'
            image_content = base64.b64decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aL1kAAAAASUVORK5CYII=')
            picture.write_bytes(image_content)
            sent = call('IMAGE', peer_id, picture)
            assert sent.get('ok') == '1'
            fields, _ = receive(peer, 0x20, packet_no=sent.get('packet'))
            image_offer = fields[5].split(b'\0')[1].decode().split(':')
            assert int(image_offer[4], 16) & 0x01000000
            image_packet = fields[1]
            send(peer, 0x21, image_packet)
            image_state = wait_for(lambda: next((node for node in call('STATE').find('messages') if node.get('id') == f's-{image_packet.decode()}-{peer_id}'), None))
            assert image_state.get('kind') == 'image' and int(image_state.get('imageSize')) == len(image_content)
            request, _ = packet(0x60, f'{int(image_packet):x}:{int(image_offer[0]):x}:0:')
            with socket.create_connection(('127.0.0.1', PORT), timeout=5) as transfer:
                transfer.sendall(request)
                received_image = b''
                while len(received_image) < len(image_content):
                    received_image += transfer.recv(65536)
            assert received_image == image_content
            assert call('IMAGE', peer_id, original).get('ok') == '0'
            large_picture = directory / 'too-large.png'
            with large_picture.open('wb') as large:
                large.truncate(50 * 1024 * 1024 + 1)
            assert call('IMAGE', peer_id, large_picture).get('ok') == '0'
            print('PASS explicit image protocol, exact original bytes and size/type limits', flush=True)

            server = socket.socket()
            server.bind(('127.0.0.1', PEER_PORT))
            server.listen()
            filename = '接收测试.txt'
            seq = send(peer, 0x20 | 0x100 | 0x00800000 | 0x00200000, 'file-in', f'0:{filename}:{len(content):x}:{int(time.time()):x}:1:\a'.encode())
            message = wait_for(lambda: state_message('file-in', 'in'))
            destination = directory / 'download'
            destination.mkdir()
            (destination / filename).write_text('existing', encoding='utf-8')
            assert call('RECEIVE', message.get('id'), destination).get('ok') == '0'
            assert (destination / filename).read_text(encoding='utf-8') == 'existing'
            (destination / filename).unlink()
            assert call('RECEIVE', message.get('id'), destination).get('ok') == '1'
            transfer, _ = server.accept()
            with transfer:
                request = transfer.recv(65536)
                assert int(request.split(b':', 5)[4]) & 255 == 0x60, request
                transfer.sendall(content)
            wait_for(lambda: (destination / filename).exists() and (destination / filename).read_bytes() == content)
            wait_for(lambda: state_message('file-in', 'in').get('transfer') == 'complete')
            server.close()
            print('PASS TCP file receive, destination and completion state', flush=True)

            folder = directory / '嵌套文件夹'
            (folder / '子目录').mkdir(parents=True)
            (folder / '子目录' / '资料.txt').write_bytes(content)
            (folder / '空文件.txt').write_bytes(b'')
            (folder / '空目录').mkdir()
            sent = call('SEND', peer_id, 'folder-out', '0', folder)
            assert sent.get('ok') == '1'
            fields, _ = receive(peer, 0x20, packet_no=sent.get('packet'))
            file_id = int(fields[5].split(b'\0')[1].split(b':')[0])
            send(peer, 0x21, fields[1])
            request, _ = packet(0x62 | 0x00800000, f'{int(fields[1]):x}:{file_id:x}:')
            with socket.create_connection(('127.0.0.1', PORT), timeout=8) as transfer:
                transfer.sendall(request)
                data = bytearray()
                while True:
                    chunk = transfer.recv(65536)
                    if not chunk:
                        break
                    data.extend(chunk)
            assert read_directory_stream(bytes(data)) == {'嵌套文件夹/子目录/资料.txt': content, '嵌套文件夹/空文件.txt': b''}
            print('PASS folder sending, nested Unicode paths, empty files and directories', flush=True)

            server = socket.socket()
            server.bind(('127.0.0.1', PEER_PORT))
            server.listen()
            send(peer, 0x20 | 0x100 | 0x00800000 | 0x00200000, 'folder-in', f'0:接收目录:0:{int(time.time()):x}:2:\a'.encode())
            message = wait_for(lambda: state_message('folder-in', 'in'))
            assert call('RECEIVE', message.get('id'), destination).get('ok') == '1'
            transfer, _ = server.accept()
            with transfer:
                request = transfer.recv(65536)
                assert int(request.split(b':', 5)[4]) & 255 == 0x62, request
                data = directory_header('接收目录', 0, 2) + directory_header('子目录', 0, 2)
                data += directory_header('资料.txt', len(content), 1) + content
                data += directory_header('.', 0, 3) + directory_header('空文件.txt', 0, 1) + directory_header('.', 0, 3)
                transfer.sendall(data)
            wait_for(lambda: state_message('folder-in', 'in').get('transfer') == 'complete')
            assert (destination / '接收目录' / '子目录' / '资料.txt').read_bytes() == content
            assert (destination / '接收目录' / '空文件.txt').read_bytes() == b''
            server.close()
            print('PASS folder receiving, exact content and nested structure', flush=True)

        encryption_test(peer, peer_id, capabilities)

        send(peer, 4 | capabilities, '互通测试设备', b'QA\0')
        wait_for(lambda: next(host for host in call('STATE').find('hosts') if host.get('id') == peer_id).get('encryption') == '0')
        send(peer, 2, '')
        wait_for(lambda: next(host for host in call('STATE').find('hosts') if host.get('id') == peer_id).get('online') == '0')
        sent = call('SEND', peer_id, 'offline-persistent', '0')
        assert sent.get('ok') == '1'
        wait_for(lambda: state_message('offline-persistent', 'out').get('delivery') == 'queued')
        stop()
        start()
        wait_for(lambda: state_message('offline-persistent', 'out').get('delivery') == 'queued')
        send(peer, 1 | capabilities, '互通测试设备', b'QA\0')
        wait_for(lambda: next(host for host in call('STATE').find('hosts') if host.get('id') == peer_id).get('online') == '1')
        fields, _ = receive(peer, 0x20, 20, packet_no=sent.get('packet'))
        assert b'offline-persistent' in fields[5]
        send(peer, 0x21, fields[1])
        wait_for(lambda: state_message('offline-persistent', 'out').get('delivery') == 'delivered')
        print('PASS offline queue survives engine restart and delivers on re-entry', flush=True)
    stop()


if __name__ == '__main__':
    try:
        main()
    finally:
        stop()

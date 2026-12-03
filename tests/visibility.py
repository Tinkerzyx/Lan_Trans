"""Real Windows native engine visibility, isolated ports and synthetic peers."""
import hashlib
import socket
import time

from native_api import NativeEngine


def available_port():
    for _ in range(100):
        with socket.socket() as tcp, socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as udp:
            tcp.bind(('127.0.0.1', 0))
            port = tcp.getsockname()[1]
            try:
                udp.bind(('127.0.0.1', port))
            except OSError:
                continue
            return port
    raise AssertionError('No isolated TCP/UDP port')


def main():
    engine = NativeEngine()
    port = available_port()
    peers = []
    sequence = int(time.time())
    token = 'LT3-' + hashlib.sha256(b'Windows visibility synthetic remote').hexdigest()
    peer_id = 'device-' + token[4:]
    capabilities = 0x01800000

    def peer():
        sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        sock.bind(('127.0.0.1', 0))
        sock.settimeout(.05)
        peers.append(sock)
        return sock

    def send(sock, mode, body='', identity=token):
        nonlocal sequence
        sequence += 1
        sock.sendto(f'1:{sequence}:{identity}:VISIBILITY-TEST:{mode | capabilities}:{body}\0'.encode('utf-8'), ('127.0.0.1', port))

    def take(sock, seconds):
        frames = []
        deadline = time.monotonic() + seconds
        while time.monotonic() < deadline:
            try:
                data, _ = sock.recvfrom(65535)
            except socket.timeout:
                continue
            fields = data.split(b':', 5)
            assert len(fields) == 6 and fields[0] == b'1', 'Synthetic peer expects legacy envelopes'
            frames.append((int(fields[4]) & 255, fields))
        return frames

    def wait(predicate, seconds=5):
        deadline = time.monotonic() + seconds
        while time.monotonic() < deadline:
            result = predicate()
            if result:
                return result
            time.sleep(.02)
        raise AssertionError('Visibility condition timed out')

    def host(identity=peer_id):
        return next((h for h in engine.call('STATE').find('hosts') if h.get('id') == identity), None)

    try:
        assert engine.start(port).get('ok') == '1'
        initial = engine.call('STATE')
        assert initial.get('visible') == '1'
        local_id = initial.get('deviceId')
        first = peer()
        assert engine.call('DISCOVER', '127.0.0.1', first.getsockname()[1]).get('ok') == '1'
        assert any(mode == 1 for mode, _ in take(first, .3))
        send(first, 3, 'Visibility remote')
        wait(lambda: host() is not None and host().get('online') == '1')
        take(first, .3)

        # Entry can enqueue a delayed answer. Both transitions clear that queue.
        send(first, 1, 'Visibility remote')
        engine.call('STATE')
        assert engine.call('VISIBLE', 0).get('visible') == '0'
        assert any(mode == 2 for mode, _ in take(first, .4)), 'Hidden sends direct EXIT to known peer'
        assert engine.call('STATE').get('visible') == '0'
        assert engine.call('VISIBLE', 0).get('visible') == '0'
        assert not any(mode == 2 for mode, _ in take(first, .15)), 'Same state is idempotent'
        for value in (2, 0xffffffff):
            assert engine.call('VISIBLE', value).get('ok') == '0'
            assert engine.call('STATE').get('visible') == '0'

        second = peer()
        second_token = 'LT3-' + hashlib.sha256(b'Windows visibility second remote').hexdigest()
        send(second, 1, 'Second remote', second_token)
        wait(lambda: host('device-' + second_token[4:]) is not None)
        assert not any(mode in (1, 3, 4) for mode, _ in take(second, .3))
        send(first, 4, 'Profile while hidden')
        send(first, 0x72 | 0x2000, '40500004')
        assert any(mode == 0x73 for mode, _ in take(first, .4)), 'Public key reply remains available'
        send(first, 0x20 | 0x100, 'hidden inbound text')
        wait(lambda: any(m.findtext('body') == 'hidden inbound text' for m in engine.call('STATE').find('messages')))
        assert any(mode == 0x21 for mode, _ in take(first, .3)), 'Hidden still receipts chat'
        sent = engine.call('SEND', peer_id, 'hidden outbound text', '0')
        assert sent.get('ok') == '1'
        sent_frame = wait(lambda: next((f for mode, f in take(first, .2) if mode == 0x20 and f[1].decode() == sent.get('packet')), None))
        assert sent_frame[5].split(b'\0')[0] == b'hidden outbound text'
        send(first, 0x21, sent.get('packet'))
        wait(lambda: any(m.get('direction') == 'out' and m.get('delivery') == 'delivered' for m in engine.call('STATE').find('messages')))

        assert engine.call('PROFILE', 'Hidden local profile').get('ok') == '1'
        assert engine.call('POLICY', 'off').get('ok') == '1'
        assert engine.call('REFRESH').get('ok') == '1'
        assert engine.call('DISCOVER', '127.0.0.1', second.getsockname()[1]).get('ok') == '1'
        # Includes the ten-second heartbeat and queued/direct presence replies.
        frames = take(first, 11) + take(second, .2)
        assert not any(mode in (1, 3, 4) for mode, _ in frames), 'Hidden leaked online presence'
        assert engine.call('STATE').get('deviceId') == local_id
        print('PASS hidden EXIT, quiet replies/profile/refresh/heartbeat, passive discovery and bidirectional chat')

        send(first, 2)
        wait(lambda: host().get('online') == '0')
        send(first, 0x72 | 0x2000, '40500004')
        send(first, 0x20 | 0x100, 'offline peer message')
        wait(lambda: any(m.findtext('body') == 'offline peer message' for m in engine.call('STATE').find('messages')))
        assert host().get('online') == '0', 'Key/chat after EXIT cannot resurrect remote presence'
        take(first, .2)
        assert engine.call('VISIBLE', 1).get('visible') == '1'
        assert any(mode == 1 for mode, _ in take(first, .4))
        assert any(mode == 1 for mode, _ in take(second, .2))
        assert engine.call('STATE').get('visible') == '1'
        assert any(m.findtext('body') == 'hidden inbound text' for m in engine.call('STATE').find('messages'))
        send(first, 1)
        wait(lambda: host().get('online') == '1')
        engine.stop()
        assert engine.start(available_port()).get('ok') == '1'
        assert engine.call('STATE').get('visible') == '1'
        print('PASS online restoration, retained history/identity, EXIT then key/chat stays offline, invalid values and restart default')
    finally:
        engine.stop()
        for sock in peers:
            sock.close()


if __name__ == '__main__':
    main()

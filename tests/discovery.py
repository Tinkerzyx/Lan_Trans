import hashlib
import socket
import time

from native_api import NativeEngine


def available_port():
    with socket.socket() as tcp:
        tcp.bind(('0.0.0.0', 0))
        return tcp.getsockname()[1]


def main():
    engine = NativeEngine()
    port = available_port()
    sequence = int(time.time())
    capabilities = 0x01000000 | 0x00800000 | 0x00200000
    first_id = hashlib.sha256(b'fixture-machine-A').hexdigest()
    second_id = hashlib.sha256(b'fixture-machine-B').hexdigest()
    first_token = 'LT3-' + first_id
    second_token = 'LT3-' + second_id
    peers = []

    def peer(address='127.0.0.1'):
        sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        sock.bind((address, 0))
        sock.settimeout(0.2)
        peers.append(sock)
        return sock

    def send(sock, token, mode=1, name='Administrator', hostname='SAME-NAME'):
        nonlocal sequence
        sequence += 1
        packet = f'1:{sequence}:{token}:{hostname}:{mode | capabilities}:{name}'.encode() + b'\0'
        sock.sendto(packet, ('127.0.0.1', port))

    def wait_for(predicate, timeout=6):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            result = predicate()
            if result is not False and result is not None:
                return result
            time.sleep(0.05)
        raise AssertionError('Discovery condition timed out')

    def host(device):
        return next((entry for entry in engine.call('STATE').find('hosts') if entry.get('id') == 'device-' + device), None)

    def receive(sock, wanted, timeout=6):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            try:
                data, _ = sock.recvfrom(65535)
            except socket.timeout:
                continue
            fields = data.split(b':', 5)
            if len(fields) == 6 and int(fields[4]) & 255 == wanted:
                return fields
        raise AssertionError('No discovery packet: ' + str(wanted))

    try:
        assert engine.start(port).get('ok') == '1'
        local_id = engine.call('STATE').get('deviceId')
        assert local_id.startswith('device-') and len(local_id) == 71
        first = peer()
        assert engine.call('DISCOVER', '127.0.0.1', first.getsockname()[1]).get('ok') == '1'
        receive(first, 1)
        receive(first, 1, timeout=12)
        print('PASS a lost initial directed discovery is retried automatically without a UI refresh', flush=True)
        send(first, first_token, 3)
        wait_for(lambda: host(first_id))
        receive(first, 1)
        print('PASS one-way ANSENTRY triggers a bounded direct discovery challenge', flush=True)
        second = peer()
        send(second, second_token)
        wait_for(lambda: host(second_id))
        assert host(first_id).get('name') == host(second_id).get('name') == 'Administrator'
        assert host(first_id).get('id') != host(second_id).get('id')
        print('PASS identical display names, hostnames and source IP do not merge different device IDs', flush=True)
        send(first, first_token, 0x20 | 0x100, 'machine-A history')
        send(second, second_token, 0x20 | 0x100, 'machine-B history')
        wait_for(lambda: len([entry for entry in engine.call('STATE').find('messages') if entry.findtext('body') in ('machine-A history', 'machine-B history')]) == 2)
        histories = {entry.findtext('body'): entry.get('peer') for entry in engine.call('STATE').find('messages')}
        assert histories['machine-A history'] == 'device-' + first_id
        assert histories['machine-B history'] == 'device-' + second_id
        moved = peer('127.0.0.2')
        send(moved, first_token, 1, 'Renamed', 'RENAMED-PC')
        wait_for(lambda: host(first_id).get('address') == '127.0.0.2')
        current = host(first_id)
        assert current.get('name') == 'Renamed' and current.get('port') == str(moved.getsockname()[1])
        send(first, first_token, 2)
        time.sleep(.2)
        assert host(first_id).get('online') == '1', 'Late exit from an old endpoint must not take the current route offline'
        assert len([entry for entry in engine.call('STATE').find('hosts') if entry.get('id') == 'device-' + first_id]) == 1
        assert engine.call('SEND', 'device-' + first_id, 'follow-up', '0').get('ok') == '1'
        assert receive(moved, 0x20)[5].split(b'\0')[0] == b'follow-up'
        print('PASS IP, port, nickname and hostname changes retain one contact and route to its latest direct endpoint', flush=True)
        send(moved, first_token, 4, 'Renamed', 'RENAMED-PC')
        receive(moved, 3)
        print('PASS profile notification replies directly to repair asymmetric discovery', flush=True)
        engine.call('REFRESH')
        receive(moved, 1)
        send(moved, first_token, 1, 'Renamed', 'RENAMED-PC')
        engine.call('REFRESH')
        receive(moved, 1)
        print('PASS manual refresh is not throttled by the upstream entry window and probes known endpoints', flush=True)
        send(moved, first_token, 2, 'Renamed', 'RENAMED-PC')
        wait_for(lambda: host(first_id).get('online') == '0')
        send(moved, first_token, 1, 'Renamed', 'RENAMED-PC')
        wait_for(lambda: host(first_id).get('online') == '1')
        self_peer = peer()
        send(self_peer, 'LT3-' + local_id[7:], 1, 'self-other-port')
        time.sleep(.3)
        assert all(entry.get('id') != local_id for entry in engine.call('STATE').find('hosts'))
        wait_for(lambda: host(second_id).get('online') == '0', timeout=48)
        print('PASS self aliases are excluded; explicit exit, re-entry and missing-heartbeat expiry update online state', flush=True)
        engine.stop()
        assert engine.start(available_port()).get('ok') == '1'
        assert engine.call('STATE').get('deviceId') == local_id
        print('PASS restart and port changes do not change this machine identity', flush=True)
    finally:
        engine.stop()
        for sock in peers:
            sock.close()


if __name__ == '__main__':
    main()

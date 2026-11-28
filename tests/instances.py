import concurrent.futures
import json
import socket
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

from native_api import NativeEngine


def available_port():
    for attempt in range(100):
        with socket.socket() as tcp, socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as udp:
            tcp.bind(('0.0.0.0', 0))
            port = tcp.getsockname()[1]
            try:
                udp.bind(('0.0.0.0', port))
                return port
            except OSError:
                continue
    raise AssertionError('No TCP/UDP port available')


def peer(port):
    engine = NativeEngine()
    try:
        assert engine.start(port).get('ok') == '1'
        engine.call('PROFILE', 'LanTrans B')
        print(json.dumps({'ready': True}), flush=True)
        for line in sys.stdin:
            request = json.loads(line)
            result = engine.call(request['operation'], *request.get('arguments', []))
            print(json.dumps({'xml': ET.tostring(result, encoding='unicode')}), flush=True)
    finally:
        engine.stop()


def main():
    engine = NativeEngine()
    local_port = available_port()
    remote_port = available_port()
    while remote_port == local_port:
        remote_port = available_port()
    remote = subprocess.Popen([sys.executable, __file__, '--peer', str(remote_port)], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, encoding='utf-8')
    reader = concurrent.futures.ThreadPoolExecutor(max_workers=1)

    def response():
        line = reader.submit(remote.stdout.readline).result(timeout=15)
        if not line:
            raise AssertionError('Peer stopped unexpectedly: ' + remote.stderr.read())
        return json.loads(line)

    def call_peer(operation, *arguments):
        remote.stdin.write(json.dumps({'operation': operation, 'arguments': arguments}) + '\n')
        remote.stdin.flush()
        return ET.fromstring(response()['xml'])

    try:
        assert response()['ready']
        assert engine.start(local_port).get('ok') == '1'
        assert engine.call('PROFILE', 'LanTrans A').get('ok') == '1'
        engine.call('DISCOVER', '127.0.0.1', remote_port)
        identity = engine.call('STATE').get('deviceId')
        assert identity == call_peer('STATE').get('deviceId'), 'Identity must belong to this machine, not process, nickname, port or key container'
        time.sleep(2)
        assert not any(host.get('id') == identity for host in engine.call('STATE').find('hosts'))
        assert not any(host.get('id') == identity for host in call_peer('STATE').find('hosts'))
        assert call_peer('PROFILE', 'Administrator').get('ok') == '1'
        assert call_peer('STATE').get('deviceId') == identity
        print('PASS independent native test hosts on this machine use the same device ID despite different processes, ports and nicknames; self aliases are excluded', flush=True)
    finally:
        engine.stop()
        remote.stdin.close()
        try:
            remote.wait(timeout=10)
        except subprocess.TimeoutExpired:
            remote.kill()
            remote.wait(timeout=5)
        reader.shutdown(wait=False)


if __name__ == '__main__':
    if len(sys.argv) > 1 and sys.argv[1] == '--peer':
        peer(int(sys.argv[2]))
    else:
        main()

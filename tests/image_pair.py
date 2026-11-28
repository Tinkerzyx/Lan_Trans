import base64
import concurrent.futures
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import xml.etree.ElementTree as ET

from instances import available_port
from native_api import NativeEngine


def main():
    engine = NativeEngine()
    local_port, remote_port = available_port(), available_port()
    while local_port == remote_port:
        remote_port = available_port()
    environment = dict(os.environ, LANTRANS_ENGINE_PATH=os.environ['LANTRANS_PEER_ENGINE_PATH'])
    remote = subprocess.Popen([sys.executable, str(Path(__file__).with_name('instances.py')), '--peer', str(remote_port)], env=environment, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, encoding='utf-8')
    reader = concurrent.futures.ThreadPoolExecutor(max_workers=1)

    def response():
        line = reader.submit(remote.stdout.readline).result(timeout=20)
        assert line, 'Peer exited unexpectedly'
        return json.loads(line)

    def peer(operation, *arguments):
        remote.stdin.write(json.dumps({'operation': operation, 'arguments': [str(value) for value in arguments]}) + '\n')
        remote.stdin.flush()
        return ET.fromstring(response()['xml'])

    def wait(predicate):
        deadline = time.monotonic() + 20
        while time.monotonic() < deadline:
            value = predicate()
            if value:
                return value
            time.sleep(0.1)
        raise AssertionError('Paired engine condition timed out')

    try:
        assert response()['ready']
        assert engine.start(local_port).get('ok') == '1'
        local_id, peer_id = engine.call('STATE').get('deviceId'), peer('STATE').get('deviceId')
        assert local_id != peer_id
        engine.call('DISCOVER', '127.0.0.1', remote_port)
        peer('DISCOVER', '127.0.0.1', local_port)
        wait(lambda: any(host.get('id') == peer_id for host in engine.call('STATE').find('hosts')))
        wait(lambda: any(host.get('id') == local_id for host in peer('STATE').find('hosts')))
        with tempfile.TemporaryDirectory(prefix='LanTrans-paired-image-') as directory:
            root = Path(directory)
            payload = base64.b64decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aL1kAAAAASUVORK5CYII=')
            picture = root / '真实引擎图片.png'
            picture.write_bytes(payload)
            assert engine.call('IMAGE', peer_id, picture).get('ok') == '1'
            incoming = wait(lambda: next((node for node in peer('STATE').find('messages') if node.get('direction') == 'in' and node.get('peer') == local_id), None))
            assert incoming.get('kind') == 'image', ET.tostring(incoming, encoding='unicode')
            assert incoming.get('encrypted') == '1', ET.tostring(incoming, encoding='unicode')
            destination = root / 'receiver'
            destination.mkdir()
            assert peer('RECEIVE', incoming.get('id'), destination).get('ok') == '1'
            wait(lambda: next(node for node in peer('STATE').find('messages') if node.get('id') == incoming.get('id')).get('transfer') == 'complete')
            assert (destination / picture.name).read_bytes() == payload
            assert peer('IMAGE', local_id, picture).get('ok') == '1'
            reverse = wait(lambda: next((node for node in engine.call('STATE').find('messages') if node.get('direction') == 'in' and node.get('peer') == peer_id), None))
            assert reverse.get('kind') == 'image' and reverse.get('encrypted') == '1', ET.tostring(reverse, encoding='unicode')
            reverse_destination = root / 'reverse'
            reverse_destination.mkdir()
            assert engine.call('RECEIVE', reverse.get('id'), reverse_destination).get('ok') == '1'
            wait(lambda: next(node for node in engine.call('STATE').find('messages') if node.get('id') == reverse.get('id')).get('transfer') == 'complete')
            assert (reverse_destination / picture.name).read_bytes() == payload
            print('PASS two actual engines preserve image kind through real encrypted send/receive and exact-byte TCP download in both directions')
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
    main()

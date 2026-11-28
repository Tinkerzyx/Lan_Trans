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


def main():
    root = Path(__file__).resolve().parents[1]
    peer_dll = root / 'build' / 'image-peer' / 'LanTrans.Peer.dll'
    if not peer_dll.is_file():
        raise RuntimeError('Build the isolated peer fixture using tests/image-pair.ps1 first')
    client_port, peer_port = available_port(), available_port()
    while peer_port == client_port:
        peer_port = available_port()
    data = Path(os.environ['LOCALAPPDATA']) / 'LanTrans' / ('win7-test-' + str(client_port))
    assert not data.exists(), 'Test profile already exists'
    env = dict(os.environ, LANTRANS_ENGINE_PATH=str(peer_dll))
    startup = subprocess.STARTUPINFO()
    startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
    startup.wShowWindow = 0
    client = subprocess.Popen([str(root / 'build' / 'win7' / 'LanTrans-Win7.exe'), '--test-port', str(client_port)], startupinfo=startup)
    peer = subprocess.Popen([sys.executable, str(root / 'tests' / 'instances.py'), '--peer', str(peer_port)], env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, encoding='utf-8')
    reader = concurrent.futures.ThreadPoolExecutor(max_workers=1)

    def response():
        line = reader.submit(peer.stdout.readline).result(timeout=20)
        if not line:
            raise RuntimeError('Peer exited: ' + peer.stderr.read())
        return json.loads(line)

    def call(operation, *args):
        peer.stdin.write(json.dumps({'operation': operation, 'arguments': [str(x) for x in args]}) + '\n')
        peer.stdin.flush()
        return ET.fromstring(response()['xml'])

    def wait(predicate, timeout=35):
        until = time.monotonic() + timeout
        while time.monotonic() < until:
            if client.poll() is not None:
                raise RuntimeError('Client exited: ' + str(client.returncode))
            value = predicate()
            if value is not None and value is not False:
                return value
            time.sleep(.3)
        raise RuntimeError('Timed out waiting for native client')

    def saved_image():
        try:
            state = ET.parse(data / 'history.xml').getroot()
            return next((node for node in state.find('messages') if node.get('kind') == 'image' and node.get('imageState') == 'ready'), None)
        except (OSError, ET.ParseError):
            return None

    try:
        assert response()['ready']
        wait(lambda: (data / 'history.xml').exists())
        assert call('DISCOVER', '127.0.0.1', client_port).get('ok') == '1'
        try:
            host = wait(lambda: next((node for node in call('STATE').find('hosts') if node.get('port') == str(client_port)), None))
        except RuntimeError:
            print('peer host ports:', [(node.get('port'), node.get('online')) for node in call('STATE').find('hosts')], 'client port:', client_port, flush=True)
            raise
        target = host.get('id')
        assert target and target.startswith('device-')
        # Existing paired-engine tests use this image; keep the exact bytes for cache verification.
        content = base64.b64decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aL1kAAAAASUVORK5CYII=')
        with tempfile.TemporaryDirectory(prefix='LanTrans-win7-image-') as temporary:
            image = Path(temporary) / '测试图片.png'
            image.write_bytes(content)
            assert call('IMAGE', target, image).get('ok') == '1'
            received = wait(saved_image)
            cached = Path(received.get('imagePath'))
            assert cached.is_file() and cached.read_bytes() == content
        print('PASS separate real peer -> Win7 native client image classification, automatic TCP cache, validation and original bytes')
    finally:
        client.terminate()
        client.wait(timeout=10)
        if peer.poll() is None:
            peer.stdin.close()
            try:
                peer.wait(timeout=10)
            except subprocess.TimeoutExpired:
                peer.kill()
                peer.wait(timeout=5)
        reader.shutdown(wait=False)


if __name__ == '__main__':
    main()

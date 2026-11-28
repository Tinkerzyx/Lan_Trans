import struct
import zlib
from pathlib import Path
import subprocess
import tempfile
import time
import xml.etree.ElementTree as ET

from instances import available_port
from native_api import NativeEngine


def main():
    engine = NativeEngine()
    local_port, peer_port = available_port(), available_port()
    while local_port == peer_port:
        peer_port = available_port()
    root = Path(__file__).resolve().parents[1]
    host = root / 'build' / 'image-peer' / 'ImagePeerHost.exe'
    with tempfile.TemporaryDirectory(prefix='LanTrans-image-ui-') as temporary:
        folder = Path(temporary)
        report, saved = folder / 'peer.xml', folder / 'saved.png'
        screenshot = root / 'ui-real-image-receiver.png'
        receiver = subprocess.Popen([str(host), str(peer_port), str(report), str(screenshot), str(saved)], creationflags=subprocess.CREATE_NO_WINDOW)

        def wait(predicate):
            deadline = time.monotonic() + 35
            while time.monotonic() < deadline:
                if Path(str(report) + '.error').exists():
                    raise AssertionError(Path(str(report) + '.error').read_text(encoding='utf-8-sig'))
                try:
                    result = predicate()
                    if result is not None and result is not False:
                        return result
                except (FileNotFoundError, ET.ParseError):
                    pass
                time.sleep(0.1)
            raise AssertionError('Actual image receiver timed out: ' + (report.read_text(encoding='utf-8') if report.exists() else 'no report'))

        try:
            state = wait(lambda: ET.parse(report).getroot())
            assert engine.start(local_port).get('ok') == '1'
            peer_id = state.get('deviceId')
            engine.call('DISCOVER', '127.0.0.1', peer_port)
            wait(lambda: any(host.get('id') == peer_id for host in engine.call('STATE').find('hosts')))
            def chunk(kind, data):
                return struct.pack('>I', len(data)) + kind + data + struct.pack('>I', zlib.crc32(kind + data) & 0xffffffff)
            pixels = b''.join(b'\0' + b''.join(b'\xdc\xf5\xe5' if 40 < column < 120 and 25 < row < 75 else b'\x13\x75\x68' for column in range(160)) for row in range(100))
            payload = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', 160, 100, 8, 2, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(pixels)) + chunk(b'IEND', b'')
            picture = folder / '混合发送图片.png'
            picture.write_bytes(payload)
            document = folder / 'ordinary.txt'
            document.write_text('keep manual', encoding='utf-8')
            assert engine.call('SEND', peer_id, 'mixed ordinary attachment', '0', document).get('ok') == '1'
            for attempt in range(2):
                assert engine.call('IMAGE', peer_id, picture).get('ok') == '1'
            complete = wait(lambda: (state if (state := ET.parse(report).getroot()).get('phase') == 'complete' else None))
            assert complete.get('title') == 'LanTrans Ver. ' + (root / 'VERSION.txt').read_text().strip()
            assert saved.read_bytes() == payload
            paths = [node.get('imagePath') for node in complete.findall('message')]
            assert len(paths) == len(set(paths)) == 2
            assert all(Path(path).read_bytes() == payload for path in paths)
            assert receiver.wait(timeout=10) == 0
            print('PASS real encrypted sender -> WPF receiver: mixed messages, two automatic cached thumbnails, independent viewer, original-byte saving and exact version title')
        finally:
            engine.stop()
            if receiver.poll() is None:
                receiver.terminate()
                receiver.wait(timeout=10)


if __name__ == '__main__':
    main()

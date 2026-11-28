import base64
import socket
import sys
import time
from native_api import NativeEngine


port = int(sys.argv[1])
engine = NativeEngine()
assert engine.start(port).get('ok') == '1'
try:
    if sys.argv[2] == 'write':
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as peer:
            peer.bind(('127.0.0.1', 0))
            peer.sendto(b'1:1:persistence:TEST:25165825:persistent\0', ('127.0.0.1', port))
            peer_id = base64.b64encode(b'persistence\nTEST').decode()
            deadline = time.monotonic() + 5
            while time.monotonic() < deadline:
                if any(host.get('id') == peer_id for host in engine.call('STATE').find('hosts')):
                    break
                time.sleep(.05)
            else:
                raise AssertionError('Peer not discovered')
            peer.sendto(b'1:2:persistence:TEST:2:\0', ('127.0.0.1', port))
            deadline = time.monotonic() + 5
            while time.monotonic() < deadline:
                if any(host.get('id') == peer_id and host.get('online') == '0' for host in engine.call('STATE').find('hosts')):
                    break
                time.sleep(.05)
            assert engine.call('SEND', peer_id, 'persist-across-processes', '0').get('ok') == '1'
    else:
        assert any(message.findtext('body') == 'persist-across-processes' and message.get('delivery') == 'queued'
                   for message in engine.call('STATE').find('messages'))
finally:
    engine.stop()

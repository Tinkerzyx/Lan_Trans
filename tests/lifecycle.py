import concurrent.futures
import ctypes
import os
import socket
import subprocess
import sys
import time
from pathlib import Path

from native_api import NativeEngine


def available_port():
    last_error = None
    for attempt in range(100):
        with socket.socket() as probe, socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as udp:
            probe.bind(('0.0.0.0', 0))
            port = probe.getsockname()[1]
            try:
                udp.bind(('0.0.0.0', port))
            except OSError as error:
                last_error = error
                # A just-stopped integration process can still own its UDP
                # port briefly; do not burn all candidates in one tight loop.
                time.sleep(.02)
                continue
            return port
    raise AssertionError('No available TCP/UDP test port: ' + repr(last_error))


def assert_released(port):
    for kind in (socket.SOCK_DGRAM, socket.SOCK_STREAM):
        with socket.socket(socket.AF_INET, kind) as probe:
            probe.bind(('0.0.0.0', port))


def main():
    engine = NativeEngine()
    assert engine.call('STATE').get('ok') == '0'
    assert engine.start(0).get('ok') == '0'
    assert engine.start(65536).get('ok') == '0'
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as busy:
        busy.bind(('0.0.0.0', 0))
        port = busy.getsockname()[1]
        assert engine.start(port).get('ok') == '0'
    with socket.socket() as busy:
        busy.bind(('0.0.0.0', 0))
        busy.listen()
        assert engine.start(busy.getsockname()[1]).get('ok') == '0'
    print('PASS invalid and occupied ports return errors without terminating host', flush=True)
    for iteration in range(6):
        port = available_port()
        result = engine.start(port)
        assert result.get('ok') == '1', result.attrib
        assert int(result.get('pid')) == os.getpid()
        assert engine.start(port).get('ok') == '0'
        assert engine.call('DISCOVER', '127.0.0.1', -1).get('ok') == '0'
        assert engine.call('SEND', 'unknown', 'body', '0').get('ok') == '0'
        with concurrent.futures.ThreadPoolExecutor(max_workers=4) as executor:
            results = list(executor.map(lambda value: engine.call('STATE'), range(12)))
        assert all(state.tag == 'state' and int(state.get('pid')) == os.getpid() for state in results)
        assert engine.stop().get('ok') == '1'
        assert engine.stop().get('ok') == '1'
        assert engine.call('STATE').get('ok') == '0'
        assert_released(port)
    print('PASS 6 start/stop cycles, concurrent calls, double-stop and UDP/TCP port release', flush=True)
    active_transfer_shutdown(engine)
    base = Path(__file__).resolve().parent
    port = available_port()
    result = subprocess.run([sys.executable, str(base / 'persistence_host.py'), str(port), 'write'], capture_output=True, text=True, timeout=20)
    assert result.returncode == 0, result.stdout + result.stderr
    result = subprocess.run([sys.executable, str(base / 'persistence_host.py'), str(port), 'read'], capture_output=True, text=True, timeout=20)
    assert result.returncode == 0, result.stdout + result.stderr
    print('PASS offline queue reload in a fresh host process', flush=True)


def active_transfer_shutdown(engine):
    port = available_port()
    assert engine.start(port).get('ok') == '1'
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as peer, socket.socket() as server:
            server.bind(('127.0.0.1', 0))
            server.listen()
            peer.bind(('127.0.0.1', server.getsockname()[1]))
            peer.sendto(b'1:100:stalled:TEST:10486048:shutdown-transfer\0' + f'0:stalled.bin:100000:{int(time.time()):x}:1:\a'.encode(), ('127.0.0.1', port))
            deadline = time.monotonic() + 5
            message = None
            while time.monotonic() < deadline:
                message = next((entry for entry in engine.call('STATE').find('messages') if entry.findtext('body') == 'shutdown-transfer'), None)
                if message is not None:
                    break
                time.sleep(.05)
            assert message is not None
            import tempfile
            with tempfile.TemporaryDirectory(prefix='LanTrans-shutdown-') as destination:
                assert engine.call('RECEIVE', message.get('id'), destination).get('ok') == '1'
                server.settimeout(5)
                transfer, _ = server.accept()
                with transfer:
                    transfer.recv(65536)
                    start = time.monotonic()
                    assert engine.stop().get('ok') == '1'
                    assert time.monotonic() - start < 5
        assert_released(port)
        print('PASS stop cancels an active stalled transfer and releases sockets', flush=True)
    finally:
        engine.stop()


if __name__ == '__main__':
    main()

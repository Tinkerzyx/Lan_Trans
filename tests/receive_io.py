"""R6W: actual encrypted Windows receiver, isolated sockets and synthetic files.

Pause hooks exist only in the separately compiled ReceiveIoTest DLL. Never set
production device identity or touch a running GUI client's files/ports.
"""
import os
import sys
import time
import socket
import tempfile
from pathlib import Path

case = sys.argv[1]
phase = {'write': 4, 'flush': 5, 'metadata': 8, 'cancel': 4}.get(case, 0)
os.environ['LT_TEST_IO_PHASE'] = str(phase)
os.environ['LT_TEST_IO_DELAY_MS'] = '2500'
import ipdict_file_pair as ref
from ipdict_file_pair import win, chat, rsa


def header(name, size, kind):
    raw = f'0000:{name}:{size:x}:{kind:x}:14=6553f100:16=6553f100:'.encode()
    return f'{len(raw):04x}'.encode() + raw[4:]


def run():
    win.USER = 'LT3-' + __import__('hashlib').sha256(os.urandom(32)).hexdigest()
    win.start()
    peer = chat.Peer()
    traces = {}
    def state():
        snapshot = win.call('STATE')
        for trace in snapshot.findall('transferDiagnostics/trace'):
            traces[trace.get('sequence')] = dict(trace.attrib)
        return snapshot
    def wait(test, seconds=12):
        deadline = time.monotonic() + seconds
        while time.monotonic() < deadline:
            value = test()
            if value:
                return value
            time.sleep(.05)
        raise AssertionError(f'{case} wait timed out')
    try:
        win.send(peer.sock, 1 | ref.FLAGS, 'Receive IO synthetic peer', b'QA\0')
        win.wait_for(lambda: next((h for h in win.call('STATE').find('hosts') if h.get('name') == 'Receive IO synthetic peer'), None))
        win.send(peer.sock, 0x72, f'{chat.CAPS:x}')
        answer = peer.receive(lambda mode, data: mode == 0x73)
        exponent, modulus = answer[5].split(b'\0')[0].split(b':')[1].split(b'-')
        public = rsa.RSAPublicNumbers(int(exponent, 16), int(modulus, 16)).public_key()
        peer.public_reply()
        with tempfile.TemporaryDirectory(prefix='LanTrans-R6W-') as temporary, socket.socket() as server:
            root = Path(temporary)
            data = bytes(range(256)) * 257
            name = 'synthetic-tree'
            number = 0x667701
            metadata = [(b'FI', b'0'), (b'FN', name.encode()), (b'FS', f'{len(data):x}'.encode()), (b'MT', b'6553f100'), (b'FA', b'2')]
            meta = ref.pack(metadata)
            bare = meta[meta.index(b':', 4)+1:-2]
            file_bytes = f'{len(bare):x}:'.encode() + bare
            # Match the production IPDict list format used by the independent oracle.
            from verify_file_reference import file_list
            assert int(file_list(file_bytes)[0][b'FS'], 16) == len(data)
            offer = peer.seal(ref.inner(number, 0x20, 0x00E00100, b'R6W synthetic', [(b'FILE', file_bytes)]), public)
            server.bind(('127.0.0.1', win.PEER_PORT)); server.listen(1); server.settimeout(10)
            peer.sock.sendto(offer, ('127.0.0.1', win.PORT))
            def message():
                return next((m for m in state().find('messages') if m.get('direction') == 'in' and m.findtext('body') == 'R6W synthetic'), None)
            incoming = wait(message)
            destination = root / 'receive'; destination.mkdir()
            assert win.call('RECEIVE', incoming.get('id'), destination).get('ok') == '1'
            connection, _ = server.accept()
            with connection:
                connection.settimeout(6)
                request = bytearray()
                while not request.endswith(b'\0'):
                    request.extend(connection.recv(4096))
                packet, fields = ref.open_v1_request(bytes(request), peer, public)
                assert int(fields[0], 16) == number
                key = bytes.fromhex(fields[3])
                encoder = ref.cryptor(key, packet)
                tree = header(name, 0, 2) + header('payload.bin', len(data), 1) + data + header('.', 0, 3)
                if case == 'dense':
                    # 257 small ordinary files; header lengths never contribute to done.
                    data = bytes(range(256)) * 257
                    tree = header(name, 0, 2) + b''.join(header(f'item-{i}.bin',256,1)+bytes(range(256)) for i in range(257)) + header('.',0,3)
                if case == 'truncate':
                    tree = header(name, 0, 2) + header('payload.bin', len(data), 1) + data[:513]
                encrypted = encoder.update(tree) + encoder.finalize()
                if case == 'network':
                    # Headers + partial body, then keep socket open without progress.
                    cut = len(header(name, 0, 2)) + len(header('payload.bin', len(data), 1)) + 101
                    connection.sendall(encrypted[:cut])
                    wait(lambda: (state(), next((t for t in traces.values() if t.get('category') == '25' and t.get('io_phase') == '1' and int(t.get('io_recv_idle_ms', 0)) >= 1000), None))[1])
                    connection.sendall(encrypted[cut:])
                else:
                    connection.sendall(encrypted)
                if phase:
                    active = wait(lambda: (state(), next((t for t in traces.values() if t.get('category') == '25' and t.get('io_phase') == str(phase) and t.get('io_inflight') == '1'), None))[1])
                    assert int(active['io_active_ms']) >= 1000
                    assert message().get('transfer') != 'complete', 'unreturned disk call falsely completed'
                if case == 'cancel':
                    assert win.call('CANCEL', incoming.get('id')).get('ok') == '1'
                elif case == 'truncate':
                    connection.shutdown(socket.SHUT_WR)
                if case in ('cancel', 'truncate'):
                    wait(lambda: message().get('transfer') == 'error')
                else:
                    wait(lambda: message().get('transfer') == 'complete')
                    if case == 'dense':
                        assert len(list((destination/name).iterdir())) == 257
                        assert all((destination/name/f'item-{i}.bin').read_bytes()==bytes(range(256)) for i in range(257))
                    else:
                        assert (destination / name / 'payload.bin').read_bytes() == data
                wait(lambda: (state(), next((t for t in traces.values() if t.get('category') == '26'), None))[1])
                summary = next(t for t in traces.values() if t.get('category') == '26')
                assert int(summary['offer']) == number and int(summary['packet']) == packet
                assert int(summary['total']) == len(data) and summary['io_inflight'] == '0'
                assert summary['error'] == ('1' if case in ('cancel', 'truncate') else '0')
                if phase:
                    assert int(summary['io_max_ms']) >= 2400 and summary['io_max_phase'] == str(phase)
                assert int(summary['io_recv_count']) >= 2
                assert int(summary['io_gap_end_tick'])-int(summary['io_gap_start_tick']) == int(summary['io_gap_max_ms'])
                assert 0 <= int(summary['io_gap_start_done']) <= int(summary['io_gap_end_done']) <= len(data)
                if case in ('network','write','metadata'):
                    assert int(summary['io_gap_max_ms']) >= 1000
                if case in ('write','metadata'):
                    assert summary['io_gap_phase'] == str(phase)
                if case == 'metadata':
                    assert int(summary['io_metadata_ms']) >= 2400
                if case not in ('cancel', 'truncate'):
                    assert int(summary['done']) == len(data)
                body_events = [t for t in traces.values() if t.get('category') == '10' and int(t.get('offer', 0)) == number]
                assert len(body_events) == 1
                # Receiver must close the transport and release any file handle on failure.
                try:
                    assert connection.recv(1) == b''
                except ConnectionResetError:
                    assert case in ('cancel', 'truncate'), 'successful save unexpectedly reset TCP'
                for file in destination.rglob('payload.bin'):
                    file.rename(file.with_name('released.bin'))
            print(f'PASS actual encrypted receiver {case}: live phase, final summary, exact bytes or failed state, EOF/handle cleanup', flush=True)
    finally:
        peer.sock.close()
        win.stop()


if __name__ == '__main__':
    run()

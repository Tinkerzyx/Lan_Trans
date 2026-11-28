"""TEST ONLY: stdlib orchestration of real loopback packets and launcher reports."""
import os
from pathlib import Path
import shutil
import select
import signal
import socket
import subprocess
import tempfile
import threading
import time

ROOT = Path(__file__).resolve().parents[2]
PROBE = ROOT / 'build/discovery/discovery-probe'
TOKEN = 'LT3-' + 'f' * 64

class Peer:
    def __init__(self, respond=True, unrelated=False):
        self.sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.sock.bind(('127.0.0.1', 0))
        self.sock.settimeout(.05)
        self.other = socket.socket(socket.AF_INET, socket.SOCK_DGRAM) if unrelated else None
        if self.other:
            self.other.bind(('127.0.0.1', 0))
        self.port = self.sock.getsockname()[1]
        self.respond = respond
        self.stop = threading.Event()
        self.seen = threading.Event()
        self.names = []
        self.thread = threading.Thread(target=self.run, daemon=True)
        self.thread.start()
    def run(self):
        while not self.stop.is_set():
            try:
                data, address = self.sock.recvfrom(65535)
            except socket.timeout:
                continue
            fields = data.split(b':', 5)
            if len(fields) != 6:
                continue
            self.names.append(fields[5].split(b'\0')[0])
            self.seen.set()
            if self.respond and int(fields[4]) & 255 != 2:
                wire = f'1:5:{TOKEN}:WINDOWS-TEST:{3 | 0x1800000}:Windows fixture'.encode() + b'\0'
                (self.other or self.sock).sendto(wire, address)
    def close(self):
        self.stop.set()
        self.thread.join(1)
        self.sock.close()
        if self.other:
            self.other.close()

def probe_case(peer, expected, cancel=False, default=False, duration=350):
    args = [str(PROBE), '--target', '127.0.0.1', str(peer.port)]
    if not default:
        args.append(str(duration))
    process = subprocess.Popen(args, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    prefix = b''
    if cancel:
        assert peer.seen.wait(2), 'probe must actually send before cancellation'
        deadline = time.monotonic() + 2
        while b'TEST target_response source=' not in prefix and time.monotonic() < deadline:
            if select.select([process.stdout], [], [], .05)[0]:
                prefix += os.read(process.stdout.fileno(), 8192)
        if b'TEST target_response source=' not in prefix:
            process.kill(); process.communicate(timeout=2)
            raise AssertionError('wait for recorded target evidence before cancel')
        process.send_signal(signal.SIGINT)
    try:
        out = (prefix + process.communicate(timeout=4)[0]).decode()
    except subprocess.TimeoutExpired:
        process.kill(); process.communicate(timeout=2)
        raise AssertionError('probe exceeded automatic test deadline')
    assert process.returncode == expected, (process.returncode, out)
    assert b'LanTrans Mac TEST' in peer.names, peer.names
    if cancel:
        assert 'RESULT reason=cancelled' in out and 'target_response=1' in out, out
        if default:
            assert 'max_ms=90000' in out
    elif expected == 0:
        assert 'RESULT reason=deadline' in out and 'target_response=1' in out, out
    else:
        assert 'target_response=0' in out, out
        if peer.other:
            assert 'unrelated_source=' in out, out
    return out

def report(root, output):
    directories = sorted((root / 'build').glob('lan-test-*'), key=lambda x: x.stat().st_mtime_ns)
    assert directories, output
    path = directories[-1]
    result = dict(line.split('=', 1) for line in (path / 'report.txt').read_text().splitlines())
    return path, result

def launcher(root, args, expected, reason, data='', env=None, cancel=False, peer=None):
    old_logs = set((root / 'build').glob('lan-test-*/probe.log'))
    process = subprocess.Popen([str(root / 'tools/Start-Mac-Lan-Test.command')] + args,
                               stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env)
    if cancel:
        deadline = time.monotonic() + 12
        while time.monotonic() < deadline:
            logs = set((root / 'build').glob('lan-test-*/probe.log')) - old_logs
            if any('TEST target_response source=' in p.read_text(errors='replace') for p in logs) and peer.seen.is_set():
                break
            time.sleep(.05)
        assert peer.seen.is_set(), 'wait for actual probe traffic before cancel'
        process.send_signal(signal.SIGINT)
    try:
        out = process.communicate(data.encode(), timeout=15)[0].decode()
    except subprocess.TimeoutExpired:
        process.terminate()
        try:
            process.communicate(timeout=2)
        except subprocess.TimeoutExpired:
            process.kill(); process.communicate(timeout=2)
        raise AssertionError('launcher exceeded automatic test deadline')
    assert process.returncode == expected, (process.returncode, out)
    directory, result = report(root, out)
    assert result['reason'] == reason and int(result['exit']) == expected, (result, out)
    assert result['windows_contact'] == 'not_confirmed', result
    if result['phase'] == 'probe':
        assert result['preflight_exit'] == '0' and int(result['probe_exit']) == expected, result
    assert '报告目录' in out and str(directory) in out, out
    return directory, result

def main():
    script = ROOT / 'tools/Start-Mac-Lan-Test.command'
    assert os.access(script, os.X_OK) and b'\r' not in script.read_bytes(), 'executable + LF'
    for respond, unrelated, expected in [(True, False, 0), (False, False, 3), (True, True, 3)]:
        peer = Peer(respond, unrelated)
        try:
            probe_case(peer, expected)
        finally:
            peer.close()
    peer = Peer()
    try:
        probe_case(peer, 130, cancel=True, default=True)
    finally:
        peer.close()
    peer = Peer()
    try:
        probe_case(peer, 130, cancel=True, duration=180000)
        for port, duration in [('0', '350'), (str(peer.port), '180001')]:
            invalid = subprocess.run([str(PROBE), '--target', '127.0.0.1', port, duration], capture_output=True, timeout=2)
            assert invalid.returncode != 0
    finally:
        peer.close()
    # Real source copies exercise shell quoting and compiler paths with spaces/Chinese.
    with tempfile.TemporaryDirectory(prefix='launcher space 中文 ', dir=ROOT / 'build') as temp:
        root = Path(temp)
        for name in ('shared', 'tests', 'tools'):
            shutil.copytree(ROOT / name, root / name)
        for address in ('999.1.1.1', '224.0.0.1', '0.0.0.0', '127.0.0.1;touch nope'):
            launcher(root, [address], 2, 'invalid_input')
        for port in ('0', '65536', '99999'):
            launcher(root, ['127.0.0.1', port, '350'], 2, 'invalid_input')
        launcher(root, [], 130, 'cancelled', data='\n')
        env = dict(os.environ, CXX='/usr/bin/false')
        launcher(root, ['127.0.0.1', '30001', '200'], 1, 'startup_failed', env=env)
        for responds, expected, reason in [(True, 0, 'target_responded'), (False, 3, 'no_response')]:
            peer = Peer(responds)
            try:
                directory, result = launcher(root, ['127.0.0.1', str(peer.port), '350'], expected, reason)
                assert (directory / 'preflight.log').exists() and (directory / 'probe.log').exists()
                assert result['target_response'] == ('1' if responds else '0')
            finally:
                peer.close()
        peer = Peer()
        try:
            _, result = launcher(root, ['127.0.0.1', str(peer.port), '90000'], 130, 'cancelled', cancel=True, peer=peer)
            assert result['target_response'] == '1', result  # response is evidence, cancellation is never success.
        finally:
            peer.close()
    print('PASS TEST launcher/probe: real target, silent/unrelated sources, cancellation after response, validation, compile failure, reports, executable LF and Chinese/space paths')

if __name__ == '__main__':
    main()

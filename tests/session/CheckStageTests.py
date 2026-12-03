"""Verify failed, hung and cancelled checks cannot leave their fixture children alive."""
import os
from pathlib import Path
import signal
import subprocess
import sys
import tempfile
import time

runner = Path(__file__).resolve().parents[2] / 'tools' / 'run-check-stage.py'


def command(seconds, *args):
    return [sys.executable, str(runner), 'fixture', str(seconds), *args]


def dead(pid):
    result = subprocess.run(['ps', '-o', 'stat=', '-p', str(pid)], text=True, capture_output=True, check=False)
    return not result.stdout.strip() or result.stdout.strip().startswith('Z')


def assert_clean(marker):
    pids = [int(value) for value in marker.read_text().split()]
    deadline = time.monotonic() + 2
    while not all(dead(pid) for pid in pids) and time.monotonic() < deadline:
        time.sleep(.02)
    assert all(dead(pid) for pid in pids), 'fixture process group leaked'


def main():
    for invalid in ('nan', 'inf', '0', '-1'):
        rejected = subprocess.run(command(invalid, sys.executable, '-c', 'raise SystemExit(99)'), capture_output=True, timeout=5)
        assert rejected.returncode == 2, 'invalid deadline must fail before launch'
    success = subprocess.run(command(5, sys.executable, '-c', 'print("fixture output")'), capture_output=True, text=True, timeout=10)
    assert success.returncode == 0 and 'fixture output' in success.stdout and 'PASS fixture' in success.stdout
    failure = subprocess.run(command(5, sys.executable, '-c', 'raise SystemExit(7)'), capture_output=True, text=True, timeout=10)
    assert failure.returncode == 7 and 'FAIL fixture exit=7' in failure.stdout
    with tempfile.TemporaryDirectory(prefix='lantrans-check-stage-') as directory:
        root = Path(directory)
        fixture = root / 'stubborn.py'
        fixture.write_text('''import os,signal,subprocess,sys,time
from pathlib import Path
signal.signal(signal.SIGTERM,signal.SIG_IGN)
child=subprocess.Popen([sys.executable,'-c','import signal,time;signal.signal(signal.SIGTERM,signal.SIG_IGN);time.sleep(120)'])
Path(sys.argv[1]).write_text(str(os.getpid())+' '+str(child.pid))
while True:time.sleep(10)
''')
        failed_fixture = root / 'failed-parent.py'
        failed_fixture.write_text(fixture.read_text().replace('while True:time.sleep(10)', 'raise SystemExit(7)'))
        marker = root / 'failed-pids'
        failed_tree = subprocess.run(command(5, sys.executable, str(failed_fixture), str(marker)), capture_output=True, text=True, timeout=10)
        assert failed_tree.returncode == 7 and 'FAIL fixture exit=7' in failed_tree.stdout
        assert_clean(marker)
        marker = root / 'timeout-pids'
        timeout = subprocess.run(command(2, sys.executable, str(fixture), str(marker)), capture_output=True, text=True, timeout=10)
        assert timeout.returncode == 124 and 'TIMEOUT fixture' in timeout.stdout
        assert_clean(marker)
        marker = root / 'cancel-pids'
        process = subprocess.Popen(command(30, sys.executable, str(fixture), str(marker)), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        try:
            deadline = time.monotonic() + 5
            while not marker.exists() and time.monotonic() < deadline:
                time.sleep(.02)
            assert marker.exists(), 'fixture did not start'
            process.send_signal(signal.SIGTERM)
            output, _ = process.communicate(timeout=10)
            assert process.returncode == 143 and 'CANCELLED fixture' in output
            assert_clean(marker)
        finally:
            if process.poll() is None:
                process.kill()
                process.wait(timeout=3)
    print('PASS bounded check success/failure codes, timeout and cancellation cleanup of owned parent/child processes')


if __name__ == '__main__':
    main()

"""Run one POSIX check stage with a deadline and cleanup of its own process group."""
import argparse
import math
import os
import signal
import subprocess
import sys
import time


class Cancelled(BaseException):
    def __init__(self, number):
        self.number = number


def cleanup(process):
    # The child starts a new session. Never target an unrelated app or runner.
    previous = {number: signal.signal(number, signal.SIG_IGN) for number in (signal.SIGTERM, signal.SIGINT)}
    try:
        for number in (signal.SIGTERM, signal.SIGKILL):
            try:
                os.killpg(process.pid, number)
            except ProcessLookupError:
                pass
            if number == signal.SIGTERM:
                try:
                    process.wait(timeout=3)
                except subprocess.TimeoutExpired:
                    pass
        process.wait(timeout=3)
    finally:
        for number, handler in previous.items():
            signal.signal(number, handler)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('stage')
    parser.add_argument('seconds', type=float)
    parser.add_argument('command', nargs=argparse.REMAINDER)
    args = parser.parse_args()
    if os.name != 'posix' or not math.isfinite(args.seconds) or args.seconds <= 0 or not args.command:
        parser.error('requires POSIX, a positive deadline and a command')
    started = time.monotonic()
    print(f'START {args.stage} deadline={args.seconds:g}s', flush=True)
    try:
        process = subprocess.Popen(args.command, start_new_session=True)
    except OSError as error:
        print(f'FAIL {args.stage} launch: {error}', flush=True)
        return 127

    def cancelled(number, _frame):
        signal.signal(number, signal.SIG_IGN)
        raise Cancelled(number)

    signal.signal(signal.SIGTERM, cancelled)
    try:
        code = process.wait(timeout=args.seconds)
    except subprocess.TimeoutExpired:
        cleanup(process)
        print(f'TIMEOUT {args.stage} after {time.monotonic() - started:.1f}s; owned process group cleaned', flush=True)
        return 124
    except (Cancelled, KeyboardInterrupt) as error:
        cleanup(process)
        number = error.number if isinstance(error, Cancelled) else signal.SIGINT
        print(f'CANCELLED {args.stage}; owned process group cleaned', flush=True)
        return 128 + number
    if code != 0:
        cleanup(process)
    code = code if code >= 0 else 128 - code
    print(f'{"PASS" if code == 0 else "FAIL"} {args.stage} exit={code} elapsed={time.monotonic() - started:.1f}s', flush=True)
    return code


if __name__ == '__main__':
    sys.exit(main())

"""Isolated OS socket watchdog counterexample; no product port/files/settings.

Not a production-runner interoperability test. A fixed synthetic byte pattern
is sent over ephemeral loopback; only numeric results are exported.
"""
import hashlib
import json
import select
import socket
import threading
import time


def main():
    payload = bytes(range(256)) * 32768
    fast = threading.Event()
    stop = threading.Event()
    result = {}
    received = bytearray()
    reads = []
    failures = []
    with socket.socket() as listener:
        listener.setsockopt(socket.SOL_SOCKET, socket.SO_RCVBUF, 1024)
        listener.bind(('127.0.0.1', 0))
        listener.listen(1)
        with socket.socket() as sender:
            sender.setsockopt(socket.SOL_SOCKET, socket.SO_SNDBUF, 8192)
            sender.connect(listener.getsockname())
            receiver, _ = listener.accept()
            def consume():
                try:
                    receiver.settimeout(1)
                    while not stop.is_set():
                        try:
                            data = receiver.recv(65536 if fast.is_set() else 64)
                        except socket.timeout:
                            continue
                        if not data:
                            return
                        received.extend(data)
                        reads.append(time.monotonic())
                        if not fast.is_set():
                            fast.wait(.1)
                except BaseException as error:
                    failures.append(type(error).__name__)
            worker = threading.Thread(target=consume)
            worker.start()
            sender.setblocking(False)
            start = last_send = time.monotonic()
            offset = 0
            triggered = False
            try:
                while offset < len(payload):
                    now = time.monotonic()
                    if not triggered and now - last_send >= 10:
                        triggered = True
                        intervals = [b-a for a,b in zip(reads, reads[1:])]
                        result.update(send_idle_seconds=round(now-last_send, 6),
                                      elapsed_seconds=round(now-start, 6),
                                      bytes_enqueued_at_trigger=offset,
                                      bytes_read_at_trigger=len(received),
                                      reads_at_trigger=len(reads),
                                      max_read_gap_seconds=round(max(intervals, default=0), 6))
                        fast.set()  # Observe recovery instead of closing at the watchdog.
                    if now-start > 40:
                        raise AssertionError('isolated counterexample deadline exceeded')
                    if not select.select([], [sender], [], .005)[1]:
                        continue
                    try:
                        sent = sender.send(payload[offset:offset+32768])
                    except BlockingIOError:
                        continue
                    assert sent > 0
                    offset += sent
                    last_send = time.monotonic()
                sender.shutdown(socket.SHUT_WR)
                fast.set()
                worker.join(10)
                assert not worker.is_alive() and not failures
                assert bytes(received) == payload
                result.update(watchdog_triggered=triggered, bytes_received=len(received),
                              exact_hash=hashlib.sha256(received).hexdigest(),
                              recovered_without_close=triggered)
                print(json.dumps(result, sort_keys=True))
                assert triggered, 'platform did not reproduce ten-second send idle'
                assert result['reads_at_trigger'] > 2 and result['max_read_gap_seconds'] < 2
            finally:
                stop.set()
                fast.set()
                receiver.close()
                worker.join(2)


if __name__ == '__main__':
    main()

# Task143 R6W: Windows receive stall diagnostics

Owner request: Issue143 comment7384415275. Functional base is PR147
`2929b34160c0b8c025cc9ab81dcb6f4ad899a192`; its Windows source is inherited
unchanged from PR146. This is a diagnostic development branch, not a release or
a fix claiming to resolve the recorded Mac-to-Windows timeout. VERSION stays 0.3.4.

## Numeric contract

Native category25 is a slow/active receiver operation; category26 is a terminal
receiver summary. Both retain offer, request packet, command, suite, cumulative
received body bytes (`done`), offered recursive body total (`total`), and direction0.
All new fields are unsigned numeric metadata. Names, paths, addresses and content
are never passed to this diagnostic code.

`io_phase`: 0 idle, 1 socket readiness wait (select), 2 recv (header/body),
3 create file/directory, 4 WriteFile, 5 FlushFileBuffers, 6 CloseHandle.
`io_inflight=1` means the call has not returned at observation time;
`io_active_ms` is the elapsed duration of that call. A slow call reported after
return has `io_inflight=0` and its completed duration in `io_active_ms`.
`io_recv_idle_ms` is the monotonic interval since the last successful recv (or
tracker creation if there has not been one). It includes time spent writing or
flushing; it is not by itself a network diagnosis.

`io_max_ms/io_max_phase` describe the longest returned call. `io_wait_ms`,
`io_recv_ms`, `io_open_ms`, `io_write_ms`, `io_flush_ms`, `io_close_ms` are maxima
per phase, not sums. `io_calls/io_slow_calls` aggregate all instrumented calls
and calls taking at least 1000 ms. An active call also has its elapsed field even
before it can contribute to returned-call maxima. Terminal error0 means receive
success, error1 means receive failure; existing detailed error traces remain.

The worker updates a per-attempt tracker under a short mutex before/after each
operation, without holding the mutex during I/O. Snapshot polling can therefore
record a still-blocked call. Category25 is limited to at most once per second per
attempt; category26 is emitted once. Completed/expired trackers are removed from
the polling registry. Fast calls are counted without trace rows. Receive
BodyStarted(category10) is now emitted once per attempt, rather than once per file.
The existing bounded ring and journal loss counters remain explicit. Polling
requires the host to keep requesting snapshots; this is not an independent
process watchdog or a promise to diagnose a fully frozen host.

Protocol, encryption, timeouts, device identity, filesystem access policy,
FlushFileBuffers and completion conditions are unchanged. Timing preserves the
wrapped operation's GetLastError. Cancellation still waits for synchronous disk
calls to return; instrumentation does not forcibly interrupt or delete data.

## Local validation

Use Windows PowerShell 5.1:

```powershell
.\tests\receive-io.ps1 -Python python
.\tests\transfer-journal.ps1
.\tools\check-windows.ps1 -Python python
python tests/ipdict_file_pair.py
```

The first command builds a standalone tracker regression and a separate test DLL
with `ReceiveIoTest=true`. Only that DLL compiles the finite synthetic pause hook;
production builds have no pause environment variable and no identity override.
The unit test observes all six stages before calls return, verifies maxima and
error preservation, and aggregates 10000 fast calls. The actual receiver tests
use ephemeral loopback ports, encrypted synthetic directory streams and temporary
targets: normal; delayed WriteFile; delayed FlushFileBuffers; sender pauses before
more body data; cancellation during delayed write; truncated body. Tests assert
live diagnostics while blocked, no premature success, summary correlation/counts,
exact saved bytes on success, failed state on failure, TCP close/reset and released
file handles. Existing Windows behavior may retain partial files on failure;
the test does not falsely claim transactional deletion of that partial tree.

Managed journal tests verify native25/26 fields survive JSONL persistence and
reopen/export, while unknown fields remain excluded. Initial cancel regression
incorrectly required graceful EOF despite unread data; it was corrected to allow
TCP reset only for failure cases, then the whole suite was rerun. The original
failed run remains in local logs, not rewritten as a pass.

Local logs (not user files): `build/r6w-receive-io.log` (initial test assertion),
`build/r6w-receive-io-verified.log`, `build/r6w-journal-final.log`,
`build/r6w-windows-baseline.log`, `build/r6w-ipdict.log`.

On 2026-12-04 the tracker regression, all six real encrypted receive cases and
managed journal regression PASS on the final code. Production build PASS; binary
inspection confirms the pause variable strings exist in the isolated test DLL
and are absent from the production DLL. The first full baseline exited during
the final part of discovery; its single-test rerun PASS (including restart and
identity). No discovery fix was made or cause invented. The final receipt records
the complete `-SkipBuild` recheck result separately, retaining the initial log.
Python used locally: 3.9.9, cryptography40.0.2 (existing environment); this does
not claim execution with the newer CI requirements or execution of Mac code.

## Evidence boundary and next owner

R6 failed offer316930664/request1796321588 remains FAIL. Its old receiver recorded
986535782 of 2271714410 bytes and PeerClosed; the old sender timed out with
986533192 accounted bytes. Neither old log contained these new stage timings.
Synthetic pauses prove observability, not that the user's disk caused the failure.
No real-directory resend, replacement of the user's running package, new cloud CI,
main merge, release or removal of FlushFileBuffers is part of this task.

After the Windows code and local result receipt, Mac reviews the exact uploaded
SHA, combines its category203 sender diagnostics with this receiver branch in one
integration branch, and both platforms build/test locally before authorizing the
next real-device test. Final main CI follows the agreed consolidated workflow.

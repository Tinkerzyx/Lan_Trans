# Task143 R6J-W: successful receive gaps and metadata timing

Accepted contract: Issue143#7389071035 / PR150#7389070327.
Integration base: `2083e659e3cd3a97f478d09797d3e5806b785094`.
This branch adds diagnostics only. It does not replace the failed running client,
change timeout/protocol/identity/durability rules, merge main, or claim a root-cause fix.

## Receive interval contract (native categories25/26)

All fields are fixed-width numeric values, scoped to offer/request/command/suite.
`io_recv_count` counts successful positive header and body recv calls. The first
positive recv sets `io_first_recv_ms` (time since this attempt tracker was created),
and is excluded from the later-receive maximum. Tracker creation is before the
request is sent; first-receive duration can include local setup.

`io_gap_max_ms` is the largest interval between consecutive successful recv calls.
Its tuple is retained together and never overwritten by a later shorter interval:
`io_gap_start_tick/end_tick`, `io_gap_start_done/end_done`, `io_gap_phase`,
`io_gap_phase_ms`, `io_gap_mask`, `io_gap_uncovered_ms`. Ticks are Windows local
GetTickCount64 milliseconds, not cross-machine timestamps. Header reads update the
successful-recv timestamp/count but do not add header bytes to cumulative body done.
Body reads pass the existing `totalTrans + offset + newly received bytes` value.
EOF/failed recv are not successful reads. Time from the final successful recv to
failure remains `io_recv_idle_ms`, separate from completed receive-to-receive gaps.

`io_gap_phase` names the longest completed instrumented call within that interval;
`io_gap_phase_ms` is that call's duration; `io_gap_mask` includes all instrumented
phases encountered (bit number = phase). These are observations, not network blame.
`io_gap_uncovered_ms` is interval duration less the sum of measured call durations,
clamped at zero for timer granularity. It includes scheduling, bookkeeping, parsing
and uninstrumented work. It is a residual total, not an identified single call.
All-zero-duration calls can leave dominant phase0 even with nonzero phase mask.

Phases1..6 are retained: readiness wait, recv, create file/directory, write, flush,
close. New phases7/8/9 cover GetFileSizeEx, SetFileTime and directory metadata open.
The old time-setting return values remain ignored where they were ignored before;
diagnostics do not change the transfer's success rules. `io_metadata_ms` is the
largest returned phase7/8/9 duration. `io_process_ms` is the largest observed gap
from a completed operation to the next operation/terminal summary; it is also an
unattributed processing/scheduling observation, not a promise to cover every API.
SetFileAttributes, safety/path parsing and other unwrapped code still contribute
to uncovered time, without being assigned a false phase.

`io_result` is the most recently returned wrapped call's normalized result:
1 positive/valid handle, 0 zero/invalid handle, 2 negative, 3 direct scope with no
reported call result. No handle/address is logged. `io_os_error` is the captured
failure code, zero for successful calls and select timeout/recv EOF. Fast failures
are also retained in `io_error_count/io_last_error_phase/io_last_os_error` so later
successful operations cannot erase all evidence of a metadata failure. The wrapper
restores the original GetLastError and leaves all operation return values unchanged.

No per-packet event is added. Existing >=1000ms slow-call/poll records, one-second
rate limit and once-only terminal summary carry the aggregates. An uncovered gap
is guaranteed only in the retained completed-gap/terminal aggregate, not by an
independent watchdog while an unwrapped operation is still blocked. Diagnostic
allocation failure remains isolated from transfer behavior.

## Local validation

Run from Windows PowerShell5.1:

```powershell
.\tests\receive-io.ps1 -Python python
.\tests\transfer-journal.ps1
.\build.ps1
.\tests\branding.ps1
.\build\bump-version.ps1 -Check
python tests/ipdict_file_pair.py
```

Tracker tests observe all nine instrumented stages before return, preserve a
metadata-delayed maximum after later fast reads, verify exact body boundaries,
retain uninstrumented delay as uncovered, preserve error codes and aggregate
10000 fast calls. Actual encrypted receiver tests cover normal, write pause,
flush pause, network pause, SetFileTime pause, 257 dense small files, cancellation
and truncation. They verify gap tuple/time consistency, body bounds, metadata
attribution, live phase, exact bytes or failed state and transport/handle cleanup.
The finite pause is compiled only into the isolated test DLL; production contains
no runtime pause override. Journal tests persist/reopen gap tuples and error fields.

Logs: `build/r6j-receive-io-initial.log`, `build/r6j-receive-io-final.log`,
`build/r6j-journal.log`, `build/r6j-build.log`, `build/r6j-branding.log`,
`build/r6j-ipdict.log`. Existing local Python3.9.9/cryptography40.0.2 are used;
these local checks are not cloud CI or Mac execution. The final handoff gives
actual exit codes/results and the exact uploaded source SHA.

2026-12-04 final local result: all commands above exit0. Tracker all9 phases and
eight encrypted receiver scenarios PASS; native-to-journal persistence/reopen PASS;
production build/branding/version PASS; independent IPDict compatibility and
failure-progress/retry oracle PASS. Binary inspection confirms pause-hook strings
are absent from the production DLL and present only in the isolated test DLL.
No user runtime was replaced, no real directory resent, and no cloud CI was run.

## Integration boundary

Old failed offer600562522/request1796323348 did not contain these fields. Its data
cannot be reconstructed as if the new tracker had been running. Mac's actual203
snapshot proves a pending partial block and a timeout trigger, not why writes
stopped. Mac owns R6J-M sender select/send/tick/queue observations. Both exact
commits must be reviewed and combined into one local integration branch before
authorizing another real-device transfer. No real-directory resend or new CI is
part of R6J-W development.

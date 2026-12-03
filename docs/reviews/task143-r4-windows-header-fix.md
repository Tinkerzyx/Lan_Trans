# Task143 R4 Windows directory header repair

Base: `f4ec0fcb1367fdba0bbae87e6efa5de9c02b4622` (merged PR145).
Owner request: Issue143 comment7374000741. Candidate version remains 0.3.4.

## Production changes

Directory entry headers always encode zero body size, even if a resolved junction
target exposes nonzero physical directory metadata. `Resolve` normalizes directory
sizes and `MakeDirHeader` independently enforces the on-wire invariant. Regular file
sizes and the separately measured recursive FILE/FS offer total are unchanged.

`SendFileObj::headerIsEntry` persists whether the pending header enters an entry or
returns to its parent. `SendDirFile` uses it after the last fragment is sent, instead
of the per-call local `find`, so a positive short send cannot skip a directory's
children or a file's body. Zero-byte sends fail instead of making no progress.

The short-write control is compiled only into the directory reference test binary;
production builds have no control variable, environment override or new identity.

## Regression and review contract

Run with Windows PowerShell 5.1:

```powershell
.\tests\export-directory-stream.ps1 -Python python
.\tools\check-windows.ps1 -Python python
python tests/ipdict_file_pair.py
```

Windows local result (2026-12-03): all three commands PASS. Full baseline also
passes build/version/branding, lifecycle/discovery/visibility, encrypted message,
file and image pairs, >4096 entries, three sibling junctions, cycle/target-loss
errors and recovery. The independent IPDict oracle verifies fixed offer totals,
partial failure progress and retries. Local logs: `build/r4-header-regression.log`,
`build/r4-fix-baseline.log`, `build/r4-fix-oracle.log` (not uploaded).

The real Windows producer sends a complete temporary tree over loopback. Root
directory metadata deliberately has nonzero high/low size words (7/81920).
Headers are sent in 1, 3 and 7 byte slices across repeated producer calls, in
plaintext and continuous AES-CTR modes. All six streams must exactly match the
unfragmented plaintext tree after decryption; the real Windows decoder and an
independent Python verifier check all bodies, nested/empty directories, zero-byte
files, UTF-8 names and parent/root termination. Total body bytes: 65575.
This regression is now part of the Windows baseline.

Mac's anonymous actual-parser test is reused unchanged from
`c916e9c50e5ee71a237d858c63a0b139f30cbbb0`, and wired into
`tools/check-ipmsg-core.sh`. It requires zero-size directory headers and a legal
1208-byte file to complete, while a directory size of 81920 must still be rejected
by both the actual adapter and Stream (error13). Mac must review the final repair
SHA and rerun this actual-parser check. Then run one consolidated dual-platform CI.

## Evidence boundary and next step

These are two confirmed Windows producer defects. The failed real transfer's
first junction was 2367 body bytes beyond Mac's stopping point in a later read-only
enumeration. There is no captured TCP header or short-send count proving which
defect triggered that particular failure. R4.1 remains FAIL until a new real-device
test completes; R4.2/3 remain paused. Synthetic success is not device acceptance.

No user source files, paths or names are included. The failed runtime is preserved;
no restart, resend, filtering, cache clearing or release is part of this repair.

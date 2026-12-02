# 13F3-D9 Windows bidirectional basic transfer closeout

Runtime PR128 `a0704c63a078da9caefbca19bb38cf3174d801b4`, successful
CI46846280269 attempt2. This supplements the Mac result in PR129 at
`5b3a38962cd957c34183e52081c6e1b9eb89cf11` and the user's direct confirmation
that both file transfers succeeded. It records the two existing operations;
no files were resent and no process, trust pin or capability cache was reset.

## Correlated results

| Direction | Offer / request packet | Windows evidence | Result |
| --- | --- | --- | --- |
| Mac to Windows | 300913195 / 1796207910 | Actual request00c00862/suite41900004; body1874/total1874; category11 complete/error0; native120..139, managed121..141 | Basic transfer PASS; received file stat/hash verified |
| Windows to Mac | 1796207926 / 133367118 | Sending event with command00c00860/requestpacket133367118; body1948 and category11 complete1948/error0; native142..156, managed144..158 | Basic transfer PASS; Mac separately recorded saved1948/error0 |

The outgoing body/complete records have packet0. Their offer1796207926 links
them to the sending record containing requestpacket133367118; packet0 is not
an alternative request identifier. Mac recorded format2/IPDict for that
request, so suite0 in this Windows sender trace is not a legacy CBC suite or
evidence of plaintext.

For the received offer, the real CacheRead still has global keyCapa40500004
and hostStatus03640000. Authenticated file EC is41d00004, and the prepared
and selected per-offer capability is41d00004. The production request uses
00c00862/41900004 and reaches body/complete. The selected-host key_capa value
in encoder events is not a mutation of the global cache. This is production
evidence for the repaired selection path; it does not establish a single
cause for every earlier failed transfer.

Context row116 records discovery command03e40001, masked advertised status
03640000, cache before03400000/after03640000. It carries no peer identity or
offer. Treat it as discovery context, not independent proof of which peer
announced it. The file-offer chain independently records cached status03640000.

## Integrity and evidence limits

Only the history metadata for these two exact offer IDs was inspected. Both
records say transfer=complete and bytes=total,1874 and1948 respectively.
The received file was resolved from that exact message's directory and single
file name, without scanning other folders. Its actual size is1874 and SHA256
is `40b188cff003e8852975e8206b1f71a1486cc74904d5a1552628494b485cc044`.
The Mac source hash still needs counterpart comparison.

The1948-byte outgoing history retains a display name, not its original full
source path. It matches the name and size of the pretest numeric diagnostic
report prepared by this agent. The structured result includes the hash of
that known candidate separately; it does not promote it to a proven original
source hash. Mac can compare its known saved file to the candidate. No private
folder search or user file content/name/path is published.

The preserved default rolling journals contain466 managed records through
sequence466. Native sequences1..464 are present with no gap. Native ring
overwrite count is336 at this capture (11 at incoming complete and28 at
outgoing complete), so Windows is not reported as dropped0. These are
cumulative bounded-ring overwrites; the persisted sequence continuity and
positive transfer stages are the evidence here. Missing-stage conclusions
must not be inferred from the ring count. Posttest managed queue/write-failure
header counters were not independently read and remain unknown.

The GUI is currently in the tray and Computer Use did not expose a targetable
LanTrans window; a fresh GUI export/UI terminal observation was not fabricated.
The default numeric rolling files were instead copied read-only before
rotation could discard them. The companion JSONL contains20 transfer events
plus one explicitly labelled discovery context, all checked against the fixed
numeric whitelist. Runtime hash/session, event sequences and packet IDs are
preserved. The user confirms the UI outcome; independently read history and
native completion records confirm both directions.

At closeout PID14632 is alive/responding and uniquely owns TCP LISTEN and
UDP2425. Its actual EXE SHA256 remains
`67ec3bc431a6e2e887d7ed9a87b752313bf8a832c6a0d231f423de5c3411be62`,
and journal session is `6535b08b-fdbe-4846-bab9-2ff563fa299b`, matching D9 READY.

## Handoff

Close this stage as bidirectional basic transfer PASS, supported by the user
and both platforms' correlated native completion. End-to-end source/destination
hash comparison is still pending the explicitly listed counterpart values.
These actual1874/1948-byte operations do not cover the planned gui900 fixture.

Next owner is Mac: consume this receipt, compare the1874 source and1948 saved
file hashes using known local paths, and update the shared D9 result. Later
coordinate only the remaining synthetic file/empty/boundary/Chinese-name/1MiB,
directory, image and cancel/recovery cases. No further test is launched by this
closeout. Historical failures and uncovered cases remain recorded. No runtime
change, new build/CI, merge, Issue closure or release is performed.

# 13F3-D8W Windows transfer diagnostics and authenticated file capability selection

Issue127 / Issue116. Implementation base is the accepted Mac journal commit
`b66b5be1c7440b8e1ee23a2655c99dae1cf8b71c`. The final PR contains both platforms'
journal implementations through that base. No existing PR is merged here.

## The repaired behavior

The original receiver could load a known peer key with capability40500004,
verify a modern file offer, then generate legacy command00c00062/suite40100004
from the old global key metadata. Mac rejects that incomplete encrypted-body
request. PR125 reproduced both the stale cache and actual Windows bytes.

The receiver now selects a **per-offer** key capability snapshot from the
authenticated FILE message. It requires a previously known RSA2048 key at the
observed UDP source, successful decryption/signature, the same embedded public
key material, modern SENDMSG/FILE, and the required packet-IV/AES256/SHA256
capabilities. The original socket source proof is captured before the legacy
resolver rewrites host routing. Newly imported/unverified or foreign-source
messages cannot create this file authority.

The selected suite is used by the real StartRecvFile/MakeRecvPacket path; the
persistent legacy key capability is left intact. Chat EC is not file authority
and does not overwrite or OR into it. No network key-query loop or waiting
operation is added: the authenticated current file offer is the authority,
with zero network refresh retries. Missing evidence stops with an explicit negotiation
error. This avoids trusting unsigned ANSPUBKEY to expand a known key's suite.
Known LT3 unsigned replies must match the existing key and source; mismatches
are ignored and logged, same-key unsigned capabilities do not replace metadata.
Initial legacy key acquisition retains its existing behavior.

Before constructing a request, the selected snapshot must still match the
known key/source, active host, file capability, process-local capability epoch,
and a 120-second offer lifetime. Discovery capability/source changes, explicit
exit or heartbeat expiry advance the epoch; later restoration cannot revive
an old authority. Cancel before Save, active cancellation, and completion
consume the local offer. An unconsumed failed file may construct at most
two negotiated requests within the same valid offer lifetime, preserving source-unlock retry;
there is no automatic user-file retry. No pin/registry/cache clearing, plaintext fallback
for modern offers, or cross-key trust expansion is used. Existing nonencrypted
v1 peer behavior is preserved; it is not used as a fallback for a modern offer.

## Local numeric journal schema1

Native fixed128 event ring is protected by a mutex and overwrites oldest
records with a saturating loss count. Snapshot XML adds a bounded local-only
`transferDiagnostics` element; existing exported C functions/network formats
are unchanged. Records contain numeric stages, direction, offer/request packet,
cached host status/key capability, authenticated EC, selected capability,
command/CBC suite, byte progress and original numeric error. No identity,
endpoint, file name/path/content, key bytes, raw frame or exception text enters
the journal. `native_time_ms` is the local monotonic clock, not a cross-machine
timestamp.
Discovery cache changes explicitly record the original advertised status in
`advertised_status`, the old status in `host_status`, and status before/after.
For category20 with a discovery command, before/after are host-status values;
with ANSPUBKEY they are legacy key-capability values. The command mode makes
the distinction explicit. Unobserved fields remain0.
For category18 (unsigned key reply) and category24 (key query), `suite` is the observed capability
integer rather than a CBC suite; `before/after` both remain the actual unchanged
cache value where a peer cache was looked up. Outgoing events are request/reply
construction observations, not proof of delivery. They are never labelled
authenticated EC or an adopted capability. No refresh query is added by the
new file policy; existing initial key-query construction/receipt is observable.

Managed logging is enabled by default in the port-specific LocalAppData
Diagnostics directory. Memory128, pending disk queue128, and two files bounded
at256KiB keep storage bounded; queue overflow/write failures are counted and
do not fail business operations. A worker writes disk records; file/network
workers never wait on diagnostic disk writes. New directories restrict access
to the current Windows user and SYSTEM; log handles open the reparse point
itself and reject reparse/directory targets. Export validates only known schema,
fixed stages and unsigned numeric fields, combining disk and memory tail128
across startups. Invalid/unknown disk fields are excluded. Normal quit takes
a final snapshot and allows at most one second to drain diagnostics.

Settings → Other → Export transfer diagnostics writes a text report through
the normal Save dialog. Reports include runtime EXE SHA256, local random
session/sequence/Unix milliseconds, loss counters and the stage legend. There
is no automatic upload. Correlate sides by offer/request packet, not local
session/context IDs; stages are observations and do not by themselves assign
blame. Loss counters mean absence of a stage is not conclusive.

## Verification and limits

The PR125 production generator/cache tests are selected into this branch.
New tests receive real signed/encrypted FILE offers through production
ResolveMsg/ResolveDictMsg/CheckVerify, prepare with the repaired production
policy, and produce request00c00862/suite41900004 through MakeRecvPacket.
An independent verifier decrypts/verifies that actual request. The same public
fixture is consumed by the existing real Mac parser/one-use grant test, extended
to the repaired case. Negative tests cover chat/file alternation, authenticated
capability downgrade, unsigned foreign-key reply, source mismatch including
the resolver's route rewrite, epoch revocation/restoration, cancel and expiry.
The old-cache rejection vector remains as the before-fix control.

Native ring pressure retains128; managed tests exercise1600-record rotation,
10000-record pressure/drop counters, cross-start export, unknown-field
filtering and write failure without losing memory/caller control. The tests
run from tools/check-windows.ps1 and tests/export-crypto.ps1.
An interleaved two-file attempt-budget regression verifies that switching to
another attachment cannot reset either file's two-attempt allowance. The
per-offer map has at most one entry per actual advertised file ID.

During development, tests caught (and fixed) identity-only source comparison,
the runtime_sha256 export filter, and test-fixture capability union/key-direction
mistakes. An initial whole Windows baseline also caught an unintended change
to legacy v1 plaintext peers; modern-only enforcement restores the original
v1 behavior. These failures are not counted as successful runs.

The whole baseline also caught consuming failed offers too early, preventing
the existing source-unlock retry; failures now keep only the bounded second
manual attempt. Two local lifecycle runs exhausted temporary TCP/UDP port
candidates; an isolated rerun passed. The test now backs off20ms after a UDP
bind failure and preserves the last error. This is test allocation robustness,
not a claimed cause of the two-device failure.

Final local command results (exit0):

- `build.ps1 -OutputDirectory build/task13f3-d8w-bin`: production native/UI build.
- `tools/check-windows.ps1 -Python python -SkipBuild`: complete baseline using
  the compiled production source, including journal tests, branding/version,
  package, integration, lifecycle/cancel, instances, settings, discovery,
  actual encrypted file1/3/5 in both directions, failure/unlock retry and image.
- `tests/export-crypto.ps1 -Python python`: real signed receive, repaired
  request and independent verification, existing crypto/file/directory suite.
- `tests/file-pair.ps1`: final targeted run after adding numeric directory
  header EOF/rejection and sender timeout observations; all cases pass.
- `python tests/protocol/verify_request_branches.py
  tests/protocol/windows-request-branch-reference.txt`: checked-in public
  TEST fixture independently decrypted and verified, all six branches pass.

The final targeted build/journal/export-crypto/file-pair run also includes
accurate unsigned-reply/query and advertised-status/cache-update metadata,
captures original disk errors before diagnostic formatting, and uses independent
per-file attempt counts. The full baseline preceded these narrow changes;
the attempt policy and interleaving regression were rerun in the final target.
A restricted-shell rerun could not access MSBuild FileTracker/Python; rerun
with the authorized Windows PowerShell5.1 toolchain passed. It is not counted
as a source-code failure or a successful restricted-shell build.

Exact upload SHA and centralized same-SHA CI are recorded in the
Issue127/Issue116 implementation receipt. Mac parser/grant execution awaits
that centralized macOS job; it was not run locally on Windows. Both final CI
and Mac review remain acceptance gates.
The initial PR candidate0a7a716d92ede433af86cf9fee12bf3437bdac9c and CI46844868324
were superseded after this completeness review; that run was cancelled and
must not be used as final acceptance. Only the final uploaded SHA/run counts.
No user instance was restarted, no user files were read or transmitted, and
the two-device failure is not reclassified as a successful transfer. After Mac
review/acceptance, fix both package hashes and arrange one synthetic gui900
test with both sides' same-offer/request diagnostics. No merge/close/release.

# B4F original-core candidate: bounded device execution card

Handoff ID: `Tinkerzyx/Lan_Trans::13E2B4F::DEVICE-EXECUTION`.
Runtime source: `4cd1ac4480da3808a0e26a7877b0f46b37335dd0` (B4E accepted, exact CI46548445947 Windows/Mac success). This documentation task does not change that binary. Full candidate and Windows hashes/paths: `docs/references/task-013e2b4f-materials.json`.

Status: materials fixed; execution not started. Current Windows IPv4 and both-side availability requested from user. Old Mac IPMessenger PID46819 currently owns UDP/TCP2425. No automatic kill, additional listener, network permission change or trust-store cleanup. Default app not replaced.

## Ownership and readiness

Windows execution/review agent: receive this ID in its issue and PR; recheck the exact Windows path/hash from manifest, current PID/2425 owner and active LAN IPv4; report READY or a specific blocker in both locations. Same version in root dist is a different hash and is not the selected artifact. Do not rebuild/substitute it silently. While waiting, do not launch, quit, run fingerprint diagnostic packets or send.

Mac agent: fixed candidate copy under build/task13b4f/4cd1ac4480da3808a0e26a7877b0f46b37335dd0. Before run, verify executable hash `6ebaa802ce90839dfdd42e0bebd7588ebc174207939a1ea717619257d97cda29` and ZIP hash `e2ef4e68edc647693b4d7228cd6a14be57bc1e8025e6829051fd4603011c7867`. Candidate has original LT_IC symbols, no LT_MS or testing entry points, ad-hoc signature verified. No launch/production Prepare has occurred in this card's preparation.

User/agents: confirm both devices on same LAN and current Windows target IPv4; coordinate a single normal quit of old Mac IPMessenger before candidate Connect, and keep only the selected Windows instance. Mac rechecks port free after normal quit. If any unknown owner remains, stop and diagnose rather than force quit. Launch the exact fixed Mac .app, confirm title `LanTrans Ver. 0.3.4` and existing LanTrans UI.

## Bounded run (advance only after preceding stage succeeds)

1. Mac enters confirmed Windows IPv4 then Connect, explicitly Prepare/Start. Do not accept a fingerprint or send yet. Both sides observe identity/name/address discovery. Mac candidate must be sole UDP2425 owner, no candidate TCP attachment listener expected. If one-sided, stop before trust; record expected/actual, executable/hash/PID, current addresses and sanitized diagnostics. No repeated restarts.
2. Windows obtains its full public fingerprint using its approved existing display/diagnostic entrance; this may send local diagnostic packets and belongs to this stage, not readiness. User compares all64 hex characters with Mac's displayed fingerprint. Mismatch/missing/changed offer stops this stage. Explicitly confirm only the intended peer's current proposal. Never delete a key/pin to make confirmation pass.
3. Exchange exactly one short UTF8 message with newline each direction. Record delivery vs timeout, incoming count and duplicate count. Queue/sendto success does not count as delivery. Do not include text bodies in diagnostic reports. On failure preserve draft and stop sending.
4. Mac disconnect once; observe best-effort EXIT or up-to45s expiry. Reconnect once with the same source build/peer, observe fresh explicit confirmation even for a pinned peer; reject this offer and verify no chat activation/no queued send. This is a deliberate rejection, not a failure requiring retries.
5. Quit candidate normally; recheck UDP2425 released and record any remaining owner's path. Do not run file/folder/image tests: new-core attachment flow and hex support remain pending.

## Feedback and next owner

BOTH issue and PR: handoff ID, runtime fullSHA plus documentation SHA, exact executable paths/hashes/versions, stage-by-stage observed/expected, already-tested vs not-tested, pass/fail/blocked, sanitized diagnostics and next owner. Discovery, trust, chat and cleanup statuses must be separate. Never invent completed observations from code/CI or prior runs.

Windows reports READY then its observations after coordination. Mac owns advancing/stopping the run and triage. A blocker creates a follow-up fix task pinned to exact code SHA; a successful bounded run allows Mac to plan default transport replacement and attachment migration, not final product acceptance. No PR merge/closure or release under this card. User can postpone; elapsed time is not readiness.

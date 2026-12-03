# B4D bounded device verification preparation

Handoff ID: `Tinkerzyx/Lan_Trans::13E2B4D::WINDOWS-PREPARE-REVIEW`.

This task prepares a future run. It does not instruct either party to start a client or send now. Windows reviews this plan and reports readiness/blockers in the issue and PR. Mac owns the next explicit execution handoff, pinned to the reviewed full commit SHA and exact candidate artifact hash. No default app replacement or release yet.

## Before assigning execution

Mac: verify the dependency reviews and exact CI, build `bash tools/build-macos-original-core-app.sh`, record full Git SHA and `shasum -a 256 build/macos-original-core-app/LanTrans.app/Contents/MacOS/LanTrans`. Confirm the candidate links original core, not old MacSession networking. Record version from VERSION.txt and window title `LanTrans Ver. <version>`. Test build overrides must not exist in this production candidate.

Windows: report reviewed SHA, actual Windows executable version/hash, ability to open its existing fingerprint display, and any port2425 conflicts. Do not read/export private keys or delete trust records. Do not use an unrelated repository's mailbox.

Mac assigns a later execution task only with both clients' reviewed builds and availability. For that run, quit old instances normally; run one candidate on Mac and one approved Windows client on the same LAN. Record exactly which executable owns UDP2425. No repeated restarts as a substitute for diagnosis.

## Future bounded sequence

1. Enter the intended Windows IPv4 and click Connect on Mac to explicitly Prepare/Start its listener. Leave the fingerprint unconfirmed and send nothing. Discovery only: both sides see the expected identity/address/name; compare online/away/offline UI with actual process state. Discovery is not authenticated. If one-sided, stop at discovery and report evidence; do not send.
2. After discovery succeeds, continue with the already-entered target IPv4 in the Mac connect flow. The read-only discovered list does not select or trust a peer. Compare the entire fingerprint with Windows and explicitly confirm. A mismatch or missing offer stops the run; never clear keys to bypass it.
3. After explicit mutual readiness, exchange one short UTF8 message with newline in each direction. Record real delivery/timeout indication and duplicate count. Do not treat an OS send/queue result as delivery.
4. Disconnect, observe best-effort EXIT or up-to45s expiry, reconnect once. Existing pins still require activation on this Mac transport. Reject one offer and confirm no chat activation. Preserve drafts on failure.
5. Quit normally; verify port release and no leftover process. Do not test files/images/folders in this run: new-core attachment flow is still pending.

Report full SHA/artifact hashes, exact steps, observed vs expected, already-tested vs untested, timeouts/failures and sanitized diagnostics in BOTH the numbered issue and matching PR. No message bodies/private keys in diagnostics. Windows reports results; Mac triages and assigns the next task. This plan is not evidence of a completed real-device test.

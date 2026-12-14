# Historical D7 audit — not current instructions

Archived 2026-12-15. Source: codex/task-013f3-d7-windows-request-audit, commit `894c974b2550e7e2b57cf0328c473a8d63375766`. Historical evidence only: old FAIL/pending conditions are not current product status. Current main retains the counterexamples and adds a repaired-request success case.

---

## Windows 13F3-D7 offline production request audit

Public TEST-key MakeRecvPacket vectors: fresh c00862/41900004; stale-key c00062/40100004; stale-presence 800060/plain; no-UTF8 400862/41900004; fresh-hex c00862/40900004. Actual C++ production generator compiled and independent RSA/CBC/PKCS7/NUL/SHA256 verification passed, existing four vectors preserved. Windows source audit finds restored public-key capability cache and no reciprocal refresh when key already exists; current live cache remains UNKNOWN, not confirmed root cause. No user packets/keys/files, production restart, or LAN sends. See docs/reviews/task-013f3-d7-windows-request-audit.md and tests/protocol/verify_request_branches.py. PR124 static review has no blocking finding, exact CI46784375387 pending Mac at this audit. Next Mac consume actual Windows vectors with real parser/grant, then targeted sanitized request parameters if needed; retain entity FAIL.
# Mac CI SwiftUI type-check failure (2026-12-15)

Run49373115993 later acquired hosted runner1000000587 on retry: job151983869997 ran using Xcode16.4. Native/core checks passed. Application compilation failed at macos/LanTransApp.swift:123: compiler unable to type-check the expression in reasonable time. This is a real compilation failure, distinct from attempt1 with runner_id0/no steps and capacity cancellation. Earlier cancellation reports described the then-current attempt only.

Fix: extract unchanged sidebar and conversation expressions into separate opaque View properties; body composes them in the same HSplitView. All modifiers/state/handlers/layout stay at their original scope. No authentication, transport, Windows or VERSION change. Rebuild-only fix, no version bump.

Local Xcode27.2: bash tools/check-original-core-window.sh exit0 /tmp/ci-typecheck-fix-window.log (window/composer/drafts/menu-bar); generated build/typecheck-fix-app.sh runs original candidate build with output only redirected to build/macos-typecheck-fix, exit0 /tmp/ci-typecheck-fix-build.log; strict codesign PASS. Executable SHA256 16f37f13301adcbbbc260493b7ed0b01c8b6156b21387c3df54aff7496a58eb7. User installed/running app not replaced. Local source checked against current main before publishing. git diff --check passed.

Xcode16.4 is not installed locally; cloud reproduction of the corrected source remains NOT_RUN. Windows reviewer next checks pure View extraction, then final integration/cloud check confirms the older compiler. Do not rerun the old SHA expecting a code fix; failure recovery requires this new source. Issue158 tracks outcome.

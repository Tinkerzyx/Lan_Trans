#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/ipmsg-core
python="${LANTRANS_CRYPTO_PYTHON:-python3}"
"$python" tests/session/CheckStageTests.py
rm -f build/ipmsg-core/window.png
# Fixture owns all events; linked production transport is never instantiated.
"$python" tools/run-check-stage.py window-compile 180 xcrun swiftc -swift-version 5 -target arm64-apple-macosx12.0 -parse-as-library -D LANTRANS_WINDOW_RENDER -D LANTRANS_ORIGINAL_CORE -import-objc-header platform/macos/ipmsg-core/LanTransIPCore.h macos/SessionTransport.swift macos/OriginalCoreTransport.swift macos/ImagePreview.swift macos/ChatModel.swift macos/LanTransApp.swift tests/session/WindowRender.swift build/ipmsg-core/libLanTransIPCore.a -Xlinker -ObjC -lc++ -framework Cocoa -framework Security -framework SystemConfiguration -framework IOKit -framework ImageIO -framework CoreGraphics -framework SwiftUI -o build/ipmsg-core/window-render
"$python" tools/run-check-stage.py window-render 60 build/ipmsg-core/window-render "$PWD/build/ipmsg-core/window.png"

"$python" tools/run-check-stage.py attachment-drafts-compile 180 xcrun swiftc -swift-version 5 -target arm64-apple-macosx12.0 -parse-as-library -D LANTRANS_ORIGINAL_CORE -import-objc-header platform/macos/ipmsg-core/LanTransIPCore.h macos/SessionTransport.swift macos/OriginalCoreTransport.swift macos/ImagePreview.swift macos/ChatModel.swift tests/session/AttachmentDraftTests.swift build/ipmsg-core/libLanTransIPCore.a -Xlinker -ObjC -lc++ -framework Cocoa -framework Security -framework SystemConfiguration -framework IOKit -framework ImageIO -framework CoreGraphics -o build/ipmsg-core/attachment-draft-tests
"$python" tools/run-check-stage.py attachment-drafts 60 build/ipmsg-core/attachment-draft-tests

"$python" tools/run-check-stage.py menu-bar-lifecycle-compile 180 xcrun swiftc -swift-version 5 -target arm64-apple-macosx12.0 -parse-as-library -D LANTRANS_LIFECYCLE_TEST -D LANTRANS_ORIGINAL_CORE -import-objc-header platform/macos/ipmsg-core/LanTransIPCore.h macos/SessionTransport.swift macos/OriginalCoreTransport.swift macos/ImagePreview.swift macos/ChatModel.swift macos/LanTransApp.swift tests/session/MenuBarLifecycleTests.swift build/ipmsg-core/libLanTransIPCore.a -Xlinker -ObjC -lc++ -framework Cocoa -framework Security -framework SystemConfiguration -framework IOKit -framework ImageIO -framework CoreGraphics -framework SwiftUI -o build/ipmsg-core/menu-bar-lifecycle-tests
"$python" tools/run-check-stage.py menu-bar-lifecycle 30 build/ipmsg-core/menu-bar-lifecycle-tests

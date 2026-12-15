#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
# Use an already-built original core. No product Store, sockets, or app startup.
xcrun swiftc -swift-version 5 -target arm64-apple-macosx12.0 -parse-as-library -D LANTRANS_ORIGINAL_CORE -import-objc-header platform/macos/ipmsg-core/LanTransIPCore.h macos/SessionTransport.swift macos/OriginalCoreTransport.swift macos/ImagePreview.swift macos/ChatModel.swift tests/session/HistoryProcessTests.swift build/ipmsg-core/libLanTransIPCore.a -Xlinker -ObjC -lc++ -framework Cocoa -framework Security -framework SystemConfiguration -framework IOKit -framework ImageIO -framework CoreGraphics -framework Combine -o build/ipmsg-core/history-process-tests
history_root="$(mktemp -d /tmp/lantrans-history-process.XXXXXX)"
trap 'rm -rf "$history_root"' EXIT
build/ipmsg-core/history-process-tests write "$history_root/history.json"
build/ipmsg-core/history-process-tests read "$history_root/history.json"
build/ipmsg-core/history-process-tests read "$history_root/history.json"

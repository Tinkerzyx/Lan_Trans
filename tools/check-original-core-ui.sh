#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash tools/build-macos-original-core-app.sh
xcrun swiftc -swift-version 5 -target arm64-apple-macosx12.0 -parse-as-library -D LANTRANS_ORIGINAL_CORE -import-objc-header platform/macos/ipmsg-core/LanTransIPCore.h macos/SessionTransport.swift macos/OriginalCoreTransport.swift tests/ipmsg-core/UIAdapterSmoke.swift build/ipmsg-core/libLanTransIPCore.a -Xlinker -ObjC -lc++ -framework Cocoa -framework Security -framework SystemConfiguration -framework IOKit -o build/ipmsg-core/ui-smoke
build/ipmsg-core/ui-smoke

#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ "${LANTRANS_SKIP_NATIVE_BUILD:-0}" != 1 ]]; then bash tools/build-ipmsg-core.sh; fi
xcrun swiftc -swift-version 5 -target arm64-apple-macosx12.0 -parse-as-library -D LANTRANS_ORIGINAL_CORE -D LANTRANS_ORIGINAL_CORE_TEST -Xcc -DLANTRANS_IPCORE_TESTING -import-objc-header platform/macos/ipmsg-core/CoreTesting.h macos/SessionTransport.swift macos/OriginalCoreTransport.swift macos/ImagePreview.swift macos/ChatModel.swift tests/session/BackgroundReceive.swift build/ipmsg-core/libLanTransIPCore-test.a -Xlinker -ObjC -lc++ -framework Cocoa -framework Security -framework SystemConfiguration -framework IOKit -framework ImageIO -framework CoreGraphics -framework Combine -o build/ipmsg-core/background-receive-tests
xcrun swiftc -O -swift-version 5 -target arm64-apple-macosx12.0 tests/files/MakeImageFixtures.swift -framework ImageIO -framework CoreGraphics -o build/ipmsg-core/make-images
"${LANTRANS_CRYPTO_PYTHON:-python3}" tests/session/BackgroundReceivePeer.py build/ipmsg-core/background-receive-tests

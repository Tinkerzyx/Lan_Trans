#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
# Generate fresh real Facade/CoreFileLane metadata in the existing loopback suite.
mkdir -p build/ipmsg-core
metadata="$PWD/build/ipmsg-core/ui-file-metadata.jsonl"
: > "$metadata"
LANTRANS_TEST_FILE_METADATA="$metadata" bash tools/check-ipmsg-core.sh
xcrun swiftc -swift-version 5 -target arm64-apple-macosx12.0 -parse-as-library -D LANTRANS_ORIGINAL_CORE -import-objc-header platform/macos/ipmsg-core/LanTransIPCore.h macos/SessionTransport.swift macos/OriginalCoreTransport.swift macos/ImagePreview.swift macos/ChatModel.swift tests/session/ModelTests.swift build/ipmsg-core/libLanTransIPCore.a -Xlinker -ObjC -lc++ -framework Cocoa -framework Security -framework SystemConfiguration -framework IOKit -framework ImageIO -framework CoreGraphics -framework Combine -o build/ipmsg-core/model-contact-tests
build/ipmsg-core/model-contact-tests
xcrun swiftc -swift-version 5 -target arm64-apple-macosx12.0 -parse-as-library -D LANTRANS_ORIGINAL_CORE -D LANTRANS_ORIGINAL_CORE_TEST -Xcc -DLANTRANS_IPCORE_TESTING -import-objc-header platform/macos/ipmsg-core/CoreTesting.h macos/SessionTransport.swift macos/OriginalCoreTransport.swift macos/ImagePreview.swift macos/ChatModel.swift tests/session/OriginalCoreIntegration.swift build/ipmsg-core/libLanTransIPCore-test.a -Xlinker -ObjC -lc++ -framework Cocoa -framework Security -framework SystemConfiguration -framework IOKit -framework ImageIO -framework CoreGraphics -framework Combine -o build/ipmsg-core/ui-integration
xcrun swiftc -O -swift-version 5 -target arm64-apple-macosx12.0 tests/files/MakeImageFixtures.swift -framework ImageIO -framework CoreGraphics -o build/ipmsg-core/make-images
LANTRANS_TEST_FILE_METADATA="$metadata" "${LANTRANS_CRYPTO_PYTHON:-python3}" tests/session/OriginalCorePeerTests.py build/ipmsg-core/ui-integration

#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
output="$root/build/macos-model-sanitizers"; mkdir -p "$output"
# Normal .app stays untouched. C++ ASan/UBSan runs separately in session-sanitizers.
for test in ModelTests ModelIntegration; do
 swiftc -swift-version 5 -target arm64-apple-macosx12.0 -parse-as-library -sanitize=address -D LANTRANS_GUI_TEST -import-objc-header "$root/tests/session/SessionTest.h" "$root/macos/SessionTransport.swift" "$root/macos/ImagePreview.swift" "$root/macos/ChatModel.swift" "$root/tests/session/$test.swift" "$root/build/macos-app-test/libLanTransSession.a" -lc++ -framework Security -framework CoreFoundation -framework IOKit -framework ImageIO -framework CoreGraphics -framework Combine -o "$output/$test"
done
"$output/ModelTests"
"${LANTRANS_CRYPTO_PYTHON:-python3}" "$root/tests/session/BridgePeerTests.py" "$output/ModelIntegration"

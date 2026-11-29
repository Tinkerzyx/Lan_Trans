#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
output="$root/build/macos-app-test"
ubsan=; flags=; if [[ -n "${LANTRANS_SWIFT_ASAN:-}" ]]; then output="$root/build/macos-model-sanitizers"; flags=-sanitize=address; ubsan="$(xcrun clang -print-runtime-dir)/libclang_rt.ubsan_osx_dynamic.dylib"; fi
mkdir -p "$output"
swiftc -O -swift-version 5 -target arm64-apple-macosx12.0 "$root/tests/files/MakeImageFixtures.swift" -framework ImageIO -framework CoreGraphics -o "$output/make-images"
swiftc -swift-version 5 -target arm64-apple-macosx12.0 -parse-as-library ${flags:+$flags} -D LANTRANS_GUI_TEST -import-objc-header "$root/tests/session/SessionTest.h" "$root/macos/SessionTransport.swift" "$root/macos/ImagePreview.swift" "$root/macos/ChatModel.swift" "$root/tests/files/ImageModelTests.swift" "${LANTRANS_FILE_LIBRARY:-$root/build/macos-app-test/libLanTransSession.a}" ${ubsan:+$ubsan} -lc++ -framework Security -framework CoreFoundation -framework IOKit -framework ImageIO -framework CoreGraphics -framework Combine -o "$output/image-model-tests"
"$output/image-model-tests"
swiftc -swift-version 5 -target arm64-apple-macosx12.0 -parse-as-library ${flags:+$flags} -D LANTRANS_GUI_TEST -import-objc-header "$root/tests/session/SessionTest.h" "$root/macos/SessionTransport.swift" "$root/macos/ImagePreview.swift" "$root/macos/ChatModel.swift" "$root/tests/files/ImageIntegration.swift" "${LANTRANS_FILE_LIBRARY:-$root/build/macos-app-test/libLanTransSession.a}" ${ubsan:+$ubsan} -lc++ -framework Security -framework CoreFoundation -framework IOKit -framework ImageIO -framework CoreGraphics -framework Combine -o "$output/image-integration"
"${LANTRANS_CRYPTO_PYTHON:-python3}" "$root/tests/files/ImagePeerTests.py" "$output/image-integration" "$output/make-images"

#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
output="$root/build/macos-app-test"
ubsan=; flags=; if [[ -n "${LANTRANS_SWIFT_ASAN:-}" ]]; then output="$root/build/macos-model-sanitizers"; flags=-sanitize=address; ubsan="$(xcrun clang -print-runtime-dir)/libclang_rt.ubsan_osx_dynamic.dylib"; fi
mkdir -p "$output"
swiftc -swift-version 5 -target arm64-apple-macosx12.0 -parse-as-library ${flags:+$flags} -D LANTRANS_GUI_TEST -import-objc-header "$root/tests/session/SessionTest.h" "$root/macos/SessionTransport.swift" "$root/macos/ImagePreview.swift" "$root/macos/ChatModel.swift" "$root/tests/files/FileIntegration.swift" "${LANTRANS_FILE_LIBRARY:-$root/build/macos-app-test/libLanTransSession.a}" ${ubsan:+$ubsan} -lc++ -framework Security -framework CoreFoundation -framework IOKit -framework ImageIO -framework CoreGraphics -framework Combine -o "$output/file-integration"
"${LANTRANS_CRYPTO_PYTHON:-python3}" "$root/tests/files/FilePeerTests.py" "$output/file-integration"

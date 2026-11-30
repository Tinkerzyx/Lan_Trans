#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"
mkdir -p build/ipmsg-core
bash tools/build-ipmsg-core.sh > build/ipmsg-core/build.log 2>&1
python3 tests/upstream-macos/prepare_offline_fixtures.py build/ipmsg-core/fixtures.json
xcrun clang -arch arm64 -mmacosx-version-min=12.0 -std=c11 -Wall -Wextra -Werror -I platform/macos/ipmsg-core \
    -c tests/ipmsg-core/CoreC11.c -o build/ipmsg-core/c11.o
xcrun clang -arch arm64 -mmacosx-version-min=12.0 build/ipmsg-core/c11.o \
    -Wl,-ObjC build/ipmsg-core/libLanTransIPCore.a -framework Cocoa -framework Security \
    -framework SystemConfiguration -o build/ipmsg-core/c11-test
build/ipmsg-core/c11-test
xcrun swiftc -target arm64-apple-macosx12.0 \
    -import-objc-header platform/macos/ipmsg-core/LanTransIPCore.h \
    tests/ipmsg-core/CoreSwift.swift build/ipmsg-core/libLanTransIPCore.a \
    -Xlinker -ObjC -framework Cocoa -framework Security -framework SystemConfiguration \
    -o build/ipmsg-core/swift-test
build/ipmsg-core/swift-test build/ipmsg-core/fixtures.json
echo 'PASS C11 ABI and headless original-core target; no application/network startup'

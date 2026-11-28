#!/bin/bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "Run this check on macOS with the full Xcode application installed." >&2
    exit 1
fi
if [[ "$(uname -m)" != "arm64" ]]; then
    echo "The first target is native Apple Silicon. Run from an arm64 terminal, without Rosetta." >&2
    exit 1
fi

sw_vers
git --version
xcode-select --print-path
xcodebuild -version
xcrun clang++ --version
xcrun swiftc --version

output="$root/build/macos-toolchain"
mkdir -p "$output"
source="$root/tests/toolchain"
xcrun clang++ -std=c++17 -Wall -Wextra -Werror \
    -c "$source/BridgeProbe.cpp" -o "$output/BridgeProbe.o"
xcrun swiftc -warnings-as-errors \
    -import-objc-header "$source/BridgeProbe.h" \
    "$source/main.swift" "$output/BridgeProbe.o" \
    -Xlinker -lc++ -o "$output/bridge-probe"
"$output/bridge-probe"
echo "PASS macOS arm64 C++ compilation, Swift linking, UTF-8 boundary and library-owned memory release"
echo "Product version source: $(tr -d '\r\n' < "$root/VERSION.txt")"

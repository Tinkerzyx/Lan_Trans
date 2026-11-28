#!/bin/bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
mode="${1:---cpp-only}"
if [[ $# -gt 1 || ( "$mode" != "--cpp-only" && "$mode" != "--swift" ) ]]; then
    echo "Usage: bash tools/check-macos.sh [--cpp-only|--swift]" >&2
    exit 1
fi
if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "Run this check on macOS with Apple Command Line Tools and the macOS SDK." >&2
    exit 1
fi
if [[ "$(uname -m)" != "arm64" ]]; then
    echo "The first target is native Apple Silicon. Run from an arm64 terminal, without Rosetta." >&2
    exit 1
fi

sw_vers
git --version
xcode-select --print-path
xcrun --sdk macosx --show-sdk-path
xcrun clang++ --version

output="$root/build/macos-toolchain"
mkdir -p "$output"
source="$root/tests/toolchain"
xcrun clang++ -std=c++17 -Wall -Wextra -Werror \
    -c "$source/BridgeProbe.cpp" -o "$output/BridgeProbe.o"
xcrun clang++ -std=c++17 -Wall -Wextra -Werror \
    "$source/cpp_main.cpp" "$output/BridgeProbe.o" -o "$output/cpp-probe"
"$output/cpp-probe"
echo "PASS macOS arm64 C++ compile/link/run and UTF-8 C ABI check"
if [[ "$mode" == "--cpp-only" ]]; then
    echo "Swift bridge not requested. Product version source: $(tr -d '\r\n' < "$root/VERSION.txt")"
    exit 0
fi
xcrun swiftc --version
xcrun swiftc -warnings-as-errors \
    -import-objc-header "$source/BridgeProbe.h" \
    "$source/main.swift" "$output/BridgeProbe.o" \
    -Xlinker -lc++ -o "$output/bridge-probe"
"$output/bridge-probe"
echo "PASS macOS arm64 C++ compilation, Swift linking, UTF-8 boundary and library-owned memory release"
echo "Product version source: $(tr -d '\r\n' < "$root/VERSION.txt")"

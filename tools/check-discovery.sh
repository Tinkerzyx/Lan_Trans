#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ "$(uname -s)" != Darwin || "$(uname -m)" != arm64 ]]; then
    echo 'Run this TEST probe on native Apple Silicon macOS.' >&2
    exit 1
fi
output="$root/build/discovery"
mkdir -p "$output"
"${CXX:-c++}" -std=c++17 -Wall -Wextra -Werror ${LANTRANS_SANITIZER_FLAGS:-} \
    "$root/shared/engine/Discovery.cpp" "$root/shared/engine/DiscoveryWire.cpp" \
    "$root/shared/engine/WirePacket.cpp" "$root/shared/engine/IPDict.cpp" \
    "$root/tests/discovery/DiscoveryProbe.cpp" -o "$output/discovery-probe"
"$output/discovery-probe" --self-test

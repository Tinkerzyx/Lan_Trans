#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
output="$root/build/portable-protocol"
mkdir -p "$output"
"${CXX:-c++}" -std=c++17 -Wall -Wextra -Werror ${LANTRANS_SANITIZER_FLAGS:-} \
    "$root/shared/engine/WirePacket.cpp" "$root/tests/protocol/WirePacketTests.cpp" \
    -o "$output/wire-tests"
"$output/wire-tests" "$root/tests/protocol/v1-packets.txt"

#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
output="$root/build/portable-protocol"
mkdir -p "$output"
"${CXX:-c++}" -std=c++17 -Wall -Wextra -Werror ${LANTRANS_SANITIZER_FLAGS:-} \
    "$root/shared/engine/WirePacket.cpp" "$root/tests/protocol/WirePacketTests.cpp" \
    -o "$output/wire-tests"
"$output/wire-tests" "$root/tests/protocol/v1-packets.txt"
"${CXX:-c++}" -std=c++17 -Wall -Wextra -Werror ${LANTRANS_SANITIZER_FLAGS:-} \
    "$root/shared/engine/IPDict.cpp" "$root/tests/protocol/IPDictTests.cpp" \
    -o "$output/ipdict-tests"
"$output/ipdict-tests" "$root/tests/protocol/ipdict-reference.txt"
"${CC:-cc}" -std=c11 -pedantic-errors -Wall -Wextra -Werror ${LANTRANS_SANITIZER_FLAGS:-} \
    -c "$root/tests/protocol/IPDictC11.c" -o "$output/ipdict-c11.o"
"${CXX:-c++}" -std=c++17 -Wall -Wextra -Werror ${LANTRANS_SANITIZER_FLAGS:-} \
    "$root/shared/engine/IPDict.cpp" "$output/ipdict-c11.o" -o "$output/ipdict-c11"
"$output/ipdict-c11"

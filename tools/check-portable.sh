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
"${CXX:-c++}" -std=c++17 -Wall -Wextra -Werror ${LANTRANS_SANITIZER_FLAGS:-} \
    "$root/shared/engine/Discovery.cpp" "$root/shared/engine/DiscoveryWire.cpp" \
    "$root/shared/engine/WirePacket.cpp" "$root/shared/engine/IPDict.cpp" \
    "$root/tests/discovery/DiscoveryTests.cpp" -o "$output/discovery-tests"
"$output/discovery-tests"
"${CC:-cc}" -std=c11 -pedantic-errors -Wall -Wextra -Werror ${LANTRANS_SANITIZER_FLAGS:-} \
    -c "$root/tests/discovery/DiscoveryC11.c" -o "$output/discovery-c11.o"
"${CXX:-c++}" -std=c++17 -Wall -Wextra -Werror ${LANTRANS_SANITIZER_FLAGS:-} \
    "$root/shared/engine/Discovery.cpp" "$root/shared/engine/DiscoveryWire.cpp" \
    "$root/shared/engine/WirePacket.cpp" "$root/shared/engine/IPDict.cpp" \
    "$output/discovery-c11.o" -o "$output/discovery-c11"
"$output/discovery-c11"
"${CXX:-c++}" -std=c++17 -Wall -Wextra -Werror ${LANTRANS_SANITIZER_FLAGS:-} "$root/shared/engine/FileWire.cpp" "$root/tests/files/WireTests.cpp" -o "$output/file-wire-tests"
"$output/file-wire-tests"
"${CC:-cc}" -std=c11 -pedantic-errors -Wall -Wextra -Werror ${LANTRANS_SANITIZER_FLAGS:-} -c "$root/tests/files/FileC11.c" -o "$output/file-c11.o"
"${CXX:-c++}" -std=c++17 -Wall -Wextra -Werror ${LANTRANS_SANITIZER_FLAGS:-} "$root/shared/engine/FileWire.cpp" "$output/file-c11.o" -o "$output/file-c11"
"$output/file-c11"

"${CC:-cc}" -std=c11 -pedantic-errors -Wall -Wextra -Werror ${LANTRANS_SANITIZER_FLAGS:-} -c "$root/tests/files/GrantScopeTests.c" -o "$output/grant-scope.o"
"${CXX:-c++}" -std=c++17 -Wall -Wextra -Werror ${LANTRANS_SANITIZER_FLAGS:-} "$root/shared/engine/FileWire.cpp" "$output/grant-scope.o" -o "$output/grant-scope"
"$output/grant-scope"

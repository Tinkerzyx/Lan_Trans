#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ "$(uname -s)" != Darwin || "$(uname -m)" != arm64 ]]; then echo 'Requires native Apple Silicon macOS.' >&2; exit 1; fi
output="$root/build/macos-identity"
mkdir -p "$output"
common=( -std=c++17 -Wall -Wextra -Werror -mmacosx-version-min=12.0 )
implementation=( "$root/platform/macos/IdentityInternal.cpp" "$root/platform/macos/MacIdentity.cpp" )
frameworks=( -framework IOKit -framework CoreFoundation )
"${CXX:-c++}" "${common[@]}" ${LANTRANS_SANITIZER_FLAGS:-} \
    "$root/platform/macos/IdentityInternal.cpp" "$root/tests/identity/IdentityTests.cpp" -o "$output/unit-tests"
"$output/unit-tests" "$root/tests/identity/sha256-vectors.txt"
"${CC:-cc}" -std=c11 -pedantic-errors -Wall -Wextra -Werror -mmacosx-version-min=12.0 ${LANTRANS_SANITIZER_FLAGS:-} \
    -c "$root/tests/identity/IdentityC11.c" -o "$output/c11.o"
"${CXX:-c++}" "${common[@]}" ${LANTRANS_SANITIZER_FLAGS:-} "${implementation[@]}" "$output/c11.o" "${frameworks[@]}" -o "$output/c11-tests"
"$output/c11-tests"
"${CXX:-c++}" "${common[@]}" ${LANTRANS_SANITIZER_FLAGS:-} "${implementation[@]}" "$root/tests/identity/IdentityProcesses.cpp" "${frameworks[@]}" -o "$output/process-tests"
"$output/process-tests"
"${CXX:-c++}" "${common[@]}" ${LANTRANS_SANITIZER_FLAGS:-} -DLANTRANS_REAL_IDENTITY_PROBE=1 \
    "${implementation[@]}" "$root/shared/engine/Discovery.cpp" "$root/shared/engine/DiscoveryWire.cpp" \
    "$root/shared/engine/WirePacket.cpp" "$root/shared/engine/IPDict.cpp" \
    "$root/tests/discovery/DiscoveryProbe.cpp" "${frameworks[@]}" -o "$output/real-identity-probe"
echo 'PASS real-identity DEV probe built; no network accessed, no UUID/token logged'

#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
mkdir -p "$root/build/chat"
common=(-std=c++17 -Wall -Wextra -Werror -mmacosx-version-min=12.0)
sources=("$root/shared/engine/Chat.cpp" "$root/shared/engine/Crypto.cpp" "$root/shared/engine/IPDict.cpp" "$root/shared/engine/WirePacket.cpp" "$root/platform/macos/MacCrypto.cpp")
"${CXX:-c++}" "${common[@]}" ${LANTRANS_SANITIZER_FLAGS:-} "${sources[@]}" "$root/tests/chat/ChatTests.cpp" -framework Security -framework CoreFoundation -o "$root/build/chat/unit-tests"
"$root/build/chat/unit-tests"
"${CC:-cc}" -std=c11 -pedantic-errors -Wall -Wextra -Werror -mmacosx-version-min=12.0 ${LANTRANS_SANITIZER_FLAGS:-} -c "$root/tests/chat/ChatC11.c" -o "$root/build/chat/chat-c11.o"
"${CXX:-c++}" "${common[@]}" ${LANTRANS_SANITIZER_FLAGS:-} "${sources[@]}" "$root/build/chat/chat-c11.o" -framework Security -framework CoreFoundation -o "$root/build/chat/c11-tests"
"$root/build/chat/c11-tests"
"${CXX:-c++}" "${common[@]}" ${LANTRANS_SANITIZER_FLAGS:-} "$root/tests/chat/DiagnosticsTests.cpp" -o "$root/build/chat/diagnostic-tests"
"$root/build/chat/diagnostic-tests" "$root/build/chat/diagnostic-unit-report.txt"
bash "$root/tools/build-macos-chat.sh" production
bash "$root/tools/build-macos-chat.sh" test
"${LANTRANS_CRYPTO_PYTHON:-python3}" "$root/tests/chat/ChatPeerTests.py" "$root/build/chat/chat-test"
"${LANTRANS_CRYPTO_PYTHON:-python3}" "$root/tests/chat/LauncherTests.py" "$root"
"${LANTRANS_CRYPTO_PYTHON:-python3}" "$root/tests/chat/ChatDiagnosticsTests.py" "$root/build/chat/chat-test"

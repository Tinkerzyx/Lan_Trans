#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
mkdir -p "$root/build/chat"
sources=(shared/engine/FileWire.cpp shared/engine/Chat.cpp shared/engine/Crypto.cpp shared/engine/IPDict.cpp shared/engine/WirePacket.cpp shared/engine/Discovery.cpp shared/engine/DiscoveryWire.cpp platform/macos/MacCrypto.cpp platform/macos/ChatStore.cpp platform/macos/MacIdentity.cpp platform/macos/IdentityInternal.cpp platform/macos/MacSession.cpp platform/macos/MacSessionEngine.cpp platform/macos/MacFiles.cpp platform/macos/MacFilesSession.cpp platform/macos/ChatDev.cpp)
args=(); for source in "${sources[@]}"; do args+=("$root/$source"); done
mode=${1:-production}
case "$mode" in
 production) define=; output=chat-dev;;
 test) define=-DLANTRANS_CHAT_TEST; output=chat-test;;
 *) exit 2;;
esac
"${CXX:-c++}" -std=c++17 -Wall -Wextra -Werror -mmacosx-version-min=12.0 ${LANTRANS_SANITIZER_FLAGS:-} ${define:+$define} "${args[@]}" -framework Security -framework CoreFoundation -framework IOKit -o "$root/build/chat/$output"

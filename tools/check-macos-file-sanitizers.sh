#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
output="$root/build/macos-file-sanitizers"; mkdir -p "$output"
sources=(shared/engine/FileWire.cpp shared/engine/Chat.cpp shared/engine/Crypto.cpp shared/engine/IPDict.cpp shared/engine/WirePacket.cpp shared/engine/Discovery.cpp shared/engine/DiscoveryWire.cpp platform/macos/MacCrypto.cpp platform/macos/ChatStore.cpp platform/macos/MacIdentity.cpp platform/macos/IdentityInternal.cpp platform/macos/MacSession.cpp platform/macos/MacSessionEngine.cpp platform/macos/MacFiles.cpp platform/macos/MacFilesSession.cpp)
objects=()
for source in "${sources[@]}"; do
 object="$output/$(basename "$source" .cpp).o"
 c++ -std=c++17 -Wall -Wextra -Werror -mmacosx-version-min=12.0 -DLANTRANS_CHAT_TEST -fsanitize=address,undefined -fno-omit-frame-pointer -c "$root/$source" -o "$object"
 objects+=("$object")
done
ar rcs "$output/libFileSession.a" "${objects[@]}"
LANTRANS_FILE_LIBRARY="$output/libFileSession.a" LANTRANS_SWIFT_ASAN=1 bash "$root/tools/check-macos-files.sh"

LANTRANS_FILE_LIBRARY="$output/libFileSession.a" LANTRANS_SWIFT_ASAN=1 bash "$root/tools/check-macos-images.sh"

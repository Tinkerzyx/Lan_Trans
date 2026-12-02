#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"
output="$root/build/ipmsg-core"
mkdir -p "$output"
# Zero-context patch offsets are valid only for the recorded, untouched upstream.
python3 - <<'VERIFY'
from pathlib import Path
import hashlib,json
root=Path('upstream/ipmessenger-macos')
rows=json.loads(Path('docs/references/ipmessenger-macos-files.json').read_text())
assert {str(p.relative_to(root)) for p in root.rglob('*') if p.is_file()}=={r['path'] for r in rows}
for row in rows:
    data=(root/row['path']).read_bytes()
    assert len(data)==row['bytes'] and hashlib.sha256(data).hexdigest()==row['sha256'],row['path']
VERIFY
stage="$(mktemp -d "$output/stage.XXXXXX")"
ditto upstream/ipmessenger-macos/src "$stage/src"
relative="${stage#"$root/"}/src"
git apply --unidiff-zero --check --directory="$relative" platform/macos/ipmsg-core/upstream-headless.patch
git apply --unidiff-zero --directory="$relative" platform/macos/ipmsg-core/upstream-headless.patch
git apply --unidiff-zero --check --directory="$relative" platform/macos/ipmsg-core/upstream-directory.patch
git apply --unidiff-zero --directory="$relative" platform/macos/ipmsg-core/upstream-directory.patch
sources=(MessageCenter Config UserManager UserInfo RecvMessage SendMessage RecvFile RecvAttachment RecvClipboard SendAttachment RetryInfo CryptoManager CryptoCapability RSAPublicKey RefuseInfo DebugLog NSData+IPMessenger NSString+IPMessenger)
objects=()
flags=(-arch arm64 -fobjc-arc -mmacosx-version-min=12.0 -I "$stage/src" -I "$root/platform/macos/ipmsg-core" -include "$root/platform/macos/ipmsg-core/CoreNames.h")
for name in "${sources[@]}"; do
    xcrun clang "${flags[@]}" -c "$stage/src/$name.m" -o "$stage/$name.o"
    objects+=("$stage/$name.o")
done
provider_sources=(shared/engine/FileWire.cpp platform/macos/MacFiles.cpp platform/macos/MacIdentity.cpp platform/macos/IdentityInternal.cpp platform/macos/ChatStore.cpp platform/macos/MacCrypto.cpp shared/engine/Crypto.cpp shared/engine/IPDict.cpp shared/engine/Chat.cpp shared/engine/WirePacket.cpp shared/engine/Discovery.cpp shared/engine/DiscoveryWire.cpp)
for source in "${provider_sources[@]}"; do
    [[ "$source" != platform/macos/MacFiles.cpp ]] || continue
    object="$stage/$(basename "$source" .cpp)-provider.o"
    xcrun clang++ -arch arm64 -std=c++17 -mmacosx-version-min=12.0 -Wall -Wextra -Werror -DLANTRANS_ORIGINAL_DIRECTORY -c "$source" -o "$object"
    objects+=("$object")
done
xcrun clang "${flags[@]}" -Wall -Wextra -Werror -c platform/macos/ipmsg-core/CoreListener.m -o "$stage/listener.o"
objects+=("$stage/listener.o")
xcrun clang "${flags[@]}" -Wall -Wextra -Werror -c platform/macos/ipmsg-core/CoreRuntime.m -o "$stage/runtime.o"
objects+=("$stage/runtime.o")
xcrun clang++ "${flags[@]}" -std=c++17 -Wall -Wextra -Werror -c platform/macos/ipmsg-core/CoreChatLane.mm -o "$stage/chat-lane.o"
objects+=("$stage/chat-lane.o")
xcrun clang++ "${flags[@]}" -std=c++17 -Wall -Wextra -Werror -c platform/macos/ipmsg-core/CorePeerDirectory.mm -o "$stage/peer-directory.o"
objects+=("$stage/peer-directory.o")
xcrun clang++ "${flags[@]}" -std=c++17 -Wall -Wextra -Werror -c platform/macos/ipmsg-core/CoreFileLane.mm -o "$stage/file-lane.o"
objects+=("$stage/file-lane.o")

for mode in production test; do
    mode_flags=("${flags[@]}")
    [[ "$mode" != test ]] || mode_flags+=(-DLANTRANS_IPCORE_TESTING)
    xcrun clang "${mode_flags[@]}" -Wall -Wextra -Werror -c platform/macos/ipmsg-core/LanTransIPCore.m -o "$stage/bridge-$mode.o"
    xcrun clang++ "${mode_flags[@]}" -std=c++17 -Wall -Wextra -Werror -c platform/macos/ipmsg-core/CoreProviders.mm -o "$stage/providers-$mode.o"
    xcrun clang++ "${mode_flags[@]}" -std=c++17 -Wall -Wextra -Werror -c platform/macos/ipmsg-core/CoreDirectoryProducer.mm -o "$stage/directory-producer-$mode.o"
    file_flags=(-arch arm64 -std=c++17 -mmacosx-version-min=12.0 -Wall -Wextra -Werror -DLANTRANS_ORIGINAL_DIRECTORY)
    [[ "$mode" != test ]] || file_flags+=(-DLANTRANS_IPCORE_TESTING)
    xcrun clang++ "${file_flags[@]}" -c platform/macos/MacFiles.cpp -o "$stage/mac-files-$mode.o"
    suffix=""; [[ "$mode" != test ]] || suffix="-test"
    xcrun libtool -static -o "$output/libLanTransIPCore$suffix.a" "${objects[@]}" "$stage/mac-files-$mode.o" "$stage/directory-producer-$mode.o" "$stage/bridge-$mode.o" "$stage/providers-$mode.o"
done
nm -g "$output/libLanTransIPCore.a" > "$output/production-symbols.txt" 2>/dev/null
if rg 'LT_ICTest|ProducerTestHooks|testRequest' "$output/production-symbols.txt"; then echo 'Test API in production library' >&2; exit 1; fi
printf '%s\n' "$stage" > "$output/latest-stage.txt"
# AppKit data types (NSImage/NSFont) remain; original windows/updater must not.
nm -u "$output/libLanTransIPCore.a" > "$output/undefined-symbols.txt" 2>/dev/null
if rg '_(NSApp$|OBJC_CLASS_\$_(NSAlert|NSApplication|AppControl|PortChangeControl|SendControl|ReceiveControl|NoticeControl|SPU))' "$output/undefined-symbols.txt"; then
    echo 'Unexpected original UI/updater dependency' >&2; exit 1
fi
echo 'Built arm64 libLanTransIPCore.a without original windows or Sparkle'

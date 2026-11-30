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
sources=(MessageCenter Config UserManager UserInfo RecvMessage SendMessage RecvFile RecvAttachment RecvClipboard SendAttachment RetryInfo CryptoManager CryptoCapability RSAPublicKey RefuseInfo DebugLog NSData+IPMessenger NSString+IPMessenger)
objects=()
flags=(-arch arm64 -fobjc-arc -mmacosx-version-min=12.0 -I "$stage/src" -I "$root/platform/macos/ipmsg-core" -include "$root/platform/macos/ipmsg-core/CoreNames.h")
for name in "${sources[@]}"; do
    xcrun clang "${flags[@]}" -c "$stage/src/$name.m" -o "$stage/$name.o"
    objects+=("$stage/$name.o")
done
xcrun clang "${flags[@]}" -Wall -Wextra -Werror -c platform/macos/ipmsg-core/LanTransIPCore.m -o "$stage/bridge.o"
xcrun libtool -static -o "$output/libLanTransIPCore.a" "${objects[@]}" "$stage/bridge.o"
printf '%s\n' "$stage" > "$output/latest-stage.txt"
# AppKit data types (NSImage/NSFont) remain; original windows/updater must not.
nm -u "$output/libLanTransIPCore.a" > "$output/undefined-symbols.txt" 2>/dev/null
if rg '_(NSApp$|OBJC_CLASS_\$_(NSAlert|NSApplication|AppControl|PortChangeControl|SendControl|ReceiveControl|NoticeControl|SPU))' "$output/undefined-symbols.txt"; then
    echo 'Unexpected original UI/updater dependency' >&2; exit 1
fi
echo 'Built arm64 libLanTransIPCore.a without original windows or Sparkle'

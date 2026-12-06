#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
mode=${1:-production}
case "$mode" in
 production) exec bash "$root/tools/build-macos-original-core-app.sh" default;;
 legacy-production) output="$root/build/macos-legacy-app"; define=; swift_define=; header="$root/platform/macos/MacSession.h"; bundle=LanTrans.app; identifier=com.tinkerzyx.lantrans.legacy.dev;;
 test) output="$root/build/macos-app-test"; define=-DLANTRANS_CHAT_TEST; swift_define=-DLANTRANS_GUI_TEST; header="$root/tests/session/SessionTest.h"; bundle=LanTransUITest.app; identifier=com.tinkerzyx.lantrans.ui-test;;
 *) exit 2;;
esac
if [[ -n "${LANTRANS_SANITIZER_FLAGS:-}" ]]; then output="$root/build/macos-app-sanitizers"; fi
app="$output/$bundle"
mkdir -p "$output/objects" "$app/Contents/MacOS" "$app/Contents/Resources"
sources=(shared/engine/FileWire.cpp shared/engine/Chat.cpp shared/engine/Crypto.cpp shared/engine/IPDict.cpp shared/engine/WirePacket.cpp shared/engine/Discovery.cpp shared/engine/DiscoveryWire.cpp platform/macos/MacCrypto.cpp platform/macos/ChatStore.cpp platform/macos/MacIdentity.cpp platform/macos/IdentityInternal.cpp platform/macos/MacSession.cpp platform/macos/MacSessionEngine.cpp platform/macos/MacFiles.cpp platform/macos/MacFilesSession.cpp)
objects=()
for source in "${sources[@]}"; do
 object="$output/objects/$(basename "$source" .cpp).o"
 "${CXX:-c++}" -std=c++17 -Wall -Wextra -Werror -mmacosx-version-min=12.0 ${LANTRANS_SANITIZER_FLAGS:-} ${define:+$define} -c "$root/$source" -o "$object"
 objects+=("$object")
done
ar rcs "$output/libLanTransSession.a" "${objects[@]}"
swift_sanitizer=; if [[ -n "${LANTRANS_SANITIZER_FLAGS:-}" ]]; then swift_sanitizer=-sanitize=address; fi
swiftc -swift-version 5 -target arm64-apple-macosx12.0 -parse-as-library ${swift_define:+$swift_define} ${swift_sanitizer:+$swift_sanitizer} -import-objc-header "$header" "$root/macos/SessionTransport.swift" "$root/macos/ImagePreview.swift" "$root/macos/ChatModel.swift" "$root/macos/LanTransApp.swift" "$output/libLanTransSession.a" -lc++ -framework Security -framework CoreFoundation -framework IOKit -framework ImageIO -framework CoreGraphics -framework SwiftUI -framework AppKit -o "$app/Contents/MacOS/LanTrans"
version="$(tr -d '\r\n' < "$root/VERSION.txt")"
python3 - "$app/Contents/Info.plist" "$version" "$identifier" <<'PY'
import plistlib,sys
p={'CFBundleExecutable':'LanTrans','CFBundleIdentifier':sys.argv[3],'CFBundleName':'LanTrans','CFBundleDisplayName':'LanTrans','CFBundlePackageType':'APPL','CFBundleVersion':sys.argv[2],'CFBundleShortVersionString':sys.argv[2],'CFBundleIconFile':'LanTrans.icns','LSMinimumSystemVersion':'12.0','NSPrincipalClass':'NSApplication','NSHighResolutionCapable':True,'NSLocalNetworkUsageDescription':'LanTrans connects to the local network device you select for encrypted chat and file transfer.'}
with open(sys.argv[1],'wb') as f:plistlib.dump(p,f)
PY
swift "$root/tools/macos-icon.swift" "$root/assets/LanTrans-macOS-approved.png" "$output/LanTrans.iconset"
iconutil -c icns "$output/LanTrans.iconset" -o "$app/Contents/Resources/LanTrans.icns"
cp "$root/upstream/ipmsg-master/readme.txt" "$app/Contents/Resources/IPMessenger-Notice.txt"
printf 'LanTrans local development build. Upstream BSD license and notices: IPMessenger-Notice.txt.\n' > "$app/Contents/Resources/Notices.txt"
# Local ad-hoc signing only; no release, Developer ID or notarization.
codesign --force --sign - "$app"
if [[ -z "${LANTRANS_SANITIZER_FLAGS:-}" ]]; then ditto -c -k --sequesterRsrc --keepParent "$app" "$output/LanTrans-macOS.zip"; fi
printf '%s\n' "$app"

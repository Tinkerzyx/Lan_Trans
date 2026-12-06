#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"
case "${1:-candidate}" in
 candidate) output="$root/build/macos-original-core-app"; identifier=com.tinkerzyx.lantrans.original-core.dev;;
 default) output="$root/build/macos-app"; identifier=com.tinkerzyx.lantrans.dev;;
 *) echo 'Usage: build-macos-original-core-app.sh [candidate|default]' >&2; exit 2;;
esac
bash tools/build-ipmsg-core.sh
app="$output/LanTrans.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
swiftc -swift-version 5 -target arm64-apple-macosx12.0 -parse-as-library -D LANTRANS_ORIGINAL_CORE -import-objc-header platform/macos/ipmsg-core/LanTransIPCore.h macos/SessionTransport.swift macos/OriginalCoreTransport.swift macos/ImagePreview.swift macos/ChatModel.swift macos/LanTransApp.swift build/ipmsg-core/libLanTransIPCore.a -Xlinker -ObjC -lc++ -framework Cocoa -framework Security -framework SystemConfiguration -framework IOKit -framework ImageIO -framework CoreGraphics -framework SwiftUI -o "$app/Contents/MacOS/LanTrans"
version="$(tr -d '\r\n' < "$root/VERSION.txt")"
python3 - "$app/Contents/Info.plist" "$version" "$identifier" <<'PY'
import plistlib,sys
p={'CFBundleExecutable':'LanTrans','CFBundleIdentifier':sys.argv[3],'CFBundleName':'LanTrans','CFBundleDisplayName':'LanTrans','CFBundlePackageType':'APPL','CFBundleVersion':sys.argv[2],'CFBundleShortVersionString':sys.argv[2],'CFBundleIconFile':'LanTrans.icns','LSMinimumSystemVersion':'12.0','NSPrincipalClass':'NSApplication','NSHighResolutionCapable':True,'NSLocalNetworkUsageDescription':'LanTrans discovers nearby LanTrans devices on your local network so you can select a contact for encrypted chat and file transfer.'}
with open(sys.argv[1],'wb') as f:plistlib.dump(p,f)
PY
swift "$root/tools/macos-icon.swift" "$root/assets/LanTrans-macOS-approved.png" "$output/LanTrans.iconset"
iconutil -c icns "$output/LanTrans.iconset" -o "$app/Contents/Resources/LanTrans.icns"
cp "$root/assets/LanTrans-menubar.png" "$app/Contents/Resources/LanTrans-menubar.png"
cp "$root/assets/PresenceSwitch.png" "$app/Contents/Resources/PresenceSwitch.png"
cp "$root/upstream/ipmsg-master/readme.txt" "$app/Contents/Resources/IPMessenger-Notice.txt"
printf 'LanTrans local development build. Upstream BSD license and notices: IPMessenger-Notice.txt.\n' > "$app/Contents/Resources/Notices.txt"
ditto "$root/upstream/ipmessenger-macos" "$app/Contents/Resources/IPMessenger-macOS-Source"
mkdir -p "$app/Contents/Resources/IPMessenger-macOS-Source/LanTrans-patches"
cp "$root/platform/macos/ipmsg-core/upstream-headless.patch" "$root/platform/macos/ipmsg-core/upstream-directory.patch" "$app/Contents/Resources/IPMessenger-macOS-Source/LanTrans-patches/"
printf 'Build adapters and patch application: https://github.com/Tinkerzyx/Lan_Trans/tree/main/platform/macos/ipmsg-core (development source follows the corresponding Git commit).\n' > "$app/Contents/Resources/IPMessenger-macOS-Source/LanTrans-patches/README.txt"
# Local ad-hoc signing only; no release, Developer ID or notarization.
codesign --force --sign - "$app"
if true; then ditto -c -k --sequesterRsrc --keepParent "$app" "$output/LanTrans-macOS.zip"; fi
printf '%s\n' "$app"

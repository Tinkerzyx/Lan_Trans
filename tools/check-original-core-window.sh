#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/ipmsg-core
# Fixture owns all events; linked production transport is never instantiated.
xcrun swiftc -swift-version 5 -target arm64-apple-macosx12.0 -parse-as-library -D LANTRANS_WINDOW_RENDER -D LANTRANS_ORIGINAL_CORE -import-objc-header platform/macos/ipmsg-core/LanTransIPCore.h macos/SessionTransport.swift macos/OriginalCoreTransport.swift macos/ImagePreview.swift macos/ChatModel.swift macos/LanTransApp.swift tests/session/WindowRender.swift build/ipmsg-core/libLanTransIPCore.a -Xlinker -ObjC -lc++ -framework Cocoa -framework Security -framework SystemConfiguration -framework IOKit -framework ImageIO -framework CoreGraphics -framework SwiftUI -o build/ipmsg-core/window-render
build/ipmsg-core/window-render "$PWD/build/ipmsg-core/window.png"

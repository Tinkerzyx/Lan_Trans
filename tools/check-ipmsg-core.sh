#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"
mkdir -p build/ipmsg-core
python3 tests/ipmsg-core/SymbolGateTests.py
bash tools/build-ipmsg-core.sh > build/ipmsg-core/build.log 2>&1
python3 tests/upstream-macos/prepare_offline_fixtures.py build/ipmsg-core/fixtures.json
xcrun clang -arch arm64 -mmacosx-version-min=12.0 -std=c11 -Wall -Wextra -Werror -I platform/macos/ipmsg-core \
    -c tests/ipmsg-core/CoreC11.c -o build/ipmsg-core/c11.o
xcrun clang++ -arch arm64 -mmacosx-version-min=12.0 build/ipmsg-core/c11.o \
    -Wl,-ObjC build/ipmsg-core/libLanTransIPCore.a -framework Cocoa -framework Security \
    -framework SystemConfiguration -framework IOKit -o build/ipmsg-core/c11-test
build/ipmsg-core/c11-test
xcrun swiftc -target arm64-apple-macosx12.0 \
    -import-objc-header platform/macos/ipmsg-core/LanTransIPCore.h \
    tests/ipmsg-core/CoreSwift.swift build/ipmsg-core/libLanTransIPCore.a \
    -Xlinker -ObjC -framework Cocoa -framework Security -framework SystemConfiguration -framework IOKit -lc++ \
    -o build/ipmsg-core/swift-test
build/ipmsg-core/swift-test build/ipmsg-core/fixtures.json
echo 'PASS C11 ABI and headless original-core target; no application/network startup'

xcrun swiftc -target arm64-apple-macosx12.0 -Xcc -DLANTRANS_IPCORE_TESTING \
    -import-objc-header platform/macos/ipmsg-core/CoreTesting.h \
    tests/ipmsg-core/ProvidersSwift.swift build/ipmsg-core/libLanTransIPCore-test.a \
    -Xlinker -ObjC -framework Cocoa -framework Security -framework SystemConfiguration -framework IOKit -lc++ \
    -o build/ipmsg-core/providers-test
build/ipmsg-core/providers-test

stage="$(cat build/ipmsg-core/latest-stage.txt)"
xcrun clang -arch arm64 -fobjc-arc -mmacosx-version-min=12.0 -Wall -Wextra -Werror \
    -I "$stage/src" -I platform/macos/ipmsg-core -include platform/macos/ipmsg-core/CoreNames.h \
    -c tests/ipmsg-core/RuntimeTests.m -o build/ipmsg-core/runtime-test.o
xcrun clang++ -arch arm64 -mmacosx-version-min=12.0 build/ipmsg-core/runtime-test.o \
    -Wl,-ObjC build/ipmsg-core/libLanTransIPCore.a -framework Cocoa -framework Security \
    -framework SystemConfiguration -framework IOKit -o build/ipmsg-core/runtime-test
build/ipmsg-core/runtime-test

xcrun clang -arch arm64 -fobjc-arc -mmacosx-version-min=12.0 -Wall -Wextra -Werror \
    -I "$stage/src" -I platform/macos/ipmsg-core -include platform/macos/ipmsg-core/CoreNames.h \
    -c tests/ipmsg-core/WorkerTests.m -o build/ipmsg-core/worker-test.o
xcrun clang++ -arch arm64 -mmacosx-version-min=12.0 build/ipmsg-core/worker-test.o \
    -Wl,-ObjC build/ipmsg-core/libLanTransIPCore.a -framework Cocoa -framework Security \
    -framework SystemConfiguration -framework IOKit -o build/ipmsg-core/worker-test
build/ipmsg-core/worker-test

xcrun clang -arch arm64 -fobjc-arc -mmacosx-version-min=12.0 -Wall -Wextra -Werror \
    -I "$stage/src" -I platform/macos/ipmsg-core -include platform/macos/ipmsg-core/CoreNames.h \
    -c tests/ipmsg-core/TimerTests.m -o build/ipmsg-core/timer-test.o
xcrun clang++ -arch arm64 -mmacosx-version-min=12.0 build/ipmsg-core/timer-test.o \
    -Wl,-ObjC build/ipmsg-core/libLanTransIPCore.a -framework Cocoa -framework Security \
    -framework SystemConfiguration -framework IOKit -o build/ipmsg-core/timer-test
build/ipmsg-core/timer-test

xcrun clang++ -arch arm64 -fobjc-arc -std=c++17 -mmacosx-version-min=12.0 -Wall -Wextra -Werror \
    -DLANTRANS_IPCORE_TESTING -I . -I "$stage/src" -I platform/macos/ipmsg-core \
    -include platform/macos/ipmsg-core/CoreNames.h tests/ipmsg-core/CryptoProviderTests.mm \
    -Wl,-ObjC build/ipmsg-core/libLanTransIPCore-test.a -framework Cocoa -framework Security \
    -framework SystemConfiguration -framework IOKit -o build/ipmsg-core/crypto-provider-test
build/ipmsg-core/crypto-provider-test

xcrun clang++ -arch arm64 -fobjc-arc -std=c++17 -mmacosx-version-min=12.0 -Wall -Wextra -Werror \
    -DLANTRANS_IPCORE_TESTING -I . -I "$stage/src" -I platform/macos/ipmsg-core \
    -include platform/macos/ipmsg-core/CoreNames.h tests/ipmsg-core/ChatLaneTests.mm \
    -Wl,-ObjC build/ipmsg-core/libLanTransIPCore-test.a -framework Cocoa -framework Security \
    -framework SystemConfiguration -framework IOKit -o build/ipmsg-core/chat-lane-test
build/ipmsg-core/chat-lane-test

xcrun clang++ -arch arm64 -fobjc-arc -std=c++17 -mmacosx-version-min=12.0 -Wall -Wextra -Werror \
    -DLANTRANS_IPCORE_TESTING -I . -I "$stage/src" -I platform/macos/ipmsg-core \
    -include platform/macos/ipmsg-core/CoreNames.h tests/ipmsg-core/PeerControlTests.mm \
    -Wl,-ObjC build/ipmsg-core/libLanTransIPCore-test.a -framework Cocoa -framework Security \
    -framework SystemConfiguration -framework IOKit -o build/ipmsg-core/peer-control-test
build/ipmsg-core/peer-control-test

xcrun clang++ -arch arm64 -fobjc-arc -std=c++17 -mmacosx-version-min=12.0 -Wall -Wextra -Werror \
    -DLANTRANS_IPCORE_TESTING -I . -I "$stage/src" -I platform/macos/ipmsg-core \
    -include platform/macos/ipmsg-core/CoreNames.h tests/ipmsg-core/DiscoveryPumpTests.mm \
    -Wl,-ObjC build/ipmsg-core/libLanTransIPCore-test.a -framework Cocoa -framework Security \
    -framework SystemConfiguration -framework IOKit -o build/ipmsg-core/discovery-pump-test
build/ipmsg-core/discovery-pump-test

xcrun clang++ -arch arm64 -fobjc-arc -std=c++17 -mmacosx-version-min=12.0 -Wall -Wextra -Werror \
    -DLANTRANS_IPCORE_TESTING -I . -I "$stage/src" -I platform/macos/ipmsg-core \
    -include platform/macos/ipmsg-core/CoreNames.h tests/ipmsg-core/StartupTests.mm \
    -Wl,-ObjC build/ipmsg-core/libLanTransIPCore-test.a -framework Cocoa -framework Security \
    -framework SystemConfiguration -framework IOKit -o build/ipmsg-core/startup-test
build/ipmsg-core/startup-test

xcrun clang++ -arch arm64 -fobjc-arc -std=c++17 -mmacosx-version-min=12.0 -Wall -Wextra -Werror \
    -DLANTRANS_IPCORE_TESTING -I . -I "$stage/src" -I platform/macos/ipmsg-core \
    -include platform/macos/ipmsg-core/CoreNames.h tests/ipmsg-core/PresenceTests.mm \
    -Wl,-ObjC build/ipmsg-core/libLanTransIPCore-test.a -framework Cocoa -framework Security \
    -framework SystemConfiguration -framework IOKit -o build/ipmsg-core/presence-test
build/ipmsg-core/presence-test

xcrun clang++ -arch arm64 -std=c++17 -mmacosx-version-min=12.0 -Wall -Wextra -Werror -I . \
    tests/ipmsg-core/FileHostTests.cpp build/ipmsg-core/libLanTransIPCore.a \
    -framework Cocoa -framework Security -framework SystemConfiguration -framework IOKit \
    -o build/ipmsg-core/file-host-test
build/ipmsg-core/file-host-test

xcrun clang++ -arch arm64 -fobjc-arc -std=c++17 -mmacosx-version-min=12.0 -Wall -Wextra -Werror \
    -DLANTRANS_IPCORE_TESTING -I . -I "$stage/src" -I platform/macos/ipmsg-core \
    -include platform/macos/ipmsg-core/CoreNames.h tests/ipmsg-core/FileListenerTests.mm \
    -Wl,-ObjC build/ipmsg-core/libLanTransIPCore-test.a -framework Cocoa -framework Security \
    -framework SystemConfiguration -framework IOKit -o build/ipmsg-core/file-listener-test
build/ipmsg-core/file-listener-test

# Reuse actual original directory traversal/formatter/parser over local IPC.
xcrun clang++ -arch arm64 -fobjc-arc -std=c++17 -mmacosx-version-min=12.0 -Wall -Wextra -Werror \
    -I . -I "$stage/src" -I platform/macos/ipmsg-core \
    -include platform/macos/ipmsg-core/CoreNames.h tests/ipmsg-core/DirectoryReuseTests.mm \
    -Wl,-ObjC build/ipmsg-core/libLanTransIPCore.a -framework Cocoa -framework Security \
    -framework SystemConfiguration -framework IOKit -o build/ipmsg-core/directory-reuse-test
build/ipmsg-core/directory-reuse-test

xcrun clang++ -arch arm64 -std=c++17 -mmacosx-version-min=12.0 -Wall -Wextra -Werror \
    -I platform/macos/ipmsg-core tests/ipmsg-core/DirectoryStreamTests.cpp \
    -Wl,-ObjC build/ipmsg-core/libLanTransIPCore.a -framework Cocoa -framework Security \
    -framework SystemConfiguration -framework IOKit -o build/ipmsg-core/directory-stream-test

xcrun clang++ -arch arm64 -std=c++17 -mmacosx-version-min=12.0 -Wall -Wextra -Werror \
    -I platform/macos/ipmsg-core tests/ipmsg-core/DirectoryLargeBoundaryTests.cpp \
    -Wl,-ObjC build/ipmsg-core/libLanTransIPCore.a -framework Cocoa -framework Security \
    -framework SystemConfiguration -framework IOKit -o build/ipmsg-core/directory-large-test
build/ipmsg-core/directory-large-test
xcrun clang++ -arch arm64 -std=c++17 -mmacosx-version-min=12.0 -Wall -Wextra -Werror \
    -I platform/macos/ipmsg-core tests/ipmsg-core/DirectoryR4MetadataTests.cpp \
    -Wl,-ObjC build/ipmsg-core/libLanTransIPCore.a -framework Cocoa -framework Security \
    -framework SystemConfiguration -framework IOKit -o build/ipmsg-core/directory-r4-metadata-test
build/ipmsg-core/directory-r4-metadata-test
build/ipmsg-core/directory-stream-test

xcrun clang++ -arch arm64 -std=c++17 -mmacosx-version-min=12.0 -Wall -Wextra -Werror \
    -I platform/macos/ipmsg-core tests/ipmsg-core/DirectorySinkTests.cpp \
    -Wl,-ObjC build/ipmsg-core/libLanTransIPCore.a -framework Cocoa -framework Security \
    -framework SystemConfiguration -framework IOKit -o build/ipmsg-core/directory-sink-test
build/ipmsg-core/directory-sink-test

xcrun clang++ -arch arm64 -std=c++17 -mmacosx-version-min=12.0 -Wall -Wextra -Werror \
    -DLANTRANS_IPCORE_TESTING -I platform/macos/ipmsg-core tests/ipmsg-core/DirectoryProducerTests.cpp \
    -Wl,-ObjC build/ipmsg-core/libLanTransIPCore-test.a -framework Cocoa -framework Security \
    -framework SystemConfiguration -framework IOKit -o build/ipmsg-core/directory-producer-test
build/ipmsg-core/directory-producer-test

# Both captures are actual original producers; Python verifies full tree hashes.
python3 tests/protocol/verify_directory_stream.py windows tests/protocol/windows-directory-stream-reference.txt
python3 tests/protocol/verify_directory_stream.py mac tests/protocol/macos-directory-stream-reference.txt

# Real Windows production encoder fixtures (PR125), not a Python mirror.
xcrun clang++ -arch arm64 -std=c++17 -mmacosx-version-min=12.0 -Wall -Wextra -Werror \
    -DLANTRANS_IPCORE_TESTING -I . tests/ipmsg-core/WindowsRequestTests.cpp \
    build/ipmsg-core/libLanTransIPCore-test.a -framework Cocoa -framework Security \
    -framework SystemConfiguration -framework IOKit -o build/ipmsg-core/windows-request-test
build/ipmsg-core/windows-request-test

#!/bin/bash
# Offline developer comparison only: no application startup or network APIs.
set -euo pipefail
repo_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$repo_root"
output="$repo_root/build/task13c"
products="$repo_root/build/task13b/DerivedData/Build/Products/Debug"
objects="$repo_root/build/task13b/DerivedData/Build/Intermediates.noindex/IPMessenger.build/Debug/IPMessenger.build/Objects-normal/arm64"
mkdir -p "$output"
# Refresh original objects before linking: never test a stale source snapshot.
bash tools/build-ipmessenger-baseline.sh > "$output/baseline-build.log" 2>&1
python3 tests/upstream-macos/prepare_offline_fixtures.py "$output/fixtures.json"
object_files=()
for object in "$objects"/*.o; do
    [[ "$(basename "$object")" == main.o ]] || object_files+=("$object")
done
xcrun clang -arch arm64 -fobjc-arc -I upstream/ipmessenger-macos/src \
    tests/upstream-macos/OfflineCompatibility.m "${object_files[@]}" \
    -framework Cocoa -framework Security -framework SystemConfiguration \
    -F "$products" -framework Sparkle -Wl,-rpath,"$products" -o "$output/offline-compatibility"
"$output/offline-compatibility" "$output/fixtures.json"

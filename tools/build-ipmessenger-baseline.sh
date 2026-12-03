#!/bin/bash
# Developer-only upstream baseline; not a LanTrans release build.
set -euo pipefail
repo_root="$(cd "$(dirname "$0")/.." && pwd)"
output="$repo_root/build/task13b"
mkdir -p "$output/source" "$output/packages"
ditto "$repo_root/upstream/ipmessenger-macos" "$output/source"
lock="$repo_root/docs/references/ipmessenger-macos-Package.resolved"
if [[ -f "$lock" ]]; then
    mkdir -p "$output/source/IPMessenger.xcodeproj/project.xcworkspace/xcshareddata/swiftpm"
    cp "$lock" "$output/source/IPMessenger.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved"
fi
# Optional official archive already downloaded by the developer. SwiftPM still
# checks the manifest checksum when extracting it from its normal cache.
if [[ -n "${LANTRANS_SPARKLE_ARCHIVE:-}" ]]; then
    expected="4c2e48a3e50ebcc2c88a58a4c7264a1a99c3c31857ce754357afb9cdb323022a"
    actual="$(shasum -a 256 "$LANTRANS_SPARKLE_ARCHIVE" | awk '{print $1}')"
    [[ "$actual" == "$expected" ]] || { echo "Sparkle archive checksum mismatch" >&2; exit 1; }
    cache="$HOME/Library/Caches/org.swift.swiftpm/artifacts"
    mkdir -p "$cache"
    cp "$LANTRANS_SPARKLE_ARCHIVE" "$cache/https___github_com_sparkle_project_Sparkle_releases_download_2_10_1_Sparkle_for_Swift_Package_Manager_zip"
fi
xcodebuild -version
xcodebuild -checkFirstLaunchStatus
xcodebuild -project "$output/source/IPMessenger.xcodeproj" \
    -scheme IPMessenger -configuration Debug -destination 'platform=macOS,arch=arm64' \
    -derivedDataPath "$output/DerivedData" -clonedSourcePackagesDirPath "$output/packages" \
    -onlyUsePackageVersionsFromResolvedFile \
    MACOSX_DEPLOYMENT_TARGET=12.0 CODE_SIGNING_ALLOWED=NO build

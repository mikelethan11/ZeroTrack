#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
xcodebuild -version
mkdir -p build
xcrun swiftc -swift-version 5 iOS/ZeroTrack/Session.swift Tests/main.swift -o build/session-tests
build/session-tests build/fixture.jsonl
python3 scripts/check-session.py build/fixture.jsonl
status=0
python3 scripts/check-session.py build/fixture.jsonl.partial || status=$?
test "$status" = 1
xcodebuild -project iOS/ZeroTrack.xcodeproj -target ZeroTrack -configuration Release \
  -sdk iphoneos ARCHS=arm64 CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
  CONFIGURATION_BUILD_DIR="$PWD/build/Payload" CURRENT_PROJECT_VERSION="${GITHUB_RUN_NUMBER:-1}" \
  -quiet build
cd build
app=Payload/ZeroTrack.app
plutil -lint "$app/Info.plist"
test "$(plutil -extract CFBundleSupportedPlatforms.0 raw -o - "$app/Info.plist")" = iPhoneOS
test -x "$app/ZeroTrack"
lipo "$app/ZeroTrack" -verify_arch arm64
test -e "$app/Assets.car"
test ! -f "$app/embedded.mobileprovision"
zip -q -r -X ZeroTrack.ipa "$app"
unzip -tq ZeroTrack.ipa
shasum -a 256 ZeroTrack.ipa | tee SHA256.txt
cp ../docs/windows-install.md .

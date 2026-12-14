#!/bin/bash
# Validate launch only. Simulator motion cannot prove continuous device capture.
set -euo pipefail
cd "$(dirname "$0")/.."
device="$(xcrun simctl list devices available -j | python3 -c '
import json, sys
phones = [(int(runtime.split("iOS-")[1].split("-")[0]), d)
          for runtime, devices in json.load(sys.stdin)["devices"].items()
          if ".iOS-" in runtime for d in devices if d["name"].startswith("iPhone")]
supported = [(major, d) for major, d in phones if 17 <= major <= 18]
if not supported:
    supported = [(major, d) for major, d in phones if major >= 17]
if not supported:
    sys.exit("No iPhone simulator runtime for iOS 17+")
print(max(supported, key=lambda pair: (pair[1]["name"]=="iPhone 16 Pro", pair[0]))[1]["udid"])
')"
xcrun simctl bootstatus "$device" -b
trap 'xcrun simctl shutdown "$device" || true' EXIT
xcodebuild -project iOS/ZeroTrack.xcodeproj -target ZeroTrack -configuration Debug \
  -sdk iphonesimulator ARCHS="$(uname -m)" CODE_SIGNING_ALLOWED=NO \
  SWIFT_ACTIVE_COMPILATION_CONDITIONS=SCREENSHOTS CONFIGURATION_BUILD_DIR="$PWD/build/Simulator" -quiet build
app="$PWD/build/Simulator/ZeroTrack.app"
bundle="$(plutil -extract CFBundleIdentifier raw -o - "$app/Info.plist")"
xcrun simctl install "$device" "$app"
mkdir -p build/Screens
for screen in Home Setup Recording Pocket Sessions Review; do
    launch="$(xcrun simctl launch "$device" "$bundle" "preview-$screen")"
    echo "$screen $launch"
    pid="${launch##* }"
    sleep 5
    kill -0 "$pid"
    xcrun simctl io "$device" screenshot "build/Screens/$screen.png"
    xcrun simctl terminate "$device" "$bundle"
done

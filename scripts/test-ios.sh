#!/bin/bash
set -euo pipefail

# Choose an installed iPhone without tying CI to a particular model or OS release.
device=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
for runtime, devices in json.load(sys.stdin)["devices"].items():
    if ".iOS-" not in runtime:
        continue
    for device in devices:
        if device["name"].startswith("iPhone"):
            print(device["udid"])
            sys.exit(0)
sys.exit("Install an iPhone simulator in Xcode.")
')
xcodebuild test -project KezarKeyboard.xcodeproj -scheme KezarKeyboard \
    -destination "platform=iOS Simulator,id=$device" CODE_SIGNING_ALLOWED=NO

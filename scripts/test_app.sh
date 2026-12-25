#!/usr/bin/env bash
# macOS + Xcode: Release build check, then UI smoke tests on the first available iPhone simulator.
set -euo pipefail
cd "$(dirname "$0")/../ios"
UDID=$(xcrun simctl list devices available -j | python3 -c '
import json,sys
d=json.load(sys.stdin)["devices"]
print(next(x["udid"] for k in sorted(d,reverse=True) if "iOS" in k for x in d[k] if x["name"].startswith("iPhone")))')
xcodebuild -project NEARLY.xcodeproj -scheme NEARLY -configuration Release \
  -destination "generic/platform=iOS Simulator" CODE_SIGNING_ALLOWED=NO -quiet build
xcodebuild -project NEARLY.xcodeproj -scheme NEARLY -destination "id=$UDID" CODE_SIGNING_ALLOWED=NO test

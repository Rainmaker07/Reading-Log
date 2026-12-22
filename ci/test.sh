#!/bin/bash
# Usage: ci/test.sh <test target>
set -uo pipefail
target="$1"
device=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
phones = [(rt, d) for rt, ds in json.load(sys.stdin)["devices"].items() if "iOS-26" in rt for d in ds if d["name"].startswith("iPhone")]
phones.sort(key=lambda p: ("Pro" in p[1]["name"] and "Max" not in p[1]["name"], p[0]))
print(phones[-1][1]["udid"])') || { echo "::error::No iOS 26 iPhone simulator found"; exit 1; }
xcrun simctl boot "$device" || true
mkdir -p build
xcodebuild test -project ReadingLog.xcodeproj -scheme ReadingLog -destination "id=$device" \
  -only-testing:"$target" -derivedDataPath build/dd -resultBundlePath build/result.xcresult \
  COMPILER_INDEX_STORE_ENABLE=NO 2>&1 | tee build/log.txt | grep -E "error:|warning: .*swift|Test Case|TEST|BUILD|Executed" 
status=${PIPESTATUS[0]}
# Repeat errors as annotations so they show on the commit.
if [ "$status" -ne 0 ]; then
  grep -E "error:|Fatal error" build/log.txt | sed "s#$PWD/##" | sort -u | head -40 | while IFS= read -r line; do echo "::error::$line"; done
fi
if [ -d build/result.xcresult ]; then
  xcrun xcresulttool export attachments --path build/result.xcresult --output-path build/attachments || true
  python3 ci/name_shots.py build/attachments build/screenshots || true
fi
exit "$status"

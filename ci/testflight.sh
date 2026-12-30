#!/bin/bash
# Archives, signs and uploads to TestFlight (internal testers only).
set -euo pipefail
key="$RUNNER_TEMP/AuthKey_$ASC_KEY_ID.p8"
trap 'rm -f "$key"' EXIT
(umask 077; printf '%s\n' "$ASC_KEY_P8" > "$key")
auth=(-allowProvisioningUpdates -authenticationKeyPath "$key" -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID")
mkdir -p build
# Running the same build again needs a higher number.
number="$GITHUB_RUN_NUMBER"
[ "${GITHUB_RUN_ATTEMPT:-1}" = 1 ] || number="$number.$GITHUB_RUN_ATTEMPT"
run() {
  "$@" > build/release.txt 2>&1 || { grep -E "error:|error " build/release.txt | sort -u | head -20 | sed 's/^/::error::/'; tail -40 build/release.txt; exit 1; }
}
archive=(xcodebuild archive -project ReadingLog.xcodeproj -scheme ReadingLog -destination "generic/platform=iOS"
  -archivePath build/ReadingLog.xcarchive DEVELOPMENT_TEAM="$APPLE_TEAM_ID" CURRENT_PROJECT_VERSION="$number"
  GOOGLE_BOOKS_KEY="${GOOGLE_BOOKS_KEY:-}" "${auth[@]}")
cat > build/export.plist <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>method</key><string>app-store-connect</string>
<key>destination</key><string>upload</string>
<key>iCloudContainerEnvironment</key><string>Production</string>
<key>testFlightInternalTestingOnly</key><true/>
<key>manageAppVersionAndBuildNumber</key><false/>
<key>teamID</key><string>$APPLE_TEAM_ID</string>
</dict></plist>
P
export_=(xcodebuild -exportArchive -archivePath build/ReadingLog.xcarchive -exportOptionsPlist build/export.plist -exportPath build/export "${auth[@]}")
# Reading together needs iCloud set up for the app. Until it is, the app is sent
# without it rather than not at all.
# The project always signs with this file, so iCloud is added by changing what is in it.
entitlements=App/ReadingLog.entitlements
cp "$entitlements" build/plain.entitlements
cp ci/Together.entitlements "$entitlements"
# An app that says it has iCloud but was signed without it crashes, so look at what was signed.
has_icloud() {
  codesign -d --entitlements - build/ReadingLog.xcarchive/Products/Applications/ReadingLog.app 2>/dev/null \
    | grep -q iCloud.com.rainmaker07.readinglog || { echo "error: the app was signed without iCloud" > build/release.txt; false; }
}
if "${archive[@]}" TOGETHER=YES > build/release.txt 2>&1 && has_icloud && "${export_[@]}" > build/release.txt 2>&1; then
  echo "::notice::Build $number uploaded to TestFlight, with reading together (iCloud signing checked)"
else
  grep -E "error:|error " build/release.txt | sort -u | head -8 | sed 's/^/::warning::With iCloud: /'
  rm -rf build/ReadingLog.xcarchive build/export
  cp build/plain.entitlements "$entitlements"
  run "${archive[@]}"
  run "${export_[@]}"
  echo "::warning::Build $number uploaded to TestFlight WITHOUT reading together. Set up iCloud for the app, then run again."
fi
[ -n "${GOOGLE_BOOKS_KEY:-}" ] || echo "::warning::No GOOGLE_BOOKS_KEY secret, so this build cannot search Google Books."

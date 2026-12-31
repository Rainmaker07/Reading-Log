#!/bin/bash
# Archives, signs and uploads to TestFlight (internal testers only).
set -euo pipefail
key="$RUNNER_TEMP/AuthKey_$ASC_KEY_ID.p8"
trap 'rm -f "$key"' EXIT
(umask 077; printf '%s\n' "$ASC_KEY_P8" > "$key")
auth=(-allowProvisioningUpdates -authenticationKeyPath "$key" -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID")
mkdir -p build
# Makes room for the certificate this run is about to create.
python3 ci/revoke_certificates.py "$key"
# Running the same build again needs a higher number.
number="$GITHUB_RUN_NUMBER"
[ "${GITHUB_RUN_ATTEMPT:-1}" = 1 ] || number="$number.$GITHUB_RUN_ATTEMPT"
run() {
  "$@" > build/release.txt 2>&1 || { grep -E "error:|error " build/release.txt | sort -u | head -20 | sed 's/^/::error::/'; tail -40 build/release.txt; exit 1; }
}
archive=(xcodebuild archive -project ReadingLog.xcodeproj -scheme ReadingLog -destination "generic/platform=iOS"
  -archivePath build/ReadingLog.xcarchive DEVELOPMENT_TEAM="$APPLE_TEAM_ID" CURRENT_PROJECT_VERSION="$number"
  GOOGLE_BOOKS_KEY="${GOOGLE_BOOKS_KEY:-}" FIREBASE_PROJECT_ID="${FIREBASE_PROJECT_ID:-}"
  FIREBASE_API_KEY="${FIREBASE_API_KEY:-}" PUSH_URL="${PUSH_URL:-}" "${auth[@]}")
cat > build/export.plist <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>method</key><string>app-store-connect</string>
<key>destination</key><string>upload</string>
<key>testFlightInternalTestingOnly</key><true/>
<key>manageAppVersionAndBuildNumber</key><false/>
<key>teamID</key><string>$APPLE_TEAM_ID</string>
</dict></plist>
P
export_=(xcodebuild -exportArchive -archivePath build/ReadingLog.xcarchive -exportOptionsPlist build/export.plist -exportPath build/export "${auth[@]}")
run "${archive[@]}"
run "${export_[@]}"
echo "::notice::Build $number uploaded to TestFlight"
[ -n "${FIREBASE_PROJECT_ID:-}" ] && [ -n "${FIREBASE_API_KEY:-}" ] ||
  echo "::warning::No FIREBASE_PROJECT_ID or FIREBASE_API_KEY secret, so Together is switched off in this build."
[ -n "${PUSH_URL:-}" ] || echo "::warning::No PUSH_URL secret, so this build sends no notifications."
[ -n "${GOOGLE_BOOKS_KEY:-}" ] || echo "::warning::No GOOGLE_BOOKS_KEY secret, so this build cannot search Google Books."

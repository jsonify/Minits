#!/bin/bash
# Archive a Release build of the iPhone app and upload it to App Store Connect for TestFlight.
#
#   Tools/testflight.sh            build, archive and upload
#   Tools/testflight.sh --no-upload  build and archive only (to check signing without uploading)
#
# Needs: Config/Local.xcconfig with your DEVELOPMENT_TEAM and PRODUCT_BUNDLE_IDENTIFIER,
# your Apple ID added in Xcode › Settings › Accounts, and an app record for that bundle ID
# in App Store Connect (My Apps › + › New App). The build number is the current time
# (yyyymmddHHMM), so every upload is newer than the last.
set -euo pipefail

cd "$(dirname "$0")/.."

UPLOAD=1
[[ "${1:-}" == "--no-upload" ]] && UPLOAD=0

LOCAL=Config/Local.xcconfig
if [[ ! -f "$LOCAL" ]]; then
  echo "Missing $LOCAL. Copy Config/Local.xcconfig.example and fill in your team and bundle ID." >&2
  exit 1
fi
TEAM=$(sed -n 's/^[[:space:]]*DEVELOPMENT_TEAM[[:space:]]*=[[:space:]]*\([A-Z0-9]*\).*/\1/p' "$LOCAL" | tail -1)
if [[ -z "$TEAM" ]]; then
  echo "Set DEVELOPMENT_TEAM in $LOCAL." >&2
  exit 1
fi

BUILD_NUMBER=$(date +%Y%m%d%H%M)
OUT=build/testflight/$BUILD_NUMBER
ARCHIVE=$OUT/Minits.xcarchive
mkdir -p "$OUT"

command -v xcodegen >/dev/null && xcodegen --quiet

echo "Archiving build $BUILD_NUMBER for team $TEAM…"
xcodebuild archive \
  -project Minits.xcodeproj \
  -scheme Minits \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath "$ARCHIVE" \
  -allowProvisioningUpdates \
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
  | grep -E "error:|warning: .*(sign|provision)|ARCHIVE (SUCCEEDED|FAILED)" || true

if [[ ! -d "$ARCHIVE" ]]; then
  echo "Archive failed. Run without the grep to see the full log." >&2
  exit 1
fi

if [[ $UPLOAD -eq 0 ]]; then
  echo "Archived to $ARCHIVE (not uploaded)."
  exit 0
fi

cat > "$OUT/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>app-store-connect</string>
  <key>destination</key><string>upload</string>
  <key>teamID</key><string>$TEAM</string>
  <key>signingStyle</key><string>automatic</string>
  <key>manageAppVersionAndBuildNumber</key><false/>
</dict>
</plist>
PLIST

echo "Uploading build $BUILD_NUMBER to App Store Connect…"
xcodebuild -exportArchive \
  -archivePath "$ARCHIVE" \
  -exportOptionsPlist "$OUT/ExportOptions.plist" \
  -exportPath "$OUT/export" \
  -allowProvisioningUpdates

echo "Uploaded build $BUILD_NUMBER. It shows in TestFlight after App Store Connect finishes processing (usually 10 to 15 minutes)."

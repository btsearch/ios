#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

bundle_id=${1:-}
output=build/unsigned
archive=$output/towerbird.xcarchive
app=$output/Payload/towerbird.app

rm -rf "$output"

settings=(CODE_SIGNING_ALLOWED=NO)
if [ -n "$bundle_id" ]; then
  settings+=("PRODUCT_BUNDLE_IDENTIFIER=$bundle_id")
fi

xcodebuild archive \
  -project towerbird.xcodeproj \
  -scheme towerbird \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath "$archive" \
  "${settings[@]}"

mkdir -p "$output/Payload"
cp -R "$archive/Products/Applications/towerbird.app" "$app"

if codesign -dv "$app" 2>/dev/null; then
  echo "towerbird.app came out signed, so it wasn't packaged" >&2
  exit 1
fi
if [ -e "$app/embedded.mobileprovision" ]; then
  echo "towerbird.app contains a provisioning profile, so it wasn't packaged" >&2
  exit 1
fi

(cd "$output" && zip -qry towerbird-unsigned.ipa Payload)
echo "$output/towerbird-unsigned.ipa"

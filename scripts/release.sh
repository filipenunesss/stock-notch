#!/bin/zsh
# Builds the .dmg for the current version and, with --publish, creates the GitHub Release with it attached.
# Usage: scripts/release.sh [--publish]
set -euo pipefail
ROOT=${0:A:h:h}
cd "$ROOT"

VERSION=$(sed -nE 's/.*MARKETING_VERSION = ([^;]+);.*/\1/p' StockNotch.xcodeproj/project.pbxproj | head -1)
NAME=$(sed -nE 's/.*"releaseName", default: "([^"]+)".*/\1/p' StockNotch/models/Constants.swift)

# Ad-hoc signature: a local certificate only means something on this machine.
SIGN_IDENTITY=- ./scripts/build.sh

APP="build/Build/Products/Release/Stock Notch.app"
STAGE=build/dmg
DMG="build/StockNotch-$VERSION.dmg"
rm -rf "$STAGE" "$DMG"
mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname "Stock Notch" -srcfolder "$STAGE" -format UDZO -quiet "$DMG"
rm -rf "$STAGE"
echo "DMG: $ROOT/$DMG ($(du -h "$DMG" | cut -f1))"

if [[ ${1:-} == --publish ]]; then
  gh release create "v$VERSION" "$DMG" --title "$VERSION $NAME" --notes "$(cat <<NOTES
Open the .dmg and drag Stock Notch to Applications.

The app is not notarized by Apple. The first time you open it, macOS blocks it: go to System Settings > Privacy & Security and click "Open Anyway".

Requires macOS 26 or later.
NOTES
)"
fi

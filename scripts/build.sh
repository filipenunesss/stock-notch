#!/bin/zsh
# Release build. Signs with the "Notch Local" certificate when it exists (macOS permissions survive between builds), otherwise ad-hoc.
# Usage: scripts/build.sh [--install | --snapshot]
set -euo pipefail
ROOT=${0:A:h:h}
cd "$ROOT"

[[ -f mediaremote-adapter/MediaRemoteAdapter.framework/MediaRemoteAdapter ]] || ./scripts/build-mediaremote-adapter.sh

if [[ -z ${SIGN_IDENTITY:-} ]] && security find-identity -p codesigning 2>/dev/null | grep -q '"Notch Local"'; then
  SIGN_IDENTITY="Notch Local"
fi

mkdir -p build
xcodebuild -project StockNotch.xcodeproj -scheme StockNotch -configuration Release \
  -derivedDataPath build \
  CODE_SIGN_IDENTITY=${SIGN_IDENTITY:--} CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM=${DEVELOPMENT_TEAM:-} \
  CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO OTHER_CODE_SIGN_FLAGS=--timestamp=none \
  build > build/last-build.log 2>&1 || true
grep -E "error:|BUILD (SUCCEEDED|FAILED)" build/last-build.log || true
grep -q "BUILD SUCCEEDED" build/last-build.log || { echo "Build failed, nothing was installed"; exit 1; }

APP="build/Build/Products/Release/Stock Notch.app"
[[ -d "$APP" ]] || { echo "Build failed"; exit 1; }
codesign --verify --deep --strict "$APP"
echo "App: $ROOT/$APP ($(du -sh "$APP" | cut -f1))"

if [[ ${1:-} == --install ]]; then
  pkill -x "Stock Notch" 2>/dev/null || true
  rm -rf "/Applications/Stock Notch.app"
  cp -R "$APP" /Applications/
  # Leave a single copy on the Mac, so Spotlight and Launchpad list only the installed app.
  rm -rf "$APP"
  open "/Applications/Stock Notch.app"
  echo "Installed to /Applications"
fi

if [[ ${1:-} == --snapshot ]]; then
  rm -rf ~/Downloads/StockNotchSnapshots
  pkill -x "Stock Notch" 2>/dev/null || true
  sleep 1
  open -a "/Applications/Stock Notch.app" --args --snapshot
  for _ in {1..45}; do [[ -f ~/Downloads/StockNotchSnapshots/setup.png ]] && break; sleep 1; done
  ls ~/Downloads/StockNotchSnapshots
fi

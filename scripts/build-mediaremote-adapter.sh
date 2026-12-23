#!/bin/zsh
# Builds MediaRemoteAdapter from the source in Vendor/ (no third-party binaries in the repository).
set -euo pipefail

ROOT=${0:A:h:h}
SRC=$ROOT/Vendor/mediaremote-adapter
OUT=$ROOT/mediaremote-adapter
FW=$OUT/MediaRemoteAdapter.framework
ARCHS=(-arch arm64 -arch x86_64)
MIN=-mmacosx-version-min=14.0

rm -rf "$FW" "$OUT/MediaRemoteAdapterTestClient"
mkdir -p "$FW/Versions/A/Resources" "$FW/Versions/A/Headers"

clang -dynamiclib $ARCHS $MIN -O2 -fobjc-arc -fvisibility=default \
  -I"$SRC/include" -I"$SRC/src" \
  "$SRC"/src/adapter/*.m "$SRC"/src/private/*.m "$SRC"/src/utility/*.m \
  -framework Foundation -framework AppKit -framework UniformTypeIdentifiers \
  -install_name @rpath/MediaRemoteAdapter.framework/Versions/A/MediaRemoteAdapter \
  -o "$FW/Versions/A/MediaRemoteAdapter"

cp "$SRC/include/MediaRemoteAdapter.h" "$FW/Versions/A/Headers/"
cat > "$FW/Versions/A/Resources/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key><string>MediaRemoteAdapter</string>
  <key>CFBundleIdentifier</key><string>com.vandenbe.MediaRemoteAdapter</string>
  <key>CFBundleName</key><string>MediaRemoteAdapter</string>
  <key>CFBundlePackageType</key><string>FMWK</string>
  <key>CFBundleShortVersionString</key><string>0.1</string>
  <key>CFBundleVersion</key><string>0.1.0</string>
</dict>
</plist>
PLIST
ln -sfh A "$FW/Versions/Current"
ln -sfh Versions/Current/MediaRemoteAdapter "$FW/MediaRemoteAdapter"
ln -sfh Versions/Current/Resources "$FW/Resources"
ln -sfh Versions/Current/Headers "$FW/Headers"
codesign --force --sign - "$FW"

clang $ARCHS $MIN -O2 -fobjc-arc -I"$SRC/src/test" \
  "$SRC/src/test/main.m" "$SRC/src/test/NowPlayingTest.m" \
  -framework Foundation -framework MediaPlayer \
  -o "$OUT/MediaRemoteAdapterTestClient"
codesign --force --sign - "$OUT/MediaRemoteAdapterTestClient"

cp "$SRC/bin/mediaremote-adapter.pl" "$OUT/mediaremote-adapter.pl"
echo "MediaRemoteAdapter built at $OUT"

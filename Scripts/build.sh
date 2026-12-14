#!/bin/bash
# Builds Dawnroles.app, plus a zip and a DMG for release, into build/.
# Usage: Scripts/build.sh [version]     (needs Xcode or the Command Line Tools)
set -euo pipefail
cd "$(dirname "$0")/.."
version="${1:-0.1.0}"
app="build/Dawnroles.app"
rm -rf build && mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources/Engine"

echo "Compiling…"
for arch in arm64 x86_64; do
  swiftc -O -target "$arch-apple-macos14.0" App/Sources/*.swift -o "build/Dawnroles-$arch"
done
lipo -create build/Dawnroles-arm64 build/Dawnroles-x86_64 -output "$app/Contents/MacOS/Dawnroles"
rm build/Dawnroles-arm64 build/Dawnroles-x86_64

echo "Icon…"
swiftc -O Scripts/make_icon.swift -o build/make_icon
build/make_icon build/AppIcon.iconset
iconutil -c icns build/AppIcon.iconset -o "$app/Contents/Resources/AppIcon.icns"
cp build/AppIcon.iconset/icon_512x512.png docs/assets/icon.png 2>/dev/null || true
rm -rf build/make_icon build/AppIcon.iconset

cp Engine/run.sh "$app/Contents/Resources/Engine/run.sh"
chmod +x "$app/Contents/Resources/Engine/run.sh"
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Dawnroles</string>
  <key>CFBundleDisplayName</key><string>Dawnroles</string>
  <key>CFBundleIdentifier</key><string>io.github.joeal64.dawnroles</string>
  <key>CFBundleExecutable</key><string>Dawnroles</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$version</string>
  <key>CFBundleVersion</key><string>$version</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
  <key>NSHumanReadableCopyright</key><string>© 2026 Joeal Joseph. MIT licence.</string>
</dict></plist>
PLIST

echo "Signing (ad-hoc; this build is not notarized)…"
codesign --force --deep --options runtime -s - "$app"

echo "Packaging…"
(cd build && ditto -c -k --keepParent Dawnroles.app "Dawnroles-$version.zip")
mkdir -p build/dmg && cp -R "$app" build/dmg/ && ln -s /Applications build/dmg/Applications
hdiutil create -quiet -volname "Dawnroles $version" -srcfolder build/dmg -ov -format UDZO "build/Dawnroles-$version.dmg"
rm -rf build/dmg
shasum -a 256 build/Dawnroles-$version.zip build/Dawnroles-$version.dmg
echo "Done: build/Dawnroles.app, build/Dawnroles-$version.zip, build/Dawnroles-$version.dmg"

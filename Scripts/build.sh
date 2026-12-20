#!/bin/bash
# Builds Scout.app, plus a zip and a DMG for release, into build/.
# Usage: Scripts/build.sh [version]     (needs Xcode or the Command Line Tools)
set -euo pipefail
cd "$(dirname "$0")/.."
version="${1:-0.3.7}"
mkdir -p build
work=$(mktemp -d "$PWD/build/scout-build.XXXXXX")
trap 'if [[ -d "$work" ]]; then /usr/bin/find "$work" -depth -delete; fi' EXIT
app="$work/Scout.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources/Engine"

cp -R Extension "$app/Contents/Resources/ScoutExtension"
mkdir -p "$app/Contents/Resources/Setup" && cp docs/assets/setup/*.mp4 "$app/Contents/Resources/Setup/"
echo "Compiling…"
for arch in arm64 x86_64; do
  swiftc -O -target "$arch-apple-macos14.0" App/Sources/*.swift -o "$work/Scout-$arch"
done
lipo -create "$work/Scout-arm64" "$work/Scout-x86_64" -output "$app/Contents/MacOS/Scout"
rm "$work/Scout-arm64" "$work/Scout-x86_64"

cp App/Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"

cp Engine/run.sh "$app/Contents/Resources/Engine/run.sh"
cp Engine/packs.json "$app/Contents/Resources/Engine/packs.json"
cp Engine/guides.json "$app/Contents/Resources/Engine/guides.json"
cp Engine/practice.json "$app/Contents/Resources/Engine/practice.json"
chmod +x "$app/Contents/Resources/Engine/run.sh"
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Scout</string>
  <key>CFBundleDisplayName</key><string>Scout</string>
  <key>CFBundleIdentifier</key><string>io.github.joeal64.scout</string>
  <key>CFBundleExecutable</key><string>Scout</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$version</string>
  <key>CFBundleVersion</key><string>$version</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><false/>
  <key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
  <key>NSHumanReadableCopyright</key><string>Free and open source. MIT licence.</string>
</dict></plist>
PLIST

echo "Signing (ad-hoc; this build is not notarized)…"
codesign --force --deep --options runtime -s - "$app"

echo "Packaging…"
codesign --verify --strict --deep "$app"
ditto -c -k --keepParent "$app" "$work/Scout-$version.zip"
mkdir -p "$work/dmg" && cp -R "$app" "$work/dmg/" && ln -s /Applications "$work/dmg/Applications"
hdiutil create -quiet -volname "Scout $version" -srcfolder "$work/dmg" -ov -format UDZO "$work/Scout-$version.dmg"
if [ -d build/Scout.app ]; then mv build/Scout.app "$work/previous.app"; fi
mv "$app" "$work/Scout-$version.zip" "$work/Scout-$version.dmg" build/
shasum -a 256 build/Scout-$version.zip build/Scout-$version.dmg

# Keep only this version's files; older ones live on the GitHub releases page.
find build -maxdepth 1 \( -name 'Scout-*.zip' -o -name 'Scout-*.dmg' -o -name 'SHA256SUMS*.txt' \) ! -name "*$version*" -delete
find build -maxdepth 1 -name 'scout-build.*' -type d -mmin +5 -exec rm -rf {} + 2>/dev/null || true

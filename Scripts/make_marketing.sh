#!/bin/bash
# Renders sharp 2x screenshots into docs/assets and an animated 30 s promo video
# (docs/assets/scout-promo.mp4 + a square cut) from Scout's real UI parts.
set -euo pipefail
cd "$(dirname "$0")/.."
t=build/marketing; rm -rf "$t"; mkdir -p "$t/frames"
icon=docs/assets/icon.png
src=$(ls App/Sources/*.swift | grep -v '/main.swift$')
swiftc -O -target arm64-apple-macos14.0 $src Scripts/Marketing/Setup.swift Scripts/Marketing/main.swift -o "$t/marketing"
# Setup clips for the website and the app's Setup page. "make_marketing.sh setup" renders only these.
"$t/marketing" setup "$t/setup" "$icon"
mkdir -p docs/assets/setup
for c in open agent extension scan; do
  ffmpeg -v error -y -framerate 24 -i "$t/setup/$c/f%04d.png" -c:v libx264 -preset slow -crf 23 -pix_fmt yuv420p -movflags +faststart "docs/assets/setup/$c.mp4"
done
if [ "${1:-}" = setup ]; then rm -rf "$t/setup"; ls -la docs/assets/setup; exit 0; fi
"$t/marketing" shots docs/assets "$icon"
"$t/marketing" video "$t/frames" "$icon"
ffmpeg -v error -y -framerate 30 -i "$t/frames/f%04d.png" -c:v libx264 -preset slow -crf 18 -pix_fmt yuv420p -movflags +faststart docs/assets/scout-promo.mp4
ffmpeg -v error -y -i docs/assets/scout-promo.mp4 -vf "crop=1080:1080:420:0" -c:v libx264 -crf 18 -pix_fmt yuv420p docs/assets/scout-promo-square.mp4
rm -rf "$t"
ls -la docs/assets

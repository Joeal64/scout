#!/bin/bash
# Renders sharp 2x screenshots into docs/assets and an animated 25 s promo video
# (docs/assets/scout-promo.mp4 + a square cut) from Scout's real UI parts.
set -euo pipefail
cd "$(dirname "$0")/.."
t=build/marketing; rm -rf "$t"; mkdir -p "$t/frames"
icon=docs/assets/icon.png
src=$(ls App/Sources/*.swift | grep -v '/main.swift$')
swiftc -O -target arm64-apple-macos14.0 $src Scripts/Marketing/main.swift -o "$t/marketing"
"$t/marketing" shots docs/assets "$icon"
"$t/marketing" video "$t/frames" "$icon"
ffmpeg -v error -y -framerate 30 -i "$t/frames/f%04d.png" -c:v libx264 -preset slow -crf 18 -pix_fmt yuv420p -movflags +faststart docs/assets/scout-promo.mp4
ffmpeg -v error -y -i docs/assets/scout-promo.mp4 -vf "crop=1080:1080:420:0" -c:v libx264 -crf 18 -pix_fmt yuv420p docs/assets/scout-promo-square.mp4
rm -rf "$t"
ls -la docs/assets

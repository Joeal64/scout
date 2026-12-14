#!/bin/bash
# Builds docs/assets/scout-promo.mp4 (about 30 s, 1080p) and a square version for Instagram,
# from title cards and the app screenshots in docs/assets. Needs ffmpeg.
set -euo pipefail
cd "$(dirname "$0")/.."
t=build/promo; rm -rf "$t"; mkdir -p "$t"
swiftc -O Scripts/make_card.swift -o "$t/card"
A=docs/assets
"$t/card" $A/icon.png "Scout" "Fresh job openings every morning" "$t/01.png"
"$t/card" - "Stop refreshing job boards" "Scout checks them for you, once a day" "$t/02.png"
"$t/card" - "Only what's new" "with links, sources and your deadlines" "$t/04.png"
"$t/card" - "Private by default" "local tracking · optional AI · open source" "$t/06.png"
"$t/card" $A/icon.png "Download Scout, free" "joeal64.github.io/scout" "$t/08.png"
# Screenshots centred on the navy background
for pair in "today:03" "summary:05" "applications:07"; do
  ffmpeg -v error -y -f lavfi -i "color=c=0x16222f:s=1920x1080" -i "$A/${pair%%:*}.png" \
    -filter_complex "[1]scale=-1:900[s];[0][s]overlay=(W-w)/2:(H-h)/2" -frames:v 1 "$t/${pair##*:}.png"
done
# Each slide 3.5 s with a slow zoom, then cross-fades
n=0; inputs=(); for f in "$t"/0*.png; do inputs+=(-i "$f"); n=$((n+1)); done
fc=""; for i in $(seq 0 $((n-1))); do fc+="[$i]scale=1920:1080,zoompan=z='min(zoom+0.0006,1.05)':d=105:s=1920x1080:fps=30,setsar=1[v$i];"; done
prev="v0"; off=3.0
for i in $(seq 1 $((n-1))); do fc+="[$prev][v$i]xfade=transition=fade:duration=0.5:offset=$off[x$i];"; prev="x$i"; off=$(echo "$off + 3.0" | bc); done
ffmpeg -v error -y "${inputs[@]}" -filter_complex "${fc%;}" -map "[$prev]" -c:v libx264 -pix_fmt yuv420p -movflags +faststart "$A/scout-promo.mp4"
ffmpeg -v error -y -i "$A/scout-promo.mp4" -vf "scale=1080:-2,pad=1080:1080:(ow-iw)/2:(oh-ih)/2:color=0x16222f" -c:v libx264 -pix_fmt yuv420p "$A/scout-promo-square.mp4"
rm -rf "$t"
ls -la "$A"/scout-promo*.mp4

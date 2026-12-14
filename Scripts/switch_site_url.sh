#!/bin/bash
# Points the app, README and site at the new website address once it's live.
# Usage: Scripts/switch_site_url.sh https://usescout.pages.dev
set -euo pipefail
cd "$(dirname "$0")/.."
new="${1%/}"
curl -fsS -o /dev/null "$new/" || { echo "$new isn't reachable yet" >&2; exit 1; }
files=(README.md App/Sources/Updater.swift App/Sources/Dashboard.swift App/Sources/Feedback.swift docs/launch/LAUNCH_POSTS.md)
sed -i '' "s#https://joeal64.github.io/scout#$new#g" "${files[@]}"
grep -rn "$new" "${files[@]}" | cut -c1-120

#!/bin/bash
# Refreshes docs/assets/{today,history,settings,summary,onboarding}.png from build/Scout.app,
# using a throwaway demo data folder filled by a real scan of public job boards (no personal data).
set -euo pipefail
cd "$(dirname "$0")/.."
B=build/Scout.app/Contents/MacOS/Scout
D=$(mktemp -d /tmp/scout-demo.XXXX); day=$(date +%F)
cat > "$D/config.json" <<JSON
{"version":1,"profile":{"looking_for":"Graduate software and AI roles","level":"graduate","available_from":"September 2027"},
 "locations":["Dublin","Ireland","London","United Kingdom","Amsterdam","Berlin"],"remote_ok":true,"max_years_experience":2,
 "sources":{"arbeitnow":true,"remotive":false,"companies":[{"name":"Stripe","ats":"greenhouse","id":"stripe"},{"name":"Palantir","ats":"lever","id":"palantir"},{"name":"Databricks","ats":"greenhouse","id":"databricks"}]},
 "schedule":{"enabled":false,"earliest_hour":7},"ai":{"mode":"none","quick_review":true},
 "deadlines":[{"company":"Example Co","what":"Online coding assessment (example)","due":"$(date -v+2d +%F)","url":""},
              {"company":"Example Bank","what":"Graduate programme closes (example)","due":"$(date -v+8d +%F)","url":""}]}
JSON
"$B" --scan --data "$D" --date "$day"
touch "$D/runs/$day/.done"; echo done > "$D/runs/$day/status"
for d in $(date -v-1d +%F) $(date -v-2d +%F) $(date -v-3d +%F); do mkdir -p "$D/runs/$d"
  echo "{\"date\":\"$d\",\"headline\":\"Example earlier run\",\"roles\":[],\"deadlines\":[],\"errors\":[]}" > "$D/runs/$d/SUMMARY.json"; done
swiftc -O Scripts/winid.swift -o "$D/winid"
shot() { SCOUT_DATA="$D" "$B" --no-onboarding "$@" & pid=$!; sleep 6
  id=$("$D/winid" $pid | head -1); screencapture -x -o -l "$id" "docs/assets/$name.png"; kill $pid; sleep 1; }
name=today shot --page today; name=history shot --page history; name=settings shot --page settings
name=summary shot --summary; name=onboarding shot --onboarding
rm -rf "$D"; ls docs/assets

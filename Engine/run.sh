#!/bin/bash
# Daily Scout run (built-in mode), started by the app:
# The engine owns collection, optional review and saving the report.
# State files in runs/<date>/: .active (while running), .done (after success or
# partial coverage), status (current phase), errors, run.log.
set -u
bin="$1"; data="$2"; day="$3"
case "$day" in [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) ;; *) echo "bad date: $day" >&2; exit 2;; esac
run="$data/runs/$day"
mkdir -p "$run" || exit 1
[ -e "$run/.done" ] && [ "${4:-daily}" != manual ] && exit 0
mkdir "$run/.active" 2>/dev/null || { echo "a run is already active" >&2; exit 0; }
trap 'rmdir "$run/.active" 2>/dev/null' EXIT
rm -f "$run/errors"
exec >>"$run/run.log" 2>&1
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
say() { echo "$1" > "$run/status.tmp" && mv "$run/status.tmp" "$run/status"; echo "$(date +%T) $1"; }
errors=""

say "scanning"
"$bin" --scan --data "$data" --date "$day"
rc=$?
[ $rc -ne 0 ] && errors="$errors scan finished with problems (exit $rc);"

if [ -n "$errors" ]; then echo "$errors" > "$run/errors"; fi
if [ $rc -eq 2 ]; then say "done with errors"; exit 1; fi
touch "$run/.done"
[ -n "$errors" ] && say "done with errors" || say "done"

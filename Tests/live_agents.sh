#!/bin/bash
# Opt-in. Real Claude Code and Codex, real public job boards, throwaway Scout data. Uses a little of each plan.
set -eu
cd "$(dirname "$0")/.."
mkdir -p build/Engine && cp Engine/run.sh Engine/packs.json build/Engine/
sources=()
for f in App/Sources/*.swift; do [[ "$f" == App/Sources/main.swift ]] || sources+=("$f"); done
swiftc -target "$(uname -m)-apple-macos14.0" App/Sources/*.swift -o build/scout-dev 2>/dev/null
swiftc -target "$(uname -m)-apple-macos14.0" "${sources[@]}" Tests/Live/main.swift -o build/scout-live 2>&1 | grep error: || true
data="$(mktemp -d)"; trap 'rm -rf "$data"' EXIT
SCOUT_DATA="$data" build/scout-live

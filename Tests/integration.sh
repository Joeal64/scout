#!/bin/bash
# Opt-in live integration. Only public company boards, no accounts.
set -eu
cd "$(dirname "$0")/.."
mkdir -p build/Engine
cp Engine/run.sh Engine/packs.json build/Engine/
sources=()
for f in App/Sources/*.swift; do
  if [[ "$f" != App/Sources/main.swift ]]; then sources+=("$f"); fi
done
swiftc -target "$(uname -m)-apple-macos14.0" "${sources[@]}" Tests/Integration/main.swift -o build/scout-integration
build/scout-integration

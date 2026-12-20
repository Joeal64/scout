#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
node Tests/autofill.cjs
mkdir -p build
sources=()
for f in App/Sources/*.swift; do
  if [[ "$f" != App/Sources/main.swift ]]; then sources+=("$f"); fi
done
swiftc -target "$(uname -m)-apple-macos14.0" "${sources[@]}" Tests/People.swift Tests/main.swift -o build/scout-tests
SCOUT_DATA="$(mktemp -d)" build/scout-tests
swiftc -D SCOUT_TEST -target "$(uname -m)-apple-macos14.0" App/Sources/*.swift -o build/scout-test-engine
python3 Tests/review.py build/scout-test-engine

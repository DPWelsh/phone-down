#!/usr/bin/env bash
# Render the window (watching, on your phone, paused) and the banner to PNGs in dist/screens/.
set -euo pipefail
HERE="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$HERE/dist/screens"
SRC=$(ls "$HERE"/Sources/*.swift | grep -v '/App.swift$')
swiftc -swift-version 5 -parse-as-library -O -target arm64-apple-macos14.0 $SRC "$HERE/tools/render-screens.swift" -o "$HERE/dist/render-screens"
"$HERE/dist/render-screens" "$HERE" "$HERE/dist/screens"

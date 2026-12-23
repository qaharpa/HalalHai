#!/bin/sh
# Run this after changing the halal rules in HalalLens/Core. It needs a Swift compiler.
#   sh web/tools/export-rules.sh
set -e
cd "$(dirname "$0")/../.."
work=$(mktemp -d)
for f in HalalLens/Core/*.swift; do sed 's/private //' "$f" > "$work/$(basename "$f")"; done
cp web/tools/export.swift "$work/main.swift"
"${SWIFTC:-swiftc}" "$work"/*.swift -o "$work/export"
"$work/export" web/src/rules.json "$@"
rm -rf "$work"

#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
app="dist/Barbodak’s Migration Tool.app"
# Homebrew runs its own build sandbox. SwiftPM's nested sandbox isn't supported there.
swift build -c release --product BarbodakMigrationTool "$@"
bin="$(swift build -c release --show-bin-path "$@")"
mkdir -p "$app/Contents/MacOS"
cp Packaging/Info.plist "$app/Contents/"
install -m 755 "$bin/BarbodakMigrationTool" "$app/Contents/MacOS/BarbodakMigrationTool"
/usr/bin/strip -x "$app/Contents/MacOS/BarbodakMigrationTool"
codesign --force --sign - --options runtime --entitlements Packaging/BarbodakMigrationTool.entitlements "$app"
codesign --verify --strict "$app"

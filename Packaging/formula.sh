#!/bin/sh
# Build the release once so Homebrew installs never need to compile Swift.
set -eu
cd "$(dirname "$0")/.."
repo=$1
mkdir -p dist/Formula
version=$(plutil -extract CFBundleShortVersionString raw Packaging/Info.plist)
archive="dist/barbodak-migration-tool-$version-universal.tar.gz"
case "$repo" in
  local) homepage="file://$PWD"; url="$homepage/$archive" ;;
  *[!A-Za-z_0-9./-]*|*/*/*) echo "Expected owner/repo or local" >&2; exit 2 ;;
  */*) homepage="https://github.com/$repo"; url="$homepage/releases/download/v$version/${archive##*/}" ;;
  *) echo "Expected owner/repo or local" >&2; exit 2 ;;
esac
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
OUTPUT_DIR="$stage/barbodak-migration-tool" ./Packaging/build.sh --arch arm64 --arch x86_64
app="$stage/barbodak-migration-tool/Barbodak’s Migration Tool.app"
for arch in arm64 x86_64; do
    lipo "$app/Contents/MacOS/BarbodakMigrationTool" -verify_arch "$arch"
done
COPYFILE_DISABLE=1 tar -czf "$archive" -C "$stage" barbodak-migration-tool
digest=$(shasum -a 256 "$archive" | cut -d ' ' -f 1)
sed -e "s|@VERSION@|$version|" -e "s|@HOMEPAGE@|$homepage|" -e "s|@ARCHIVE@|$url|" -e "s|@SHA256@|$digest|" \
    Packaging/barbodak-migration-tool.rb.in >dist/Formula/barbodak-migration-tool.rb

#!/bin/sh
# Generate a pinned formula without contacting GitHub or modifying Homebrew.
set -eu
cd "$(dirname "$0")/.."
repo=$1
mkdir -p dist/Formula
version=$(plutil -extract CFBundleShortVersionString raw Packaging/Info.plist)
archive="dist/barbodak-migration-tool-$version.tar.gz"
COPYFILE_DISABLE=1 tar --exclude=.DS_Store -czf "$archive" Package.swift Sources Tests Makefile Packaging Examples
case "$repo" in
  local) homepage="file://$PWD"; url="$homepage/$archive" ;;
  *[!A-Za-z_0-9./-]*|*/*/*) echo "Expected owner/repo or local" >&2; exit 2 ;;
  */*) homepage="https://github.com/$repo"; url="$homepage/releases/download/v$version/${archive##*/}" ;;
  *) echo "Expected owner/repo or local" >&2; exit 2 ;;
esac
digest=$(shasum -a 256 "$archive" | cut -d ' ' -f 1)
sed -e "s|@VERSION@|$version|" -e "s|@HOMEPAGE@|$homepage|" -e "s|@ARCHIVE@|$url|" -e "s|@SHA256@|$digest|" \
    Packaging/barbodak-migration-tool.rb.in >dist/Formula/barbodak-migration-tool.rb

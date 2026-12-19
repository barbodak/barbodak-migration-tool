#!/bin/sh
# Generate a pinned formula without contacting GitHub or modifying Homebrew.
set -eu
cd "$(dirname "$0")/.."
repo=$1
mkdir -p dist/Formula
archive=dist/barbodak-migration-tool-0.1.0.tar.gz
COPYFILE_DISABLE=1 tar --exclude=.DS_Store -czf "$archive" Package.swift Sources Tests Makefile Packaging Examples
case "$repo" in
  local) homepage="file://$PWD"; url="$homepage/$archive" ;;
  *[!A-Za-z_0-9./-]*|*/*/*) echo "Expected owner/repo or local" >&2; exit 2 ;;
  */*) homepage="https://github.com/$repo"; url="$homepage/releases/download/v0.1.0/barbodak-migration-tool-0.1.0.tar.gz" ;;
  *) echo "Expected owner/repo or local" >&2; exit 2 ;;
esac
digest=$(shasum -a 256 "$archive" | cut -d ' ' -f 1)
sed -e "s|@HOMEPAGE@|$homepage|" -e "s|@ARCHIVE@|$url|" -e "s|@SHA256@|$digest|" \
    Packaging/barbodak-migration-tool.rb.in >dist/Formula/barbodak-migration-tool.rb

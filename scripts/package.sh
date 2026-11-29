#!/usr/bin/env bash
# Builds the addon zip locally with nothing but bash and zip: Tradewise/ and the
# CraftOrSell/ stub, ready to unzip into World of Warcraft\_forever_\Interface\AddOns\.
# Only the .toc files and the files they load go in, so test fakes and notes never ship.
# Releases are built by the BigWigs packager from .pkgmeta; CI checks both builds hold
# the same files.
# usage: scripts/package.sh            # writes .release/Tradewise-<version>.zip
#        OUT=dist scripts/package.sh   # writes dist/Tradewise-<version>.zip
set -euo pipefail
cd "$(dirname "$0")/.."

version=$(scripts/version.sh)
out=${OUT:-.release}
stage=$out/stage
zip="$out/Tradewise-$version.zip"
rm -rf "$stage" "$zip"
mkdir -p "$stage"

for addon in Tradewise CraftOrSell; do
  toc="$addon/$addon.toc"
  mkdir -p "$stage/$addon"
  cp "$toc" "$stage/$addon/"
  # every non-comment, non-blank line of a .toc is a file to load
  grep -v '^[[:space:]]*#' "$toc" | tr -d '\r' | sed 's/[[:space:]]*$//' | grep -v '^$' | while read -r file; do
    file=${file//\\//}
    [ -f "$addon/$file" ] || { echo "error: $toc lists $file, which does not exist" >&2; exit 1; }
    mkdir -p "$stage/$addon/$(dirname "$file")"
    cp "$addon/$file" "$stage/$addon/$file"
  done
done

# files in the addon folder that no .toc loads are probably a mistake
for addon in Tradewise CraftOrSell; do
  for f in "$addon"/*.lua "$addon"/*.xml; do
    [ -e "$f" ] || continue
    [ -e "$stage/$f" ] || echo "warning: $f is not listed in $addon/$addon.toc and was left out" >&2
  done
done

(cd "$stage" && zip -qr -X "../$(basename "$zip")" Tradewise CraftOrSell)
rm -rf "$stage"
echo "$zip"

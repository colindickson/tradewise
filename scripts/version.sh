#!/usr/bin/env bash
# Prints the addon version from Tradewise/Tradewise.toc, and checks every other place
# that carries it (the CraftOrSell stub, the README title, CHANGELOG.md) agrees.
# usage: scripts/version.sh            # print the version, fail if anything disagrees
#        scripts/version.sh v0.18.0    # also fail unless the version is 0.18.0 (a git tag;
#                                      # a suffix like v0.18.0-beta.1 is allowed)
set -euo pipefail
cd "$(dirname "$0")/.."

toc_version() { sed -n 's/^## Version:[[:space:]]*\([^[:space:]]*\).*/\1/p' "$1" | head -n1 | tr -d '\r'; }

version=$(toc_version Tradewise/Tradewise.toc)
[ -n "$version" ] || { echo "No '## Version:' line in Tradewise/Tradewise.toc" >&2; exit 1; }
errors=0
fail() { echo "error: $*" >&2; errors=$((errors + 1)); }

echo "$version" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$' || fail "TOC version '$version' is not MAJOR.MINOR.PATCH"

stub=$(toc_version CraftOrSell/CraftOrSell.toc)
[ "$stub" = "$version" ] || fail "CraftOrSell/CraftOrSell.toc says $stub, Tradewise.toc says $version"

grep -q "^# Tradewise (v$version)" README.md || fail "README.md title should read '# Tradewise (v$version)'"

grep -q "^## \[$version\]" CHANGELOG.md || fail "CHANGELOG.md has no '## [$version]' section"

if [ $# -ge 1 ]; then
  tag=${1#refs/tags/}
  base=${tag#v}; base=${base%%-*} # v0.19.0-beta.1 -> 0.19.0
  [ "$base" = "$version" ] || fail "tag $tag does not match the TOC version $version"
fi

[ "$errors" -eq 0 ] || exit 1
echo "$version"

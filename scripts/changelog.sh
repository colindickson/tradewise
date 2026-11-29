#!/usr/bin/env bash
# Prints the CHANGELOG.md section for one version (used as the GitHub release notes).
# usage: scripts/changelog.sh 0.18.0
set -euo pipefail
cd "$(dirname "$0")/.."
v=${1#v}
notes=$(awk -v v="$v" '
  /^## \[/ { if (found) exit; if (index($0, "## [" v "]") == 1) { found = 1; next } }
  found { print }
' CHANGELOG.md | sed -e '/./,$!d')
[ -n "$notes" ] || { echo "CHANGELOG.md has no notes under '## [$v]'" >&2; exit 1; }
printf '%s\n' "$notes"

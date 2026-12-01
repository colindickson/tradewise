#!/usr/bin/env bash
# Runs every addon test with Lua 5.1 (the WoW client's Lua), from the repo root.
# usage: scripts/test.sh
set -uo pipefail
cd "$(dirname "$0")/.."
LUA=${LUA:-lua5.1}
failed=0
group() { [ -n "${GITHUB_ACTIONS:-}" ] && echo "::group::$1"; return 0; }
endgroup() { [ -n "${GITHUB_ACTIONS:-}" ] && echo "::endgroup::"; return 0; }

for t in tests/test_*.lua tests/smoke.lua; do
  group "$t"
  if "$LUA" "$t"; then echo "PASS $t"; else echo "FAIL $t"; failed=1; fi
  endgroup
done

# The renderer drives the real panel and chart code; a Lua error in any scene fails the run.
outdir=${RENDER_OUT:-render-out}
mkdir -p "$outdir"
for scene in candles margin line empty best queue level home compact coach coachqueue elvui; do
  if "$LUA" tests/render.lua "$outdir/$scene.html" "$scene" >/dev/null; then echo "PASS render $scene"
  else echo "FAIL render $scene"; failed=1; fi
done

exit $failed

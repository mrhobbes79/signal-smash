#!/bin/bash
# usage: edges.sh <tree> [arenas...]   Every platform must keep a visible edge with a fighter under it, by day, night and storm.
# It measures pixels, so it needs a window (off screen). Fails if one is lost.
H=$(cd "$(dirname "$0")" && pwd); T=$1; shift; [ $# = 0 ] && set -- 0 1 2 3 4 5 6 7 8 9
for a in "$@"; do for w in 0 1 2; do "$H/run.sh" $T mode=edges arena=$a weather=$w q=1 | grep -E "^EDGE|ERROR"; done; done | tee "${TMPDIR:-/tmp}/edges.$$"
! grep -qE "LOST|ERROR" "${TMPDIR:-/tmp}/edges.$$"; r=$?; rm -f "${TMPDIR:-/tmp}/edges.$$"; exit $r

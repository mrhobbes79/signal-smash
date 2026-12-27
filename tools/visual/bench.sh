#!/bin/bash
# usage: bench.sh <driver> <mode> tree:quality ...   Milliseconds per frame. Quality -1 for a tree without quality levels.
H=$(cd "$(dirname "$0")" && pwd); D=$1; M=$2; shift 2
for c in "$@"; do IFS=: read -r t q <<<"$c"; DRIVER=$D "$H/run.sh" $t mode=$M tag=${t}_$D q=$q | grep -E 'BENCH|PERF|SCRIPT ERROR' | head -3; done

#!/bin/bash
# usage: read_all.sh <tree> <arenas...> | python3 readability.py <captures folder>   P1 and P2 choose the fighters.
H=$(cd "$(dirname "$0")" && pwd); T=$1; shift
for i in "$@"; do "$H/run.sh" $T mode=read tag=${T}_a$i arena=$i q=1 p1=${P1:-2} p2=${P2:-1} | grep -E '^BOX|SCRIPT ERROR' | sed "s/_a${i}_$i /_$i /"; done

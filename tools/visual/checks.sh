#!/bin/bash
# usage: checks.sh <tree> [sets]   With "sets", only that no prop covers the fighters. Without it, also options, saved settings, automatic quality, reduced motion and the flash limit.
W=${SS_VISUAL_WORK:-${TMPDIR:-/tmp}/signal-smash-visual}; H=$(cd "$(dirname "$0")" && pwd)
cp "$H"/checks.gd "$H"/checks.tscn "$W/$1/zz/"
find "$W/home" \( -name visual.cfg -o -name visual.json \) -delete
HOME="$W/home" "${GODOT:-/opt/homebrew/bin/godot}" --headless --path "$W/$1" res://zz/checks.tscn -- $2 2>&1 | grep -E "^PASS|^FAIL|^CHECKS|ERROR|at: .*res"

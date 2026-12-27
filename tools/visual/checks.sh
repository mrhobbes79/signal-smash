#!/bin/bash
# usage: checks.sh <tree>   Options, saved settings, automatic quality, reduced motion and the flash limit.
W=${SS_VISUAL_WORK:-${TMPDIR:-/tmp}/signal-smash-visual}; H=$(cd "$(dirname "$0")" && pwd)
cp "$H"/checks.gd "$H"/checks.tscn "$W/$1/zz/"
HOME="$W/home" "${GODOT:-/opt/homebrew/bin/godot}" --headless --path "$W/$1" res://zz/checks.tscn 2>&1 | grep -E "^PASS|^FAIL|^CHECKS|ERROR|at: .*res"

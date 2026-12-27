#!/bin/bash
# usage: parity.sh <tree> <tree>   Same key presses in both versions: thirty matches (ten arenas, day, night and storm) must
# come out identical frame by frame, with the same platforms and hazards. Also says if the camera lost a fighter.
W=${SS_VISUAL_WORK:-${TMPDIR:-/tmp}/signal-smash-visual}; H=$(cd "$(dirname "$0")" && pwd)
for t in "$1" "$2"; do
  cp "$H"/parity.gd "$H"/parity.tscn "$W/$t/zz/"
  find "$W/home" \( -name 'visual.cfg' -o -name 'visual.json' -o -name 'language.cfg' -o -name 'language.json' \) -delete  # Both with default options
  HOME="$W/home" "${GODOT:-/opt/homebrew/bin/godot}" --headless --path "$W/$t" --fixed-fps 60 res://zz/parity.tscn -- "$W/parity_$t.txt" 2>&1 | grep -E "PARITY|CAMERA|SCRIPT ERROR|ERROR:" | sort | uniq -c
done
if cmp "$W/parity_$1.txt" "$W/parity_$2.txt"; then echo "IDENTICAL: $(wc -l < "$W/parity_$1.txt") frames"; else exit 1; fi

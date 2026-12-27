#!/bin/bash
# usage: sync.sh <tree> [git ref]   Makes or refreshes a test copy of the project and imports it. Without a ref: the working files.
# The copies, their HOME and the captures live in $SS_VISUAL_WORK, so the real save is never touched.
set -e
R=$(cd "$(dirname "$0")/../.." && pwd); W=${SS_VISUAL_WORK:-${TMPDIR:-/tmp}/signal-smash-visual}; T=$W/$1
mkdir -p "$T/zz" "$W/home" "$W/captures"
if [ -n "$2" ]; then git -C "$R" archive "$2" | tar -x -C "$T"
else rsync -a --delete --exclude .git --exclude .godot --exclude build --exclude .claude --exclude .mcp.json --exclude '*.import' --exclude /zz --exclude /_t --exclude /override.cfg "$R/" "$T/"; fi
cp "$R"/tools/visual/stage.* "$T/zz/"
printf '[display]\nwindow/size/no_focus=true\n' > "$T/override.cfg"
HOME="$W/home" "${GODOT:-/opt/homebrew/bin/godot}" --headless --path "$T" --import 2>&1 | grep -E "ERROR|WARN|at:" || echo "import clean"

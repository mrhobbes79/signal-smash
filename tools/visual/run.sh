#!/bin/bash
# usage: run.sh <tree> key=value...   Runs stage.gd on a copy made by sync.sh: off screen, without focus, with its own HOME.
# DRIVER=metal|vulkan and METHOD=forward_plus|gl_compatibility choose the renderer.
W=${SS_VISUAL_WORK:-${TMPDIR:-/tmp}/signal-smash-visual}; T=$1; shift
F=(--fixed-fps 60); case " $* " in *" mode=perf "*|*" mode=bench "*) F=();; esac
D=${DRIVER:+--rendering-driver $DRIVER}; M=${METHOD:+--rendering-method $METHOD}
HOME="$W/home" "${GODOT:-/opt/homebrew/bin/godot}" --path "$W/$T" --audio-driver Dummy "${F[@]}" $D $M --disable-vsync --resolution 64x64 --position -9000,-9000 res://zz/stage.tscn -- out="$W/captures" "$@" 2>&1

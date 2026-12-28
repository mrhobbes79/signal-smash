#!/bin/bash
# usage: tests/run.sh [quick] [options] [name ...]
#
#   tests/run.sh          everything, in under three minutes. Its last check opens windows off screen
#   tests/run.sh quick    under a minute, for everyday work: everything but that check, no windows
#
#   --ref <commit>     test the game as it is in <commit>, with these tests, instead of the working files
#   --parity <commit>  also play thirty fights in both versions and compare them frame by frame
#   --keep             keep the temporary copy and the logs
#
# With names, only those run: a suite of tests/suites/ (or suite:test,test), checks, edges, pck.
# The game runs on a temporary copy with a HOME of its own: the real save is never read nor written.
# Needs Godot 4.6 (GODOT=/path/to/godot if it is not found) and rsync. SS_JOBS: how many run at once (5).
# Exit code: 0 all passed, 1 something failed, 2 it could not run.

R=$(cd "$(dirname "$0")/.." && pwd -P)
ALL=(campaign fight_long minigames realtime leaving fight menus pads pause saves texts load regressions held_esc checks pck edges)

ref= parity= window=1 keep= why_no_window=
names=()
while [ $# -gt 0 ]; do
	case $1 in
		quick|--quick) window= why_no_window="quick mode" ;;
		--ref) ref=${2:?--ref needs a commit}; shift ;;
		--parity) parity=${2:?--parity needs a commit}; shift ;;
		--keep) keep=1 ;;
		-h|--help) sed -n '2,/^$/p' "$0"; exit 0 ;;
		-*) echo "Unknown option $1"; exit 2 ;;
		*) names+=("$1") ;;
	esac
	shift
done

GODOT=${GODOT:-$(command -v godot || command -v godot4)}
[ -x "$GODOT" ] || GODOT=/Applications/Godot.app/Contents/MacOS/Godot
[ -x "$GODOT" ] || { echo "Godot not found: set GODOT=/path/to/godot"; exit 2; }
command -v rsync >/dev/null || { echo "rsync not found"; exit 2; }
export GODOT
unset XDG_DATA_HOME XDG_CONFIG_HOME XDG_CACHE_HOME  # They would take user:// away from the temporary HOME
[ "$(uname)" = Linux ] && [ -z "$DISPLAY$WAYLAND_DISPLAY" ] && window= why_no_window="no display"

W=$(mktemp -d "${TMPDIR:-/tmp}/ss-tests.XXXXXX") && W=$(cd "$W" && pwd -P) || exit 2
export SS_VISUAL_WORK=$W/vis  # Where tools/visual works too
APP=$W/vis/app
LOG=$W/log
mkdir -p "$LOG" "$W/empty"

killtree() { # Only ever called on processes started here
	local child
	for child in $(pgrep -P "$1"); do killtree "$child"; done
	kill -9 "$1" 2>/dev/null
}
cleanup() {
	for pid in $(jobs -p); do killtree "$pid"; done
	if [ "$keep" ]; then echo "Kept: $W"; else rm -rf "$W"; fi
}
trap cleanup EXIT
trap 'exit 130' INT TERM

# ─── Jobs ────────────────────────────────────────────────────────────────

started=$SECONDS
ran=()
skipped=()

run() { # <log name> <limit in seconds> <command...>: in the background, at most SS_JOBS at once
	local name=$1 limit=$2
	shift 2
	while [[ " ${ran[*]} " == *" $name "* ]]; do name+=+; done  # The same suite asked for twice
	JOB=$name
	ran+=("$name")
	while [ "$(jobs -rp | wc -l)" -ge "${SS_JOBS:-5}" ]; do sleep 0.2; done
	(
		from=$SECONDS
		"$@" >"$LOG/$name" 2>&1 &
		pid=$!
		while kill -0 $pid 2>/dev/null; do
			if [ $((SECONDS - from)) -ge "$limit" ]; then
				echo "SCRIPT ERROR: still running after $limit s, stopped" >>"$LOG/$name"
				killtree $pid
			fi
			sleep 0.2
		done
		wait $pid
		echo "$? $((SECONDS - from))" >"$LOG/$name.end"
	) &
}

godot_job() { # <fixed|real> <suite>: tests/self_check.tscn with a HOME of its own
	local home=$W/h/$JOB speed=
	[ "$1" = fixed ] && speed="--fixed-fps 60"  # As fast as the machine can, and the same every time
	mkdir -p "$home" && touch "$home/.ss-sandbox"
	HOME="$home" SS_SANDBOX="$home" exec "$GODOT" --headless $speed --path "$APP" res://tests/self_check.tscn -- "$2"
}

checks_job() { # tools/visual/checks.sh, at a fixed frame rate: a tenth of the time, same checks
	printf '#!/bin/sh\nexec "%s" --fixed-fps 60 "$@"\n' "$GODOT" >"$W/godot-fixed"
	chmod +x "$W/godot-fixed"
	GODOT="$W/godot-fixed" exec "$R/tools/visual/checks.sh" app
}

edges_job() { exec "$R/tools/visual/edges.sh" app "$@"; }

pck_job() { # The exported game, run from an empty folder
	local home=$W/h/pck
	mkdir -p "$home" && touch "$home/.ss-sandbox"
	cd "$W/empty" || exit 1
	HOME="$home" SS_SANDBOX="$home" SS_CSV="$APP/data/localization/messages.csv" \
		exec "$GODOT" --headless --fixed-fps 60 --main-pack "$W/game.pck" res://tests/self_check.tscn -- pck
}

export_pack() { # A preset of our own: export_presets.cfg is not in git
	printf '%s\n' '[preset.0]' '' 'name="self-check"' 'platform="macOS"' 'runnable=true' 'export_filter="all_resources"' \
		'include_filter=""' 'exclude_filter=""' 'export_path=""' '' '[preset.0.options]' '' \
		'application/bundle_identifier="com.rigelopenlabs.signalsmash.selfcheck"' >"$APP/export_presets.cfg"
	HOME="$W/vis/home" "$GODOT" --headless --path "$APP" --export-pack self-check "$W/game.pck" >"$LOG/export" 2>&1
}

# ─── Copy and import ─────────────────────────────────────────────────────

if ! "$R/tools/visual/sync.sh" app $ref >"$LOG/import" 2>&1; then
	echo "Could not copy or import the project:"
	cat "$LOG/import"
	exit 2
fi
if [ "$ref" ]; then # The game of that commit, the tests of the working folder
	rm -rf "$APP/tests" && cp -R "$R/tests" "$APP/tests"
	HOME="$W/vis/home" "$GODOT" --headless --path "$APP" --import >>"$LOG/import" 2>&1
fi

if [ ${#names[@]} -gt 0 ]; then
	wanted=("${names[@]}")
else
	wanted=("${ALL[@]}")
fi

# The export writes in the copy: before anything else reads it
for job in "${wanted[@]}"; do
	[ "$job" = pck ] && export_pack
done

for job in "${wanted[@]}"; do
	case $job in
		checks) run checks 170 checks_job ;;
		edges)
			if [ "$window" ]; then
				run edges_a 175 edges_job 0 1 2 3
				run edges_b 175 edges_job 4 5 6
			else
				skipped+=("edges ($why_no_window)")
			fi ;;
		pck) run pck 150 pck_job ;;
		realtime*) run realtime 150 godot_job real "$job" ;;
		*) run "${job%%:*}" 170 godot_job fixed "$job" ;;
	esac
done
wait

if [ "$parity" ]; then # Alone: it shares the HOME of tools/visual
	ran+=(parity)
	from=$SECONDS
	"$R/tools/visual/sync.sh" base "$parity" >"$LOG/import_base" 2>&1 && "$R/tools/visual/parity.sh" base app >"$LOG/parity" 2>&1
	echo "$? $((SECONDS - from))" >"$LOG/parity.end"
fi

# ─── Summary ─────────────────────────────────────────────────────────────

NOISE='resources still in use at exit|ObjectDB instances leaked|Unicode parsing error'
ERRORS='^(SCRIPT ERROR|USER SCRIPT ERROR|ERROR|USER ERROR)|Parse Error'
total=0 failed=0 broken=()

row() { # <ok|FAIL> <name> <checks> <failed> <seconds> <why>
	printf '%-4s  %-12s %4s checks %3s failed %4s s  %s\n' "$@"
}

echo
for name in "import" "${ran[@]}"; do
	log=$LOG/$name
	passed=0 fails=0 why= status=0 secs=0
	if [ "$name" = import ]; then
		errors=$(grep -E "$ERRORS" "$log" $LOG/export 2>/dev/null | grep -vcE "$NOISE")
		[ "$errors" -gt 0 ] && why="$errors errors while importing or exporting" && broken+=(import) && row FAIL import - - - "$why"
		continue
	fi
	read -r status secs <"$log.end" 2>/dev/null || status=1
	errors=$(grep -E "$ERRORS" "$log" 2>/dev/null | grep -vcE "$NOISE")
	case $name in
		edges_*)
			passed=$(grep '^EDGE ' "$log" | grep -vc 'LOST')
			fails=$(grep '^EDGE ' "$log" | grep -c 'LOST')
			arenas="0 1 2 3"
			[ "$name" = edges_b ] && arenas="4 5 6"
			for a in $arenas; do
				for weather in 0 1 2; do
					grep -q "^EDGE arena=$a weather=$weather " "$log" || why="no measure of arena $a, weather $weather"
				done
			done ;;
		parity)
			if grep -q '^IDENTICAL' "$log"; then passed=1; else fails=1 why="the fights differ, or did not run"; fi ;;
		*)
			passed=$(grep -c '^PASS ' "$log")
			fails=$(grep -c '^FAIL ' "$log")
			end='^END '
			[ "$name" = checks ] && end='^CHECKS '
			grep -q "$end" "$log" || why="did not finish" ;;
	esac
	[ "$name" = pck ] && [ ! -f "$W/game.pck" ] && why="the export failed"
	[ "$errors" -gt 0 ] && why="${why:+$why, }$errors errors of the engine"
	[ "$status" != 0 ] && [ -z "$why" ] && [ "$fails" -eq 0 ] && why="exit code $status"
	total=$((total + passed + fails))
	failed=$((failed + fails))
	if [ "$fails" -gt 0 ] || [ -n "$why" ]; then
		broken+=("$name")
		row FAIL "$name" $((passed + fails)) "$fails" "$secs" "$why"
	else
		row ok "$name" "$passed" 0 "$secs" ""
	fi
done

for name in "${broken[@]}"; do
	echo
	echo "── $name"
	log=$LOG/$name
	[ "$name" = import ] && log="$LOG/import $LOG/export"
	grep -hE -A1 "^FAIL |$ERRORS| LOST" $log 2>/dev/null | grep -E "^FAIL |ERROR|Parse Error|at: |LOST|^IDENTICAL|differ" \
		| grep -vE "$NOISE|\(core/|\(editor/" | head -40
done

echo
echo "$total checks, $failed failed, ${#broken[@]} groups in red, in $((SECONDS - started)) s${ref:+, game at $ref}"
[ ${#skipped[@]} -gt 0 ] && echo "Not run: ${skipped[*]}"
[ ${#broken[@]} -eq 0 ]

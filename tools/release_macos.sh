#!/bin/bash
# usage: tools/release_macos.sh [--dry]
#
# Exports the committed HEAD, signs it with Developer ID, has Apple notarize it and writes
# build/final/SignalSmash-macos.dmg. --dry signs only: nothing is sent, and it writes ...-macos-dry.dmg.
#
# Needs Godot 4.6 with its export templates (GODOT=/path/to/godot), export_presets.cfg in the repo root
# (it is not in git), the signing identity in the keychain and, without --dry, the notarytool profile.
#
# No entitlements on purpose: a GDScript-only release build needs none under the hardened runtime.
set -euo pipefail

R=$(cd "$(dirname "$0")/.." && pwd -P)
IDENTITY=${SIGN_IDENTITY:-Developer ID Application: Mesquite Tech S.A. de C.V. (B7QUDTF6GV)}
PROFILE=${NOTARY_PROFILE:-mesquite}
GODOT=${GODOT:-$(command -v godot || echo /Applications/Godot.app/Contents/MacOS/Godot)}
TEMPLATES="$HOME/Library/Application Support/Godot/export_templates"

dry=
case ${1:-} in
	"") ;;
	--dry) dry=1 ;;
	*) echo "usage: $0 [--dry]"; exit 2 ;;
esac
[ -x "$GODOT" ] || { echo "Godot not found: set GODOT=/path/to/godot"; exit 2; }
[ -d "$TEMPLATES" ] || { echo "No Godot export templates in $TEMPLATES"; exit 2; }
[ -f "$R/export_presets.cfg" ] || { echo "export_presets.cfg not found in $R"; exit 2; }

# pwd -P: TMPDIR ends in "/" on macOS, and Godot logs errors on a path with "//"
W=$(mktemp -d "${TMPDIR:-/tmp}/ss-release.XXXXXX") && W=$(cd "$W" && pwd -P)
mounted=
cleanup() {
	[ -z "$mounted" ] || hdiutil detach -quiet "$W/mnt"
	rm -rf "$W"
}
trap cleanup EXIT

# ─── Export ──────────────────────────────────────────────────────────────

# Godot gets a HOME of its own: tools/notices.gd loads the autoloads, and they read and write the save
H="$W/home/Library/Application Support/Godot"
mkdir -p "$H" "$W/src" "$W/stage" "$W/mnt"
ln -s "$TEMPLATES" "$H/export_templates"
godot() {
	env -u XDG_DATA_HOME -u XDG_CONFIG_HOME -u XDG_CACHE_HOME HOME="$W/home" "$GODOT" --headless --path "$W/src" "$@"
}

commit=$(git -C "$R" rev-parse --short HEAD)
echo "Exporting $commit"
git -C "$R" archive HEAD | tar -x -C "$W/src"
cp "$R/export_presets.cfg" "$W/src/"
app="$W/stage/SignalSmash.app"
{
	godot --import
	godot --export-release macOS "$app"
	godot -s tools/notices.gd -- "$W/stage/THIRD-PARTY-NOTICES.txt"
} >"$W/log" 2>&1 || { cat "$W/log"; exit 1; }
# Godot can exit with 0 after an error
if grep -E '^(SCRIPT |USER )?ERROR' "$W/log" || [ ! -s "$app/Contents/Resources/SIGNAL SMASH.pck" ] \
		|| [ ! -s "$W/stage/THIRD-PARTY-NOTICES.txt" ]; then
	cat "$W/log"
	echo "Export failed"
	exit 1
fi

# ─── Sign, notarize, package ─────────────────────────────────────────────

notarize() { # <file to send>
	local id status
	xcrun notarytool submit "$1" --keychain-profile "$PROFILE" --wait --output-format json >"$W/notary.json" || true
	id=$(plutil -extract id raw -o - "$W/notary.json") && status=$(plutil -extract status raw -o - "$W/notary.json") \
		|| { cat "$W/notary.json"; exit 1; }
	echo "Notarization of ${1##*/}: $status, submission $id"
	[ "$status" = Accepted ] || { xcrun notarytool log "$id" --keychain-profile "$PROFILE"; exit 1; }
}

sign=(--force --options runtime --timestamp --sign "$IDENTITY")
find "$app/Contents/Frameworks" -mindepth 1 -maxdepth 1 -exec codesign "${sign[@]}" {} +  # Inner code first
codesign "${sign[@]}" "$app"
codesign --verify --deep --strict "$app"

# The app gets its own ticket, so that once copied out of the DMG it opens without internet
if [ -z "$dry" ]; then
	ditto -c -k --keepParent "$app" "$W/SignalSmash.zip"
	notarize "$W/SignalSmash.zip"
	xcrun stapler staple -q "$app"
fi

cp "$W/src/LICENSE.md" "$W/stage/"
cat >"$W/stage/LEEME.txt" <<'EOF'
SIGNAL SMASH (macOS)

1. Arrastra SignalSmash a Aplicaciones y ábrelo desde ahí.
2. La primera carga es lenta: el juego prepara los gráficos. Deja que termine.
3. Contador de cuadros: en Opciones, "Contador de cuadros".

Drag SignalSmash to Applications and open it from there. The first load is slow.
The frame counter is in Options.

Copyright 2026 Mesquite Tech S.A. de C.V. (Rigel Open Labs)
Gratis para uso no comercial / Free for noncommercial use: LICENSE.md
Avisos de terceros / Third-party notices: THIRD-PARTY-NOTICES.txt
EOF
ln -s /Applications "$W/stage/Applications"

dmg="$W/SignalSmash-macos${dry:+-dry}.dmg"
hdiutil create -quiet -volname "SIGNAL SMASH" -srcfolder "$W/stage" -format UDZO "$dmg"
codesign --timestamp --sign "$IDENTITY" "$dmg"
if [ -z "$dry" ]; then
	notarize "$dmg"
	xcrun stapler staple -q "$dmg"
fi

# ─── Verify what is shipped: the app inside the DMG ──────────────────────

hdiutil attach -quiet -nobrowse -readonly -mountpoint "$W/mnt" "$dmg"
mounted=1
shipped="$W/mnt/SignalSmash.app"
codesign --verify --deep --strict --verbose=2 "$shipped"
codesign --verify --strict --verbose=2 "$dmg"
lipo "$shipped/Contents/MacOS/SIGNAL SMASH" -verify_arch x86_64 arm64
if [ -z "$dry" ]; then
	spctl -a -vv "$shipped"
	spctl -a -t open --context context:primary-signature -vv "$dmg"
	xcrun stapler validate "$shipped"
	xcrun stapler validate "$dmg"
fi
hdiutil detach -quiet "$W/mnt"
mounted=

mkdir -p "$R/build/final"
out="$R/build/final/${dmg##*/}"
mv -f "$dmg" "$out"
echo "$out ($commit, $(stat -f %z "$out") bytes)"
shasum -a 256 "$out"

#!/usr/bin/env bash
# Draws the robots and the debris, and checks that what the player has to read in them is there: the colors of the
# robots, the red of an attack, that they are seen through when they are in the way, and that no debris is red.
# Without a screen nothing is drawn, so tools/test.sh cannot see any of it. By hand: it needs xvfb.
# Usage: tools/check_look.sh [DIR]      with DIR, it leaves there the pictures that it measured
# RENDERER=forward_plus|mobile picks the renderer (default: mobile).
set -uo pipefail
dir="${1:+$(realpath -m "$1")}"
[ -n "$dir" ] && mkdir -p "$dir"
cd "$(dirname "$0")/.."

log="$(mktemp)"
trap 'rm -f "$log"' EXIT
timeout "${IMPORT_TIMEOUT:-50}" godot --headless --path . --import >"$log" 2>&1
code=$?
if [ "$code" -ne 0 ] || grep -qE 'SCRIPT ERROR|SHADER ERROR' "$log"; then
	head -c 20000 "$log"
	echo "check_look.sh: FAIL, the import failed (exit code $code)" >&2
	exit 1
fi

timeout "${CHECK_TIMEOUT:-180}" xvfb-run -a -s "-screen 0 640x360x24" \
	godot --path . --rendering-method "${RENDERER:-mobile}" --audio-driver Dummy --resolution 640x360 \
	res://tools/check_look.tscn -- ${dir:+"--shots=$dir"} 2>&1 | head -c 200000 >"$log"
code=${PIPESTATUS[0]}
cat "$log"
if grep -qE 'SCRIPT ERROR|SHADER ERROR' "$log"; then
	echo "check_look.sh: FAIL, a script or a shader is broken" >&2
	exit 1
fi
# Godot can exit with 0 without having run anything.
if [ "$code" -ne 0 ] || ! grep -q '^LOOK: OK' "$log"; then
	echo "check_look.sh: FAIL (exit code $code)" >&2
	exit 1
fi

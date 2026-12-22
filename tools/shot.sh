#!/usr/bin/env bash
# Runs the game under xvfb and saves a screenshot.
# Usage: tools/shot.sh OUT.png [game args...]
# Pass --shot-after=SECONDS to change the default delay of 3 seconds.
# RENDERER=forward_plus|mobile picks the renderer (default: forward_plus).
# SIZE=WIDTHxHEIGHT changes the size of the window (default: 1280x720).
# SCENE=res://scenes/showcase.tscn runs another scene that understands --shot, instead of
# the game: the showcase of the look also takes --view=0..8 and --quality=low|medium|high.
set -euo pipefail

if [ $# -lt 1 ] || [[ "$1" == -* ]]; then
	echo "Usage: tools/shot.sh OUT.png [game args...]" >&2
	exit 2
fi
out="$(realpath -m "$1")"
shift
cd "$(dirname "$0")/.."

size="${SIZE:-1280x720}"
if [[ ! "$size" =~ ^[0-9]+x[0-9]+$ ]]; then
	echo "shot.sh: SIZE must be like 1280x720, not '$size'" >&2
	exit 2
fi

mkdir -p "$(dirname "$out")"
rm -f "$out"

log="$(mktemp)"
trap 'rm -f "$log"' EXIT
if ! timeout 50 godot --headless --path . --import >"$log" 2>&1; then
	cat "$log"
	echo "shot.sh: import failed" >&2
	exit 1
fi

# The game keeps the last --shot-after, so one given by the caller wins.
code=0
timeout 55 xvfb-run -a -s "-screen 0 ${size}x24" \
	godot --path . --rendering-method "${RENDERER:-forward_plus}" --audio-driver Dummy \
	--resolution "$size" ${SCENE:+"$SCENE"} -- "--shot=$out" --shot-after=3 "$@" 2>&1 | tee "$log" || code=$?

if [ "$code" -ne 0 ] || [ ! -s "$out" ] || grep -q 'SCRIPT ERROR' "$log"; then
	echo "shot.sh: failed (exit code $code)" >&2
	exit 1
fi
echo "Saved $out"

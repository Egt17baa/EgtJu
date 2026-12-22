#!/usr/bin/env bash
# Starts the exported game, played by the bot, and saves a screenshot of each package.
# Usage: tools/smoke_test.sh OUT_DIR [android|windows]
# It takes a minute and a half for each one; SECONDS_TO_SHOT changes the wait (default: 80).
#
# It takes the game data out of the APK and the .exe in build/ and runs them with
# the official release template for Linux and the renderer of each platform. The
# Android and Windows binaries themselves are not executed.
# The wait is long because the software renderer needs some 40 s to compile the shaders
# the first time, behind the loading cover, and goes on in the background for a while.
# Closing the game before it ends can hang: that gives a warning, not a failure.
# The template comes with the official export templates; LINUX_TEMPLATE overrides it.
set -euo pipefail

if [ $# -lt 1 ] || [ $# -gt 2 ] || [[ "${2:-android}" != @(android|windows) ]]; then
	echo "Usage: tools/smoke_test.sh OUT_DIR [android|windows]" >&2
	exit 2
fi
mkdir -p "$1"
out="$(realpath "$1")"
only="${2:-}"
wait="${SECONDS_TO_SHOT:-80}"
cd "$(dirname "$0")/.."

godot_version="$(godot --version | sed 's/\.official.*//')"
template="${LINUX_TEMPLATE:-$HOME/.local/share/godot/export_templates/$godot_version/linux_release.x86_64}"
[ -f "$template" ] || { echo "smoke_test.sh: $template not found; set LINUX_TEMPLATE" >&2; exit 1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# The bot must not touch the record of whoever runs this, hence the other HOME.
# run NAME RENDERER: a release template only runs the pack that has its own name.
run() {
	local shot="$out/$1.png" log="$tmp/$1.log" code=0
	rm -f "$shot"
	install -m 755 "$template" "$tmp/$1/vortice"
	HOME="$tmp/home" XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}" timeout $((wait + 30)) xvfb-run -a -s "-screen 0 1280x720x24" \
		"$tmp/$1/vortice" --rendering-method "$2" --audio-driver Dummy --resolution 1280x720 \
		-- --bot "--shot=$shot" "--shot-after=$wait" 2>&1 | tee "$log" || code=$?
	# A PNG of one plain colour takes about 4 KB; one of the game, more than 500.
	if [ -s "$shot" ] && [ "$(stat -c %s "$shot")" -lt 100000 ]; then
		echo "smoke_test.sh: $1 was still loading, or shows nothing; see $shot. Try a higher SECONDS_TO_SHOT" >&2
		exit 1
	fi
	if [ "$code" -eq 124 ] && [ -s "$shot" ]; then
		echo "smoke_test.sh: WARNING, $1 ran but did not close by itself" >&2
		code=0
	fi
	if [ "$code" -ne 0 ] || [ ! -s "$shot" ] || grep -qE '^(SCRIPT )?ERROR:' "$log"; then
		echo "smoke_test.sh: $1 failed (exit code $code)" >&2
		exit 1
	fi
	echo "smoke_test.sh: $1 runs, see $shot"
}

mkdir -p "$tmp/home" "$tmp/windows"
if [ "$only" != windows ]; then
	unzip -qo build/vortice.apk 'assets/*' -d "$tmp"
	mv "$tmp/assets" "$tmp/android"
	mv "$tmp/android/assets.sparsepck" "$tmp/android/vortice.pck"
	run android mobile
fi
if [ "$only" != android ]; then
	tools/inspect_exe.py build/vortice.exe --extract "$tmp/windows" >/dev/null
	run windows forward_plus
fi

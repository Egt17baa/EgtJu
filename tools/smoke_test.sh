#!/usr/bin/env bash
# Starts the exported game, played by the bot, and saves a screenshot of each package.
# Usage: tools/smoke_test.sh OUT_DIR
#
# It takes the game data out of the APK and the .exe in build/ and runs them with
# the official release template for Linux and the renderer of each platform. The
# Android and Windows binaries themselves are not executed.
# The software renderer needs its shader cache: with an empty one, the first run may
# still be on the loading cover when the screenshot is taken, and fail. Run it again.
# The template comes with the official export templates; LINUX_TEMPLATE overrides it.
set -euo pipefail

[ $# -eq 1 ] || { echo "Usage: tools/smoke_test.sh OUT_DIR" >&2; exit 2; }
mkdir -p "$1"
out="$(realpath "$1")"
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
	HOME="$tmp/home" XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}" timeout 55 xvfb-run -a -s "-screen 0 1280x720x24" \
		"$tmp/$1/vortice" --rendering-method "$2" --audio-driver Dummy --resolution 1280x720 \
		-- --bot "--shot=$shot" --shot-after=20 2>&1 | tee "$log" || code=$?
	if [ "$code" -ne 0 ] || [ ! -s "$shot" ] || grep -qE '^(SCRIPT )?ERROR:' "$log"; then
		echo "smoke_test.sh: $1 failed (exit code $code)" >&2
		exit 1
	fi
	# A PNG of one plain colour takes about 4 KB; one of the game, more than 500.
	if [ "$(stat -c %s "$shot")" -lt 100000 ]; then
		echo "smoke_test.sh: $1 was still loading, or shows nothing; see $shot" >&2
		exit 1
	fi
	echo "smoke_test.sh: $1 runs, see $shot"
}

mkdir -p "$tmp/home" "$tmp/windows"
unzip -qo build/vortice.apk 'assets/*' -d "$tmp"
mv "$tmp/assets" "$tmp/android"
mv "$tmp/android/assets.sparsepck" "$tmp/android/vortice.pck"
run android mobile

tools/inspect_exe.py build/vortice.exe --extract "$tmp/windows" >/dev/null
run windows forward_plus

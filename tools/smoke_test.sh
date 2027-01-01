#!/usr/bin/env bash
# Starts the exported game, played by the bot, in a fight of each of the seven places, and
# saves a screenshot of each one: OUT_DIR/PLATFORM_ROOM.png.
# Usage: tools/smoke_test.sh OUT_DIR [android|windows] [dock|cargo_deck|reactor|hangar|yard|plaza|beach]
# Without a platform or a room, all of them. It takes some two minutes for each one;
# SECONDS_TO_SHOT changes the wait (default: 120).
#
# It takes the game data out of the APK and the .exe in build/ and runs them with
# the official release template for Linux and the renderer of each platform. The
# Android and Windows binaries themselves are not executed.
# The wait is long because the software renderer needs some 40 s to compile the shaders
# the first time, behind the loading cover, and goes on in the background for a while.
# Closing the game before it ends can hang: that gives a warning, not a failure.
# The template comes with the official export templates; LINUX_TEMPLATE overrides it.
set -euo pipefail

# A checkpoint of the story for each room, and the class of the room. Without a checkpoint,
# as there is no fight of the story there, it is visited in the endless mode.
declare -A steps=([dock]=dock_first [cargo_deck]=cargo_1 [reactor]=guardian
	[hangar]=hangar_1 [plaza]=plaza_row [beach]=roof_1)
declare -A classes=([dock]=Dock [cargo_deck]=CargoDeck [reactor]=Reactor
	[hangar]=Hangar [yard]=Yard [plaza]=Plaza [beach]=Beach)

if [ $# -lt 1 ] || [ $# -gt 3 ] || [[ "${2:-android}" != @(android|windows) ]] \
		|| [ -z "${classes[${3:-dock}]:-}" ]; then
	echo "Usage: tools/smoke_test.sh OUT_DIR [android|windows] [dock|cargo_deck|reactor|hangar|yard|plaza|beach]" >&2
	exit 2
fi
mkdir -p "$1"
out="$(realpath "$1")"
only="${2:-}"
rooms="${3:-dock cargo_deck reactor hangar yard plaza beach}"
wait="${SECONDS_TO_SHOT:-120}"
cd "$(dirname "$0")/.."

godot_version="$(godot --version | sed 's/\.official.*//')"
template="${LINUX_TEMPLATE:-$HOME/.local/share/godot/export_templates/$godot_version/linux_release.x86_64}"
[ -f "$template" ] || { echo "smoke_test.sh: $template not found; set LINUX_TEMPLATE" >&2; exit 1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# save_story ROOM: as if the player had closed the game just before a fight there.
save_story() {
	local dir="$tmp/data/godot/app_userdata/Vórtice" id
	mkdir -p "$dir"
	{
		printf '[campaign]\nversion=1\nendless_unlocked=false\nending=""\nstep="%s"\n' "${steps[$1]}"
		for id in capacity wide_magnet double_launch blast tough_shield repair fast_legs late_overload; do
			echo "upgrade_$id=0"
		done
	} >"$dir/campaign.cfg"
}

# The bot must not touch the record of whoever runs this, hence the other folders.
# run NAME RENDERER ROOM: a release template only runs the pack that has its own name.
run() {
	local name="$1_$3" code=0
	local shot="$out/$name.png" log="$tmp/$name.log"
	rm -f "$shot"
	local way=("--place=$3")
	if [ -n "${steps[$3]:-}" ]; then
		save_story "$3"
		way=(--story)
	fi
	install -m 755 "$template" "$tmp/$1/vortice"
	HOME="$tmp/home" XDG_DATA_HOME="$tmp/data" XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}" \
		timeout $((wait + 30)) xvfb-run -a -s "-screen 0 1280x720x24" \
		"$tmp/$1/vortice" --rendering-method "$2" --audio-driver Dummy --resolution 1280x720 \
		-- --bot "${way[@]}" "--shot=$shot" "--shot-after=$wait" 2>&1 | tee "$log" || code=$?
	# A PNG of one plain colour takes about 4 KB; one of the game, more than 500.
	if [ -s "$shot" ] && [ "$(stat -c %s "$shot")" -lt 100000 ]; then
		echo "smoke_test.sh: $name was still loading, or shows nothing; see $shot. Try a higher SECONDS_TO_SHOT" >&2
		exit 1
	fi
	if [ "$code" -eq 124 ] && [ -s "$shot" ]; then
		echo "smoke_test.sh: WARNING, $name ran but did not close by itself" >&2
		code=0
	fi
	if [ "$code" -ne 0 ] || [ ! -s "$shot" ] || grep -qE '^(SCRIPT )?ERROR:' "$log"; then
		echo "smoke_test.sh: $name failed (exit code $code)" >&2
		exit 1
	fi
	if ! grep -qx "Screenshot of ${classes[$3]}" "$log"; then
		echo "smoke_test.sh: $name did not reach the room; see $shot" >&2
		exit 1
	fi
	echo "smoke_test.sh: $name runs, see $shot"
}

mkdir -p "$tmp/home" "$tmp/windows"
if [ "$only" != windows ]; then
	unzip -qo build/vortice.apk 'assets/*' -d "$tmp"
	mv "$tmp/assets" "$tmp/android"
	mv "$tmp/android/assets.sparsepck" "$tmp/android/vortice.pck"
	for room in $rooms; do run android mobile "$room"; done
fi
if [ "$only" != android ]; then
	tools/inspect_exe.py build/vortice.exe --extract "$tmp/windows" >/dev/null
	for room in $rooms; do run windows forward_plus "$room"; done
fi

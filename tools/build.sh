#!/usr/bin/env bash
# Exports the game. Usage: tools/build.sh android|windows
# Output: build/vortice.apk or build/vortice.exe, plus its .sha256, and the licenses
# that have to be published next to them.
#
# Android signing comes only from environment variables:
#   GODOT_ANDROID_KEYSTORE_RELEASE_PATH, _USER and _PASSWORD
# With them, the APK uses the release template (fast, not debuggable) and that
# key, whether it is the final one or a throwaway one for a prototype.
# With none of them, it is a debug build signed with the debug key of the editor.
# ANDROID_HOME locates the Android SDK (default: /opt/android-sdk).
# Every build has to pass tools/verify_builds.sh; one that does not is deleted.
set -euo pipefail
cd "$(dirname "$0")/.."

fail() {
	echo "build.sh: $*" >&2
	exit 1
}

# Installs or refreshes the Gradle template when it does not match this Godot.
prepare_android_template() {
	local wanted installed=""
	wanted="$(godot --version | sed 's/\.official.*//')"
	[ -f android/.build_version ] && installed="$(cat android/.build_version)"
	template_args=()
	if [[ "$installed" != "$wanted" ]] || [ ! -f android/build/build.gradle ]; then
		echo "build.sh: installing the Android build template ($wanted)"
		rm -rf android/build
		template_args=(--install-android-build-template)
	fi
}

# Never leaves a rejected or half-finished build behind.
cleanup() {
	rm -f "$log" build_info.txt
	[ "$finished" = true ] || rm -f "$out" "$out.sha256"
}

mode="--export-release"
template_args=()
verify_args=()
case "${1:-}" in
	android)
		preset="Android"
		out="build/vortice.apk"
		;;
	windows)
		preset="Windows"
		out="build/vortice.exe"
		;;
	*)
		echo "Usage: tools/build.sh android|windows" >&2
		exit 2
		;;
esac

# From here on, any failure leaves no package behind, not even an older one.
finished=false
log="$(mktemp)"
trap cleanup EXIT
mkdir -p build
touch build/.gdignore
rm -f "$out" "$out.sha256"

if [ "$1" = android ]; then
	path="${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-}"
	user="${GODOT_ANDROID_KEYSTORE_RELEASE_USER:-}"
	password="${GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD:-}"
	if [ -z "$path$user$password" ]; then
		mode="--export-debug"
		verify_args=(--allow-debug)
		signing="DEBUG build signed with a debug key: fine for testing, do not publish it"
	elif [ -z "$path" ] || [ -z "$user" ] || [ -z "$password" ]; then
		fail "set all three GODOT_ANDROID_KEYSTORE_RELEASE_{PATH,USER,PASSWORD}, or none"
	else
		[ -f "$path" ] || fail "release keystore not found: $path"
		signing="release build signed with $path"
	fi
	echo "build.sh: $signing"
	# Better now than after the whole export.
	[ -d "${ANDROID_HOME:-/opt/android-sdk}/build-tools" ] \
		|| fail "no build-tools in ${ANDROID_HOME:-/opt/android-sdk}, cannot verify the APK; set ANDROID_HOME"
fi

# The package carries the commit it comes from, so that an old one is noticed.
commit="$(git rev-parse HEAD)"
if [ -n "$(git status --porcelain)" ]; then
	commit="$commit-dirty"
	verify_args+=(--allow-dirty)
	echo "build.sh: there are uncommitted changes: fine for testing, do not publish it" >&2
fi
echo "$commit" >build_info.txt

# Godot exports scripts that do not compile and still exits with 0.
# The first import of a fresh clone can be slow, so it gets more time here.
IMPORT_TIMEOUT="${IMPORT_TIMEOUT:-240}" tools/test.sh --compile-only \
	|| fail "the check before the export failed, see above"

[ "$1" != android ] || prepare_android_template
godot --headless --path . "${template_args[@]}" "$mode" "$preset" "$out" 2>&1 | tee "$log" \
	|| fail "the export failed"
# Plain ERROR: lines also appear in good Android exports, so only look for this.
! grep -q 'SCRIPT ERROR' "$log" || fail "the export output contains SCRIPT ERROR"
[ -s "$out" ] || fail "the export produced no file"

(cd build && sha256sum "$(basename "$out")" >"$(basename "$out").sha256")
tools/verify_builds.sh "${verify_args[@]}" "$1" || fail "the package did not pass the verification"
cp LICENSE THIRD_PARTY_LICENSES.txt build/
finished=true
echo "build.sh: created $out"
cat "$out.sha256"
[ "$1" != android ] || echo "build.sh: $signing"

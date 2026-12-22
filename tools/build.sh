#!/usr/bin/env bash
# Exports the game. Usage: tools/build.sh android|windows
# Output: build/vortice.apk or build/vortice.exe, plus its .sha256.
#
# Android signing comes only from environment variables:
#   GODOT_ANDROID_KEYSTORE_RELEASE_PATH, _USER and _PASSWORD
# With none of them set, the APK is a debug build signed with a debug key.
# ANDROID_HOME locates the Android SDK (default: /opt/android-sdk).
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
	rm -f "$log"
	[ "$finished" = true ] || rm -f "$out" "$out.sha256"
}

find_aapt2() {
	local build_tools="${ANDROID_HOME:-/opt/android-sdk}/build-tools"
	if [ -d "$build_tools" ]; then
		aapt2="$(find "$build_tools" -name aapt2 | sort -V | tail -1)"
	fi
	[ -n "$aapt2" ] || fail "aapt2 not found in $build_tools, cannot verify the APK; set ANDROID_HOME"
}

verify_apk() {
	local badging line
	badging="$("$aapt2" dump badging "$1")"
	grep -E "^(package|minSdkVersion|targetSdkVersion|uses-permission|native-code)" <<<"$badging" || true
	for line in "minSdkVersion:'35'" "targetSdkVersion:'36'" "native-code: 'arm64-v8a'"; do
		grep -qxF "$line" <<<"$badging" || fail "the APK does not declare $line"
	done
	if grep -q '^uses-permission' <<<"$badging"; then
		fail "the APK requests permissions, and it must request none"
	fi
}

mode="--export-release"
template_args=()
aapt2=""
case "${1:-}" in
	android)
		preset="Android"
		out="build/vortice.apk"
		path="${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-}"
		user="${GODOT_ANDROID_KEYSTORE_RELEASE_USER:-}"
		password="${GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD:-}"
		if [ -z "$path$user$password" ]; then
			mode="--export-debug"
			signing="DEBUG build signed with a debug key: fine for testing, do not publish it"
		elif [ -z "$path" ] || [ -z "$user" ] || [ -z "$password" ]; then
			fail "set all three GODOT_ANDROID_KEYSTORE_RELEASE_{PATH,USER,PASSWORD}, or none"
		else
			[ -f "$path" ] || fail "release keystore not found: $path"
			signing="release build signed with the release key"
		fi
		echo "build.sh: $signing"
		find_aapt2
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

mkdir -p build
touch build/.gdignore
rm -f "$out" "$out.sha256"
finished=false
log="$(mktemp)"
trap cleanup EXIT

# Godot exports scripts that do not compile and still exits with 0.
tools/test.sh --compile-only || fail "the project does not compile"

[ "$1" != android ] || prepare_android_template
godot --headless --path . "${template_args[@]}" "$mode" "$preset" "$out" 2>&1 | tee "$log" \
	|| fail "the export failed"
# Plain ERROR: lines also appear in good Android exports, so only look for this.
! grep -q 'SCRIPT ERROR' "$log" || fail "the export output contains SCRIPT ERROR"
[ -s "$out" ] || fail "the export produced no file"
[ "$1" != android ] || verify_apk "$out"

(cd build && sha256sum "$(basename "$out")" >"$(basename "$out").sha256")
finished=true
echo "build.sh: created $out"
cat "$out.sha256"
[ "$1" != android ] || echo "build.sh: $signing"

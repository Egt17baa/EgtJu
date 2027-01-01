#!/usr/bin/env bash
# Checks the packages in build/ and that no signing material is in the repository.
# Usage: tools/verify_builds.sh [--allow-debug] [--allow-dirty] [android|windows]
# Without a platform it checks both. The packages must come from the current commit.
# --allow-debug accepts a debuggable APK, and --allow-dirty one built with changes
# that were not committed. Never use them for what goes to the players.
# It also looks for the text of GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD, when it is
# set and has 8 characters or more: a shorter one appears everywhere by chance.
set -uo pipefail
cd "$(dirname "$0")/.."

readonly PAGE_SIZE=$((16 * 1024))
# Everything the game needs. Any other packed file is a leak (tests, docs, tools...).
readonly PACKED_FILES='^(LICENSE|THIRD_PARTY_LICENSES\.txt|build_info\.txt|src/.+\.(gdc|gd\.remap|gdshader|gdshaderinc)|assets/.+\.(import|tres\.remap|res)|data/((campaign|texts)_(es|en)|voice_lengths|station|companion)\.json|scenes/.+\.remap|icon\.svg(\.import)?|project\.binary|\.godot/(global_script_class_cache\.cfg|uid_cache\.bin|(exported|imported)/.+))$'
# Development aids that look like files of the game.
readonly AIDS='(^|[/_-])(showcase|play_campaign|triangle_count)'
# Added to the assets by the Android export and by Gradle.
readonly ANDROID_FILES='^(_cl_|assets\.sparsepck|dexopt/baseline\.profm?)$'
readonly KEY_FILES='(\.(keystore|jks|p12|pfx|pem|key|idsig)|export_credentials\.cfg)$'

failures=0
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

ok() { echo "  ok    $*"; }
bad() {
	echo "  FAIL  $*"
	failures=$((failures + 1))
}
# expect DESCRIPTION WANTED GOT
expect() {
	if [ "$2" = "$3" ]; then ok "$1: $3"; else bad "$1: expected '$2', got '$3'"; fi
}
# expect_none DESCRIPTION TEXT: the text must be empty.
expect_none() {
	if [ -z "$2" ]; then ok "$1"; else bad "$1:"$'\n'"$(sed 's/^/          /' <<<"$2" | head -20)"; fi
}
# files_with_password FILE...: the password travels through a pipe, not in the arguments.
files_with_password() {
	grep -laF -f <(printf '%s\n' "$GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD") -- "$@"
}
export -f files_with_password
# check_password DESCRIPTION, with the null-separated files to search in the input.
check_password() {
	local password="${GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD:-}"
	if [ "${#password}" -lt 8 ]; then
		echo "  skip  $1: the password is not set or is too short to look for it"
		return
	fi
	expect_none "$1" "$(xargs -0 bash -c 'files_with_password "$@"' _)"
}
project_setting() { sed -n "s|^$1=\"\?\([^\"]*\)\"\?\$|\1|p" "$2" | head -1; }

version="$(project_setting config/version project.godot)"
name="$(project_setting config/name project.godot)"

check_hash() {
	if (cd build && sha256sum --status -c "$1.sha256" 2>/dev/null); then
		ok "SHA-256: $(cut -d' ' -f1 "build/$1.sha256")"
	else
		bad "the SHA-256 in build/$1.sha256 does not match"
	fi
}

# check_files DIR LIST: the files of the game are all there, and nothing else. LIST has the
# names of everything in the package, and DIR the files.
check_files() {
	local missing
	expect_none "only game files packed" "$(grep -vE "$PACKED_FILES|$ANDROID_FILES" <<<"$2")"
	expect_none "no tests, tools or showcase" "$(grep -E "^(tests|tools|docs|packaging)/|$AIDS" <<<"$2")"
	missing="$(tools/missing_files.py "$1" 2>&1)" || missing="missing_files.py failed: $missing"
	expect_none "the three rooms, models, textures, sounds, scripts and story packed" "$missing"
}

# check_texts DIR: the licenses and the commit, among the files of a package.
check_texts() {
	local file commit head
	for file in LICENSE THIRD_PARTY_LICENSES.txt; do
		if cmp -s "$file" "$1/$file"; then ok "$file packed"; else bad "$file is missing or differs"; fi
	done
	commit="$(cat "$1/build_info.txt" 2>/dev/null)"
	head="$(git rev-parse HEAD)"
	if [ "$allow_dirty" = true ] && [ "$commit" = "$head-dirty" ]; then
		ok "built from $commit; NOT for the players"
	else
		expect "built from the current commit" "$head" "$commit"
	fi
}

# To vibrate, if the player asks for it, and nothing else. Neither asked for nor declared.
check_permissions() {
	expect "permissions, VIBRATE and nothing else" "uses-permission: name='android.permission.VIBRATE'" \
		"$(grep -E '^(uses-)?permission' <<<"$1")"
	expect "permissions in the manifest" 1 "$(grep -cE 'E: (uses-)?permission' <<<"$2")"
}

check_android() {
	local apk="build/vortice.apk" tools badging manifest certs line lib align
	echo "$apk"
	[ -s "$apk" ] || { bad "it does not exist"; return; }
	tools="$(find "${ANDROID_HOME:-/opt/android-sdk}/build-tools" -mindepth 1 -maxdepth 1 2>/dev/null | sort -V | tail -1)"
	for line in aapt2 apksigner zipalign; do
		[ -x "$tools/$line" ] || { bad "$line not found in '$tools'; set ANDROID_HOME"; return; }
	done
	check_hash vortice.apk
	echo "  info  size: $(du -h --apparent-size "$apk" | cut -f1)"
	mkdir "$tmp/apk"
	unzip -qo "$apk" -d "$tmp/apk" || { bad "it cannot be unzipped"; return; }

	badging="$("$tools/aapt2" dump badging "$apk")"
	manifest="$("$tools/aapt2" dump xmltree --file AndroidManifest.xml "$apk")"
	grep -q '^package: ' <<<"$badging" && grep -q 'E: application' <<<"$manifest" \
		|| { bad "the manifest cannot be read"; return; }
	expect "package" "$(project_setting package/unique_name export_presets.cfg)" \
		"$(sed -n "s/^package: name='\([^']*\)'.*/\1/p" <<<"$badging")"
	expect "name" "$name" "$(sed -n "s/^application-label:'\(.*\)'/\1/p" <<<"$badging")"
	expect "versionName" "$version" "$(sed -n "s/^package: .* versionName='\([^']*\)'.*/\1/p" <<<"$badging")"
	expect "versionCode" "$(project_setting version/code export_presets.cfg)" \
		"$(sed -n "s/^package: .* versionCode='\([^']*\)'.*/\1/p" <<<"$badging")"
	expect "minSdk" 35 "$(sed -n "s/^minSdkVersion:'\(.*\)'/\1/p" <<<"$badging")"
	expect "targetSdk" 36 "$(sed -n "s/^targetSdkVersion:'\(.*\)'/\1/p" <<<"$badging")"
	expect "native code" "'arm64-v8a'" "$(sed -n 's/^native-code: //p' <<<"$badging")"
	check_permissions "$badging" "$manifest"
	if grep -qE "^application: .* icon='[^']+\.xml'" <<<"$badging"; then
		ok "adaptive icon"
	else
		bad "the icon is not adaptive"
	fi
	if grep -q '^application-debuggable' <<<"$badging" || grep -qE 'debuggable.*=(true|0xffffffff)' <<<"$manifest"; then
		if [ "$allow_debug" = true ]; then
			ok "debuggable, as a debug build is; NOT for the players"
		else
			bad "android:debuggable is true"
		fi
	else
		ok "not debuggable"
	fi

	if certs="$("$tools/apksigner" verify --print-certs "$apk" 2>"$tmp/apksigner")"; then
		ok "signature: $(sed -n 's/^Signer #1 certificate DN: //p' <<<"$certs")," \
			"certificate SHA-256 $(sed -n 's/^Signer #1 certificate SHA-256 digest: //p' <<<"$certs")"
	else
		bad "the signature is not valid: $(cat "$tmp/apksigner")"
	fi

	if "$tools/zipalign" -c -P 16 4 "$apk"; then
		ok "zipalign: 16 KB pages"
	else
		bad "zipalign: not aligned to 16 KB pages"
	fi
	expect_none "native libraries stored without compression" \
		"$(unzip -v "$apk" 'lib/*' | awk '$NF ~ /\.so$/ && $2 != "Stored" { print $NF }')"
	while IFS= read -r lib; do
		align="$(readelf -lW "$lib" | awk '$1 == "LOAD" { print $NF }' | sort -u)"
		[ -n "$align" ] || bad "$(basename "$lib"): no LOAD segments"
		for line in $align; do
			if [ $((line)) -ge "$PAGE_SIZE" ]; then
				ok "$(basename "$lib"): LOAD segments aligned to $line"
			else
				bad "$(basename "$lib"): LOAD segment aligned to $line, less than 16 KB"
			fi
		done
	done < <(find "$tmp/apk/lib" -name '*.so')

	check_files "$tmp/apk/assets" "$(cd "$tmp/apk/assets" && find . -type f | sed 's|^\./||')"
	check_texts "$tmp/apk/assets"
	expect_none "no keys packed" "$(cd "$tmp/apk" && find . -type f | grep -iE "$KEY_FILES")"
	check_password "no password packed" < <(find "$tmp/apk" -type f -print0)
}

check_windows() {
	local exe="build/vortice.exe" info files
	echo "$exe"
	[ -s "$exe" ] || { bad "it does not exist"; return; }
	check_hash vortice.exe
	echo "  info  size: $(du -h --apparent-size "$exe" | cut -f1)"
	info="$(tools/inspect_exe.py "$exe" --extract "$tmp/exe")" || { bad "it cannot be read"; return; }
	files="$(sed -n 's/^file=//p' <<<"$info")"
	expect "PE machine (x86-64)" 0x8664 "$(sed -n 's/^machine=//p' <<<"$info")"
	expect "PE format (PE32+)" 0x20b "$(sed -n 's/^optional_magic=//p' <<<"$info")"
	expect "name" "$name" "$(sed -n 's/^ProductName=//p' <<<"$info")"
	expect "version" "$version.0" "$(sed -n 's/^FileVersion=//p' <<<"$info")"
	if grep -qx 'project.binary' <<<"$files"; then ok "game embedded"; else bad "no game embedded"; fi
	check_files "$tmp/exe/files" "$files"
	check_texts "$tmp/exe/files"
	check_password "no password packed" < <(printf '%s\0' "$exe")
}

check_repository() {
	echo "repository"
	expect_none "no key files, now or in the history" \
		"$({ git ls-files; git log --all --format= --name-only; } | sort -u | grep -iE "$KEY_FILES")"
	expect_none "no build output" "$(git ls-files | grep -E '^(build|android|\.godot)/|\.(apk|aab|exe)$')"
	expect_none "no private keys or signing settings" \
		"$(git grep -nIE 'BEGIN [A-Z ]*PRIVATE KEY|keystore/(debug|release)[a-z_]*="[^"]+"' -- . ':!tools/verify_builds.sh')"
	check_password "no password" < <(git ls-files -z)
}

allow_debug=false
allow_dirty=false
while [[ "${1:-}" == --* ]]; do
	case "$1" in
		--allow-debug) allow_debug=true ;;
		--allow-dirty) allow_dirty=true ;;
		*) echo "verify_builds.sh: unknown option $1" >&2; exit 2 ;;
	esac
	shift
done
case "${1:-}" in
	android) check_android ;;
	windows) check_windows ;;
	"")
		check_android
		check_windows
		;;
	*)
		echo "Usage: tools/verify_builds.sh [--allow-debug] [--allow-dirty] [android|windows]" >&2
		exit 2
		;;
esac
check_repository

if [ "$failures" -gt 0 ]; then
	echo "verify_builds.sh: $failures checks FAILED" >&2
	exit 1
fi
echo "verify_builds.sh: all checks passed"

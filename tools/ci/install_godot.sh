#!/usr/bin/env bash
# Installs the Godot of the checks: the editor as DIR/godot and the export templates for
# Windows in the user folder of Godot. Usage: tools/ci/install_godot.sh CACHE DIR
# The archives of the official release stay in CACHE, and they are checked every time
# against the SHA-512 in tools/ci/godot.sha512, also when they were already there.
set -euo pipefail

readonly VERSION=4.8-stable
readonly RELEASE="https://github.com/godotengine/godot/releases/download/$VERSION"

[ "$#" -eq 2 ] || { echo "Usage: tools/ci/install_godot.sh CACHE DIR" >&2; exit 2; }
sums="$(cd "$(dirname "$0")" && pwd)/godot.sha512"
mkdir -p "$1" "$2"
cache="$(cd "$1" && pwd)"
dir="$(cd "$2" && pwd)"

# verify FILE NAME: FILE has the SHA-512 written for NAME.
verify() {
	local wanted got
	wanted="$(awk -v name="$2" '$2 == name { print $1 }' "$sums")"
	got="$(sha512sum "$1" | cut -d' ' -f1)"
	[ -n "$wanted" ] && [ "$got" = "$wanted" ]
}

# fetch NAME: leaves in CACHE a checked copy of that file of the release.
fetch() {
	if [ -f "$cache/$1" ] && verify "$cache/$1" "$1"; then
		echo "install_godot.sh: $1 taken from the cache"
		return
	fi
	rm -f "$cache/$1" "$cache/$1.part"
	echo "install_godot.sh: downloading $1"
	curl --fail --silent --show-error --location --proto '=https' --retry 3 \
		--output "$cache/$1.part" "$RELEASE/$1"
	if ! verify "$cache/$1.part" "$1"; then
		rm -f "$cache/$1.part"
		echo "install_godot.sh: $1 does not have the expected SHA-512" >&2
		exit 1
	fi
	mv "$cache/$1.part" "$cache/$1"
}

editor="Godot_v${VERSION}_linux.x86_64.zip"
templates="Godot_v${VERSION}_export_templates.tpz"
fetch "$editor"
fetch "$templates"

unzip -q -o "$cache/$editor" "Godot_v${VERSION}_linux.x86_64" -d "$dir"
mv "$dir/Godot_v${VERSION}_linux.x86_64" "$dir/godot"
# Godot looks for them in a folder named with a dot: 4.8.stable.
installed="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/${VERSION/-/.}"
mkdir -p "$installed"
unzip -q -o -j "$cache/$templates" templates/version.txt \
	templates/windows_release_x86_64.exe templates/windows_release_x86_64_console.exe \
	-d "$installed"
echo "install_godot.sh: Godot $VERSION in $dir"

#!/usr/bin/env bash
# Every folder of assets says where it comes from in its SOURCE.txt, and every one with
# work by others has its LICENSE and its section in THIRD_PARTY_LICENSES.txt.
# Usage: tools/ci/check_licenses.sh [ROOT], by default the root of the repository.
set -uo pipefail
cd "${1:-$(dirname "$0")/../..}" || exit 2

# Our own work, under the license of the game, as in tools/third_party_licenses.gd.
readonly OWN=vortice

failures=0
folders=0
bad() {
	echo "check_licenses.sh: $*" >&2
	failures=$((failures + 1))
}
for folder in assets/*/; do
	folder="${folder%/}"
	[ -d "$folder" ] || continue
	folders=$((folders + 1))
	[ -s "$folder/SOURCE.txt" ] || bad "$folder has no SOURCE.txt"
	[ "$folder" != "assets/$OWN" ] || continue
	[ -s "$folder/LICENSE" ] || bad "$folder has no LICENSE"
	grep -qxF "$folder" THIRD_PARTY_LICENSES.txt || bad "$folder is not in THIRD_PARTY_LICENSES.txt"
done
[ "$folders" -gt 0 ] || bad "no folders in assets"
[ "$failures" -eq 0 ] || exit 1
echo "check_licenses.sh: $folders folders of assets, all in order"

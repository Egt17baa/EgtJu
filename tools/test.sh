#!/usr/bin/env bash
# Imports the project, checks that all of src compiles and runs the tests.
# Usage: tools/test.sh [filter | --compile-only] [--seed=N | --seed=random]
# TEST_PARTS changes in how many processes the whole suite runs (default: 3).
# TEST_TIMEOUT changes the seconds that each process can take (default: 300): only for
# real hangs, as each test has a limit in game time.
# IMPORT_TIMEOUT changes the seconds that the import can take (default: 50).
set -uo pipefail
cd "$(dirname "$0")/.."

work="$(mktemp -d)"
log="$work/all.txt"
trap 'rm -rf "$work"' EXIT

import_timeout="${IMPORT_TIMEOUT:-50}"
test_timeout="${TEST_TIMEOUT:-300}"
timeout "$import_timeout" godot --headless --path . --import >"$log" 2>&1
import_code=$?
if [ "$import_code" -eq 124 ]; then
	cat "$log"
	echo "test.sh: the import took more than $import_timeout s; run it again or raise IMPORT_TIMEOUT" >&2
	exit 1
fi
if [ "$import_code" -ne 0 ] || grep -qE 'SCRIPT ERROR|SHADER ERROR' "$log"; then
	cat "$log"
	echo "test.sh: import failed (exit code $import_code)" >&2
	exit 1
fi

# --fixed-fps runs game time as fast as the CPU allows, with constant deltas.
# The whole suite is shared among several processes; a filter needs only one.
# Each has a user folder of its own, so that they do not touch each other's files.
parts=1
seed=()
rest=()
for arg in "$@"; do
	if [[ "$arg" == --seed=* ]]; then seed=("$arg"); else rest+=("$arg"); fi
done
[ "${#rest[@]}" -eq 0 ] && parts="${TEST_PARTS:-3}"
[[ "$parts" =~ ^[1-9][0-9]*$ ]] || parts=1
pids=()
for ((part = 0; part < parts; part++)); do
	args=("${rest[@]}" "${seed[@]}")
	[ "$parts" -gt 1 ] && args=("--part=$part/$parts" "${seed[@]}")
	mkdir -p "$work/$part"
	XDG_DATA_HOME="$work/$part" timeout "$test_timeout" godot --headless --fixed-fps 60 --path . \
		-s res://tests/run_tests.gd -- "${args[@]}" >"$work/$part.log" 2>&1 &
	pids+=($!)
done
code=0
for part in "${!pids[@]}"; do
	wait "${pids[$part]}"
	part_code=$?
	cat "$work/$part.log"
	[ "$part_code" -eq 0 ] && continue
	code=$part_code
	if [ "$code" -eq 124 ] && grep -q '^RESULT' "$work/$part.log"; then
		echo "test.sh: part $part had its result but did not close in $test_timeout s" >&2
	elif [ "$code" -eq 124 ]; then
		echo "test.sh: part $part did not finish in $test_timeout s" >&2
	fi
done
cat "$work"/*.log >"$log"

if [ "$code" -ne 0 ]; then
	echo "test.sh: tests failed (exit code $code)" >&2
	exit 1
fi
if grep -qE 'SCRIPT ERROR|SHADER ERROR' "$log"; then
	echo "test.sh: the output contains SCRIPT ERROR or SHADER ERROR" >&2
	exit 1
fi
# Godot can exit with 0 without having run anything, so require the summary too.
if [ "$(grep -c '^RESULT: OK' "$log")" -ne "$parts" ]; then
	echo "test.sh: the runner did not finish" >&2
	exit 1
fi
if grep -q '^ERROR:' "$log"; then
	echo "test.sh: warning, the output contains ERROR: lines; check that they are expected" >&2
fi

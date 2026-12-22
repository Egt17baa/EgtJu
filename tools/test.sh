#!/usr/bin/env bash
# Imports the project, checks that all of src compiles and runs the tests.
# Usage: tools/test.sh [filter | --compile-only]
# IMPORT_TIMEOUT changes the seconds that the import can take (default: 50).
set -uo pipefail
cd "$(dirname "$0")/.."

log="$(mktemp)"
trap 'rm -f "$log"' EXIT

import_timeout="${IMPORT_TIMEOUT:-50}"
timeout "$import_timeout" godot --headless --path . --import >"$log" 2>&1
import_code=$?
if [ "$import_code" -eq 124 ]; then
	cat "$log"
	echo "test.sh: the import took more than $import_timeout s; run it again or raise IMPORT_TIMEOUT" >&2
	exit 1
fi
if [ "$import_code" -ne 0 ] || grep -q 'SCRIPT ERROR' "$log"; then
	cat "$log"
	echo "test.sh: import failed (exit code $import_code)" >&2
	exit 1
fi

# --fixed-fps runs game time as fast as the CPU allows, with constant deltas.
timeout 50 godot --headless --fixed-fps 60 --path . -s res://tests/run_tests.gd -- "$@" 2>&1 | tee "$log"
code=${PIPESTATUS[0]}

if [ "$code" -ne 0 ]; then
	echo "test.sh: tests failed (exit code $code)" >&2
	exit 1
fi
if grep -q 'SCRIPT ERROR' "$log"; then
	echo "test.sh: the output contains SCRIPT ERROR" >&2
	exit 1
fi
# Godot can exit with 0 without having run anything, so require the summary too.
if ! grep -q '^RESULT: OK' "$log"; then
	echo "test.sh: the runner did not finish" >&2
	exit 1
fi
if grep -q '^ERROR:' "$log"; then
	echo "test.sh: warning, the output contains ERROR: lines; check that they are expected" >&2
fi

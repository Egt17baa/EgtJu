#!/usr/bin/env bash
# A bot plays the whole story in the real rooms, fighting for real, faster than real time and
# without a window. It is slow for the usual tests: run it before a delivery.
# Usage: tools/play_campaign.sh DIR close|release [--answers=LIST] [--clumsy] [--careless] [--hands=HAND] [--auto-launch] [--hasty] [--plain] [--no-nexo] [--difficulty=0..4] [--language=es|en]
#   DIR         keeps the saved game and the log (campaign.log), so that it can go on later
#   --answers   what it answers to the questions, like stay,hide,fire: each one of stay|go,
#               together|alone, tell|hide, listen|fire and same|other. The ones that are not
#               there, with the first option
#   --clumsy    late, slow and shaky, closer to a person
#   --careless  lets itself be defeated the first time in each combat, to try the retries
#   --hands     left or right: only one finger on the screen. keys_left or keys_right: only
#               the keys of that hand. It moves and launches, and the game does the rest
#   --auto-launch  the setting: then the hand only moves
#   --hasty     with one hand: taps every 0.67 s through the truce, as in the dialogues, until
#               the warning is over
#   --plain     the hangar, the square and the rock are the plain ones of the tests
#   --no-nexo   without the little robot
#   --language  es, by default, or en. The log says which lines have no voice (NO VOICE), no text (NO TEXT)
#               or are cut before their voice ends (CUT)
#   --difficulty  from 0, Fácil, to 4, Difícil. Without it, 2, Medio
# It plays for PART_SECONDS (default: 45), closes the game at the next checkpoint and starts
# it again with "Continuar", PARTS times at most (default: 40). Run it again to go on.
# At the end, or whenever it stops, it says the minutes of each chapter, from the start.
# Exits with 0 once the story is finished, 10 if there is more to play, and 3 if it is stuck.
set -uo pipefail

if [ $# -lt 2 ] || [[ "$2" != @(close|release) ]]; then
	echo "Usage: tools/play_campaign.sh DIR close|release [--answers=LIST] [--clumsy] [--careless] [--hands=HAND] [--auto-launch] [--hasty] [--difficulty=0..4]" >&2
	exit 2
fi
mkdir -p "$1"
out="$(realpath "$1")"
ending="$2"
shift 2
for option in "$@"; do
	[[ "$option" == --hands=@(left|right) ]] && set -- "$@" --touch && break
done
cd "$(dirname "$0")/.."

# Of the last game that was started there.
minutes() {
	awk '/^PART new game/ { delete spent; total = 0 }
		/^STEP [0-9]/ { spent[$2] += $4; total += $4 }
		END { for (i = 1; i in spent; i++) printf "CHAPTER %d  %5.1f min\n", i, spent[i] / 60
			printf "ALL        %5.1f min\n", total / 60 }' "$out/campaign.log" | tee "$out/minutes.txt"
}
trap minutes EXIT

for ((part = 0; part < ${PARTS:-40}; part++)); do
	log="$(mktemp)"
	XDG_DATA_HOME="$out/data" timeout "${PART_TIMEOUT:-300}" godot --headless --fixed-fps 60 --path . \
		res://tools/play_campaign.tscn -- "--ending=$ending" "--budget=${PART_SECONDS:-45}" "$@" >"$log" 2>&1
	code=$?
	grep -E '^(PART|STEP|STUCK|FAILED|FINISHED|SCRIPT ERROR|ERROR|WARNING: Hangar|      )' "$log" | head -200 | tee -a "$out/campaign.log"
	if grep -q 'SCRIPT ERROR' "$log"; then
		echo "play_campaign.sh: the output contains SCRIPT ERROR, see $log" >&2
		exit 1
	fi
	if [ "$code" -ne 10 ]; then
		[ "$code" -eq 0 ] && rm -f "$log" || echo "play_campaign.sh: ended with $code, see $log" >&2
		exit "$code"
	fi
	rm -f "$log"
done
echo "play_campaign.sh: there is more to play; run it again to go on"
exit 10

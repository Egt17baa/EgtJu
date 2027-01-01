class_name BreakTimer
extends RefCounted
## Counts how long they have been playing without a rest. It only counts: BreakKeeper finds the moment to say it.

## A stop this long is a rest: it starts again from nothing.
const REST_SECONDS: float = 300.0

var played: float = 0.0
var _rested: float = 0.0


func play(seconds: float) -> void:
	_rested = 0.0
	played += seconds


## Of a pause, of a menu or of the game being away.
func rest(seconds: float) -> void:
	_rested += seconds
	if _rested >= REST_SECONDS:
		played = 0.0


## If it is time to say it; never with 0 minutes.
func is_due(minutes: int) -> bool:
	return minutes > 0 and played >= minutes * 60.0


## It has been said: the next one, after as long again.
func told() -> void:
	played = 0.0

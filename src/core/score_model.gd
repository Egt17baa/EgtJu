class_name ScoreModel
extends RefCounted
## Score and kill combo.

const COMBO_WINDOW: float = 3.0
const MAX_MULTIPLIER: int = 12
## Absorbs the rounding error of adding up many deltas.
const TIME_EPSILON: float = 0.000001

var score: int = 0
var combo: int = 0

var _since_last_kill: float = 0.0


## Returns the points gained, multiplier included.
func register_kill(points: int) -> int:
	combo += 1
	_since_last_kill = 0.0
	var gained: int = points * multiplier()
	score += gained
	return gained


func multiplier() -> int:
	@warning_ignore("integer_division")
	return clampi(1 + (combo - 1) / 2, 1, MAX_MULTIPLIER)


func tick(delta: float) -> void:
	_since_last_kill += delta
	if _since_last_kill > COMBO_WINDOW + TIME_EPSILON:
		break_combo()


func break_combo() -> void:
	combo = 0

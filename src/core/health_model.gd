class_name HealthModel
extends RefCounted
## Health with a short invulnerability after each hit.

const MAX: float = 100.0
const INVULNERABLE_SECONDS: float = 0.5
## Absorbs the rounding error of adding up many deltas.
const TIME_EPSILON: float = 0.000001

var current: float = MAX

var _invulnerable_time: float = 0.0


## Returns whether the damage was applied.
func damage(amount: float) -> bool:
	if is_nan(amount) or amount <= 0.0 or is_dead() or _invulnerable_time > TIME_EPSILON:
		return false
	current = maxf(current - amount, 0.0)
	_invulnerable_time = INVULNERABLE_SECONDS
	return true


func is_dead() -> bool:
	return current <= 0.0


func tick(delta: float) -> void:
	_invulnerable_time = maxf(_invulnerable_time - delta, 0.0)

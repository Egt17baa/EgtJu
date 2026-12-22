class_name WaveDirector
extends RefCounted
## Decides when each enemy of each wave appears. The first wave starts at once.

const SPAWN_INTERVAL: float = 0.8
const BREAK_SECONDS: float = 3.0
const MAX_ALIVE: int = 8

const MAX_ENEMIES: int = 20
## Absorbs the rounding error of adding up many deltas.
const TIME_EPSILON: float = 0.000001

var wave: int = 1

var _to_spawn: int = enemies_in_wave(1)
var _spawn_cooldown: float = 0.0
var _break_time: float = 0.0


static func enemies_in_wave(n: int) -> int:
	return mini(1 + 2 * n, MAX_ENEMIES)


## Returns how many enemies to create now: 0 or 1. `alive` must include the ones
## created after previous calls.
func tick(delta: float, alive: int) -> int:
	_spawn_cooldown = maxf(_spawn_cooldown - delta, 0.0)
	if _to_spawn == 0:
		if alive > 0:
			_break_time = 0.0
			return 0
		_break_time += delta
		if _break_time < BREAK_SECONDS - TIME_EPSILON:
			return 0
		_break_time = 0.0
		wave += 1
		_to_spawn = enemies_in_wave(wave)
	if alive >= MAX_ALIVE or _spawn_cooldown > TIME_EPSILON:
		return 0
	_to_spawn -= 1
	_spawn_cooldown = SPAWN_INTERVAL
	return 1


## With a single enemy alive and none left to create, its death ends the wave.
func is_last_enemy(alive: int) -> bool:
	return _to_spawn == 0 and alive == 1

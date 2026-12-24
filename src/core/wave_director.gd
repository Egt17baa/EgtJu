class_name WaveDirector
extends RefCounted
## Decides when each enemy of each wave appears, and which one. The first wave starts at
## once.

const SPAWN_INTERVAL: float = 0.8
const BREAK_SECONDS: float = 3.0
const MAX_ALIVE: int = 8
## The robots that walk join from this wave on: one of every so many enemies, the first
## of the wave among them.
const WALKER_WAVE: int = 3
const WALKER_EVERY: int = 3
## Each one takes the room of so many drones, so there are never more than four. It costs
## that much more to draw, too.
const WALKER_ROOM: int = 2

const MAX_ENEMIES: int = 20
## After one of every so many waves there is an upgrade.
const UPGRADE_EVERY: int = 2
## Absorbs the rounding error of adding up many deltas.
const TIME_EPSILON: float = 0.000001

var wave: int = 1
## The last wave of which nobody is left.
var cleared: int = 0
## About the enemy of the last tick() that asked for one.
var next_is_walker: bool = false

var _to_spawn: int = enemies_in_wave(1)
var _spawn_cooldown: float = 0.0
var _break_time: float = 0.0


static func enemies_in_wave(n: int) -> int:
	return mini(1 + 2 * n, MAX_ENEMIES)


static func gives_upgrade(n: int) -> bool:
	return n % UPGRADE_EVERY == 0


## Returns how many enemies to create now: 0 or 1; next_is_walker says which. `alive` must
## include the ones created after previous calls, and `walkers` says how many of them walk.
func tick(delta: float, alive: int, walkers: int = 0) -> int:
	_spawn_cooldown = maxf(_spawn_cooldown - delta, 0.0)
	if _to_spawn == 0:
		if alive > 0:
			_break_time = 0.0
			return 0
		cleared = wave
		_break_time += delta
		if _break_time < BREAK_SECONDS - TIME_EPSILON:
			return 0
		_break_time = 0.0
		wave += 1
		_to_spawn = enemies_in_wave(wave)
	if _spawn_cooldown > TIME_EPSILON:
		return 0
	var room: int = MAX_ALIVE - alive - walkers * (WALKER_ROOM - 1)
	next_is_walker = wave >= WALKER_WAVE and (enemies_in_wave(wave) - _to_spawn) % WALKER_EVERY == 0 \
			and room >= WALKER_ROOM
	if room < 1:
		return 0
	_to_spawn -= 1
	_spawn_cooldown = SPAWN_INTERVAL
	return 1


## With a single enemy alive and none left to create, its death ends the wave.
func is_last_enemy(alive: int) -> bool:
	return _to_spawn == 0 and alive == 1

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
## The ones that ask for another way of playing: from which wave each kind comes, and how many
## of one there can be at once.
const SPECIAL_FROM: Dictionary[StringName, int] = {&"hunter": 4, &"escort": 6, &"sniper": 8}
const SPECIAL_MOST: int = 2
## Which one takes each place of a wave. A second of a kind comes some waves later. None of
## these places is one of a walker.
const SPECIAL_PLACES: Dictionary[int, StringName] = {
	1: &"hunter", 4: &"escort", 7: &"sniper", 10: &"hunter", 13: &"escort", 16: &"sniper"}
const SECOND_PLACE: int = 9
const SECOND_WAVES: int = 2
## After one of every so many waves there is an upgrade.
const UPGRADE_EVERY: int = 2
## Absorbs the rounding error of adding up many deltas.
const TIME_EPSILON: float = 0.000001

var wave: int = 1
## The last wave of which nobody is left.
var cleared: int = 0
## About the enemy of the last tick() that asked for one.
var next_is_walker: bool = false
## Its kind, as GameSession.spawn_enemy() wants it.
var next_kind: StringName = &"drone"

var _to_spawn: int = enemies_in_wave(1)
var _spawn_cooldown: float = 0.0
var _break_time: float = 0.0


static func enemies_in_wave(n: int) -> int:
	return mini(1 + 2 * n, MAX_ENEMIES)


static func gives_upgrade(n: int) -> bool:
	return n % UPGRADE_EVERY == 0


## The special one of that place of a wave, or none.
static func special_at(n: int, place: int) -> StringName:
	var kind: StringName = SPECIAL_PLACES.get(place, &"")
	if kind == &"":
		return &""
	var from: int = SPECIAL_FROM[kind] + (SECOND_WAVES if place >= SECOND_PLACE else 0)
	return kind if n >= from else &""


## Returns how many enemies to create now: 0 or 1; next_kind says which. `alive` must
## include the ones created after previous calls, `walkers` says how many of them take the
## room of a walker, and `specials` how many of each special kind there are.
func tick(delta: float, alive: int, walkers: int = 0, specials: Dictionary = {}) -> int:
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
	var place: int = enemies_in_wave(wave) - _to_spawn
	next_is_walker = wave >= WALKER_WAVE and place % WALKER_EVERY == 0 and room >= WALKER_ROOM
	next_kind = &"walker" if next_is_walker else &"drone"
	var special: StringName = special_at(wave, place)
	# An escort is as large as a walker.
	if special != &"" and specials.get(special, 0) < SPECIAL_MOST and (special != &"escort" or room >= WALKER_ROOM):
		next_kind = special
	if room < 1:
		return 0
	_to_spawn -= 1
	_spawn_cooldown = SPAWN_INTERVAL
	return 1


## With a single enemy alive and none left to create, its death ends the wave.
func is_last_enemy(alive: int) -> bool:
	return _to_spawn == 0 and alive == 1

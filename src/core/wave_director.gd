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
## One of every so many waves is that of a miniboss, alone at first. From the second one on,
## somebody comes with it, each of these in turn.
const BOSS_EVERY: int = 5
const BOSS_COMPANIONS: Array[StringName] = [&"escort", &"hunter", &"sniper"]
## What a special wave can be. One of every so many of the waves without a miniboss is one,
## from this wave on.
const EVENTS: Array[StringName] = [&"low_gravity", &"blackout", &"rain", &"swarm"]
const EVENT_FROM: int = 3
const EVENT_EVERY: int = 3
## A swarm has so many times more, which come sooner.
const SWARM_FACTOR: float = 1.6
const SWARM_INTERVAL: float = 0.5
## From this wave on, what comes in each place of a wave changes from wave to wave and from
## run to run: so many walkers and special ones, from the least to the most.
const VARIED_FROM: int = 11
const VARIED_WALKERS: Vector2i = Vector2i(4, 7)
const VARIED_SPECIALS: Vector2i = Vector2i(4, 6)
const VARIED_MOST_OF_A_KIND: int = 3
## Absorbs the rounding error of adding up many deltas.
const TIME_EPSILON: float = 0.000001

## Special waves and minibosses. Set it before the first tick.
var has_events: bool = false
## Of the place where it goes on: the special waves that suit it, and the kinds that can come,
## as next_kind says them; none for all. A miniboss always can.
var suited: Array[StringName] = EVENTS.duplicate()
var allowed: Array[StringName] = []
## Of the run: what is not the same in all of them comes from it.
var run_seed: int = 0
## Of the current wave: one of EVENTS, or nothing.
var event: StringName = &""
var wave: int = 1
## The last wave of which nobody is left.
var cleared: int = 0
## About the enemy of the last tick() that asked for one.
var next_is_walker: bool = false
## Its kind, as GameSession.spawn_enemy() wants it.
var next_kind: StringName = &"drone"

var _to_spawn: int = enemies_in_wave(1)
## Those that were left in another place, and come before the rest.
var _returning: Array[StringName] = []
var _spawn_cooldown: float = 0.0
var _break_time: float = 0.0
## The latest special wave that there was.
var _last_event: StringName = &""
## Who takes each place of the current wave, if it is not as in every run. Empty if it is.
var _plan: Array[StringName] = []


static func enemies_in_wave(n: int) -> int:
	return mini(1 + 2 * n, MAX_ENEMIES)


static func gives_upgrade(n: int) -> bool:
	return n % UPGRADE_EVERY == 0 or is_boss_wave(n)


static func is_boss_wave(n: int) -> bool:
	return n % BOSS_EVERY == 0


## The special wave that a run has there, or nothing. Never the same as the one before.
static func event_of(of_seed: int, n: int) -> StringName:
	if n < EVENT_FROM or is_boss_wave(n):
		return &""
	# How many of those without a miniboss there were before, from the first that can be.
	@warning_ignore("integer_division")
	var before: int = n - EVENT_FROM - (n / BOSS_EVERY - (EVENT_FROM - 1) / BOSS_EVERY)
	if before % EVENT_EVERY != 0:
		return &""
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = hash([of_seed, &"events"])
	var pick: int = random.randi() % EVENTS.size()
	@warning_ignore("integer_division")
	for i: int in before / EVENT_EVERY:
		pick = (pick + 1 + random.randi() % (EVENTS.size() - 1)) % EVENTS.size()
	return EVENTS[pick]


## The special one of that place of a wave, or none.
static func special_at(n: int, place: int) -> StringName:
	var kind: StringName = SPECIAL_PLACES.get(place, &"")
	if kind == &"":
		return &""
	var from: int = SPECIAL_FROM[kind] + (SECOND_WAVES if place >= SECOND_PLACE else 0)
	return kind if n >= from else &""


## The wave that `wave` says is about to come.
func begin_wave() -> void:
	_returning.clear()
	_plan.clear()
	event = _suited(event_of(run_seed, wave)) if has_events else &""
	_to_spawn = enemies_in_wave(wave)
	if not has_events:
		return
	if is_boss_wave(wave):
		_plan.append(&"miniboss")
		@warning_ignore("integer_division")
		var tier: int = wave / BOSS_EVERY
		if tier > 1:
			_plan.append(BOSS_COMPANIONS[(tier - 2) % BOSS_COMPANIONS.size()])
		_to_spawn = _plan.size()
	elif event == &"swarm":
		_plan.resize(roundi(_to_spawn * SWARM_FACTOR))
		_plan.fill(&"gnat")
		_to_spawn = _plan.size()
	elif wave >= VARIED_FROM:
		_plan = _vary(_to_spawn)


## The run goes on somewhere else and these were alive: they come again there.
func bring_back(kinds: Array[StringName]) -> void:
	_returning.append_array(kinds)


## Returns how many enemies to create now: 0 or 1; next_kind says which. `alive` must
## include the ones created after previous calls, `walkers` says how many of them take the
## room of a walker, and `specials` how many of each special kind there are.
func tick(delta: float, alive: int, walkers: int = 0, specials: Dictionary = {}) -> int:
	_spawn_cooldown = maxf(_spawn_cooldown - delta, 0.0)
	if _to_spawn == 0 and _returning.is_empty():
		if alive > 0:
			_break_time = 0.0
			return 0
		cleared = wave
		_break_time += delta
		if _break_time < BREAK_SECONDS - TIME_EPSILON:
			return 0
		_break_time = 0.0
		wave += 1
		begin_wave()
	if _spawn_cooldown > TIME_EPSILON:
		return 0
	var room: int = MAX_ALIVE - alive - walkers * (WALKER_ROOM - 1)
	if not _returning.is_empty():
		next_kind = _returning[0]
	elif not _plan.is_empty():
		next_kind = _planned(_plan.size() - _to_spawn, room, specials)
	else:
		next_kind = _usual(enemies_in_wave(wave) - _to_spawn, room, specials)
	next_kind = _let_in(next_kind)
	next_is_walker = next_kind == &"walker"
	if room < (WALKER_ROOM if next_is_walker and not allowed.is_empty() else 1):
		return 0
	if _returning.is_empty():
		_to_spawn -= 1
	else:
		_returning.remove_at(0)
	_spawn_cooldown = SWARM_INTERVAL if event == &"swarm" else SPAWN_INTERVAL
	return 1


## How much is left of the break, in seconds; 0 if there is none.
func break_left() -> float:
	return BREAK_SECONDS - _break_time if cleared == wave else 0.0


## The break that there is now lasts at least so long from here on.
func give_time(seconds: float) -> void:
	if cleared == wave:
		_break_time = minf(_break_time, BREAK_SECONDS - seconds)


## The same one, or another one that the place takes and that is not the one before.
func _suited(wanted: StringName) -> StringName:
	if wanted == &"":
		return &""
	if wanted not in suited or wanted == _last_event:
		var others: Array[StringName] = suited.filter(func(one: StringName) -> bool: return one != _last_event)
		if others.is_empty():
			others = suited
		wanted = others[absi(hash([run_seed, wave, &"suited"])) % others.size()] if not others.is_empty() else &""
	if wanted != &"":
		_last_event = wanted
	return wanted


## Where that kind cannot come, a drone or, where they cannot either, the first that can.
func _let_in(kind: StringName) -> StringName:
	if allowed.is_empty() or kind in allowed or kind == &"miniboss":
		return kind
	return &"drone" if &"drone" in allowed else allowed[0]


func _usual(place: int, room: int, specials: Dictionary) -> StringName:
	var is_walker: bool = wave >= WALKER_WAVE and place % WALKER_EVERY == 0 and room >= WALKER_ROOM
	var special: StringName = special_at(wave, place)
	# An escort is as large as a walker.
	if special != &"" and specials.get(special, 0) < SPECIAL_MOST and (special != &"escort" or room >= WALKER_ROOM):
		return special
	return &"walker" if is_walker else &"drone"


func _planned(place: int, room: int, specials: Dictionary) -> StringName:
	var kind: StringName = _plan[place]
	if kind == &"miniboss":
		return kind
	var is_full: bool = specials.get(kind, 0) >= SPECIAL_MOST
	if is_full or (room < WALKER_ROOM and (kind == &"walker" or kind == &"escort")):
		return &"drone"
	return kind


## A wave of this run that is not like the others: a walker first, and the rest anywhere.
func _vary(size: int) -> Array[StringName]:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = hash([run_seed, wave])
	var places: Array[int] = []
	for i: int in range(1, size):
		places.insert(random.randi_range(0, places.size()), i)
	var plan: Array[StringName] = []
	plan.resize(size)
	plan.fill(&"drone")
	plan[0] = &"walker"
	for i: int in random.randi_range(VARIED_WALKERS.x, VARIED_WALKERS.y) - 1:
		plan[places.pop_back()] = &"walker"
	var kinds: Array[StringName] = []
	for kind: StringName in SPECIAL_FROM:
		for i: int in VARIED_MOST_OF_A_KIND:
			kinds.append(kind)
	for i: int in random.randi_range(VARIED_SPECIALS.x, VARIED_SPECIALS.y):
		plan[places.pop_back()] = kinds.pop_at(random.randi_range(0, kinds.size() - 1))
	return plan


## With a single enemy alive and none left to create, its death ends the wave.
func is_last_enemy(alive: int) -> bool:
	return _to_spawn == 0 and alive == 1

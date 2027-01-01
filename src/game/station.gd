class_name Station
extends Node
## The living station of the endless mode: the generator of the place, what feeds it and the
## system that works while it runs. The rules are in PowerGrid, and the numbers of each system in
## StationSystems. It belongs to the EndlessDirector, which says where the game is; the session
## knows nothing about it. Whatever it changes in the game is undone when it stops, with the
## game and with the place.

## The system of the place begins to work: its generator has just been filled, or they are back
## where it was still running.
signal powered(place: StringName)
## It works no more: it ran out, the game ended or they left.
signal unpowered(place: StringName)
## The generator took a piece that was there. charge: from 0 to 1, with it.
signal fed_piece(at: Vector3, charge: float)
signal arc_struck(from: Vector3, to: Vector3)
signal pulsed(at: Vector3, radius: float)
## A piece comes down over that point of the floor.
signal delivered(at: Vector3)

## Between two pieces of the ones that orbit.
const FEED_SECONDS: float = 0.25
const LIGHT_SECONDS: float = 1.0
## Radius of the body of the generator, and where the arcs come out of it.
const SOLID: float = 1.1
const ARC_HEIGHT: float = 3.0
## How much the floor around it can go up or down.
const SLOPE: float = 0.5
## How far it has to be from where the player starts, from each door, from the middle of the
## place and from the way out. Where there is no such place, the one that is the least short of it.
const FROM_START: float = 10.0
const FROM_DOORS: float = 6.0
const FROM_MIDDLE: float = 7.0
const FROM_WAY: float = 3.5
## So much worse than the best one is as good.
const NEARLY: float = 0.9
## Of the good places, how many are compared, by how much of the floor sees them.
const COMPARED: int = 6
## The most places that are looked at: it is done in one tick, on phones too.
const CANDIDATES: int = 400
## From a place that suits it, where the arena has any.
const NEAR_SUITED: float = 1.5
## The least that has to be left of the floor of the miniboss, which needs much more room.
const LEAST_FOR_BOSS: float = 0.85
const WITNESSES: int = 14
const SUPPLY_HEIGHT: float = 9.0
const LIGHT_KINDS: Array[Debris.Kind] = [Debris.Kind.CRATE, Debris.Kind.SCRAP]
const HEAVY_KINDS: Array[Debris.Kind] = [Debris.Kind.CARGO, Debris.Kind.CAR]
## Of what the vortex holds, so much is plenty for the generator: it is worth the way.
const PLENTY: float = 0.5

var session: GameSession
## Of the endless mode: a blackout is one of them.
var events: WaveEvents
var grid: PowerGrid = PowerGrid.new()
var facts: FactLog = FactLog.new()
var memory: StationData = StationData.new()
var systems: StationSystems = StationSystems.load_default()
var generator: Generator = Generator.new()
## Where the generator is now; empty if there is none.
var place: StringName = &""
## The system of the place works.
var is_on: bool = false

var _system: Dictionary = {}
var _at: Vector3 = Vector3.ZERO
var _feed_time: float = 0.0
var _beat: float = 0.0
var _light: float = 0.0
## What can be walked, without the generator, to give it back.
var _grounds: Array[WalkGrid] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = randi()
	generator.name = "Generator"
	add_child(generator)
	generator.fed.connect(_on_fed)
	grid.started.connect(_on_started)
	grid.stopped.connect(_on_stopped)
	session.game_over.connect(func(_score: int, _best: int) -> void:
		if not place.is_empty():
			facts.note(&"run_over", place)
		_rest())
	session.wave_cleared.connect(func(wave: int) -> void:
		if not place.is_empty():
			facts.note(&"wave_cleared", place, &"", wave))


func _exit_tree() -> void:
	leave()


## Another run: every generator is empty.
func begin_run() -> void:
	leave()
	grid.reset()
	facts.clear()


## The game is there, and everybody knows its floor. way_out: the first door, or Vector3.INF.
func settle(id: StringName, way_out: Vector3) -> void:
	leave()
	if systems.of(id).is_empty():
		return
	var ground: WalkGrid = session.ground()
	var spot: Vector3 = choose_spot(ground, session.boss_ground(), session.arena.player_start().origin, session.arena.doors(), way_out, _rng,
			session.arena.generator_spots())
	if not spot.is_finite():
		return
	place = id
	_system = systems.of(id)
	_at = Vector3(spot.x, session.arena.floor_height(spot), spot.z)
	_feed_time = 0.0
	generator.present(_at, middle_of(ground))
	for grid_of: WalkGrid in [ground, session.boss_ground()] as Array[WalkGrid]:
		grid_of.block(_at, SOLID)
		_grounds.append(grid_of)
	session.arena.clear_floor(_at, SOLID + 0.5)
	facts.note(&"entered", place)
	if grid.is_running(place):
		_wake()
	_show()


## Nothing of the station is left here. What each generator has is kept.
func leave() -> void:
	_rest()
	_light = 0.0
	_light_up(0.0)
	for ground: WalkGrid in _grounds:
		ground.unblock()
	_grounds.clear()
	if not place.is_empty():
		generator.stop()
	place = &""
	_system = {}


## What the system of the place is called; empty without a generator.
func system() -> StringName:
	return _system.get("system", &"")


## Somebody is there to fight. The break between waves is no fight.
func is_fighting() -> bool:
	return not (session.is_over or session.is_waiting or session.is_crossing or session.enemies.is_empty())


## The player is being mended.
func is_mending() -> bool:
	return is_on and system() == &"repair" and is_fighting() and session.health.current < HealthModel.MAX


## It lacks charge, and the player carries plenty of it.
func is_hungry() -> bool:
	return not place.is_empty() and not is_on and is_fighting() and session.vortex.model.load_ratio() >= PLENTY


## The generator is taking what the player carries, one piece after another.
func is_feeding() -> bool:
	return not (place.is_empty() or session.is_waiting or session.is_over or session.is_crossing) \
			and generator.covers(session.player.global_position) and _takes(session.vortex.model.heaviest_mass())


func _physics_process(delta: float) -> void:
	if place.is_empty() or session.is_waiting:
		return
	_turn_the_lamps(delta)
	if session.is_over:
		return
	facts.advance(delta)
	if not session.is_crossing:
		_feed(delta)
	if is_fighting():
		grid.advance(place, delta)
		if is_on:
			_work(delta)
	if is_on and session.director.event == &"blackout":
		_hold_the_blackout()
	_show()


func _turn_the_lamps(delta: float) -> void:
	var wanted: float = 1.0 if is_on else 0.0
	if _light != wanted:
		_light = move_toward(_light, wanted, delta / LIGHT_SECONDS)
		_light_up(_light)


func _show() -> void:
	generator.show_state(grid.charge(place), grid.is_running(place), memory.restored(place))


## From who stands in its circle, the heaviest one first.
func _feed(delta: float) -> void:
	_feed_time = maxf(_feed_time - delta, 0.0)
	if _feed_time > 0.0 or not generator.covers(session.player.global_position):
		return
	var mass: float = session.vortex.model.heaviest_mass()
	if not _takes(mass):
		return
	_feed_time = FEED_SECONDS
	_take(session.vortex.give_heaviest())


func _takes(mass: float) -> bool:
	return mass > 0.0 and StationSystems.takes(mass, grid.charge(place), grid.need(place), grid.is_running(place))


## Launched at it. What it has no room for bounces.
func _on_fed(piece: Debris, _position: Vector3) -> void:
	if not place.is_empty() and not session.is_over and grid.charge(place) < 1.0:
		_take(piece)


func _take(piece: Debris) -> void:
	var from: Vector3 = piece.global_position
	grid.feed(place, piece.mass_value)
	generator.swallow(piece)
	fed_piece.emit(from, grid.charge(place))


func _on_started(id: StringName) -> void:
	facts.note(&"powered", id)
	memory.note_powered(id)
	_wake()


func _on_stopped(id: StringName) -> void:
	facts.note(&"unpowered", id)
	_rest()


func _wake() -> void:
	is_on = true
	_beat = 0.0
	if system() == &"weight":
		Enemy.pace = _system["pace"]
	elif system() == &"tide":
		Tide.powered = _system["wait"]
		Tide.blow = _system["damage"]
	powered.emit(place)


func _rest() -> void:
	if not is_on:
		return
	is_on = false
	Enemy.pace = 1.0
	Tide.powered = 0.0
	Tide.blow = 0.0
	unpowered.emit(place)


## The lamps at their best, from 0, as always, to 1.
func _light_up(amount: float) -> void:
	if session != null and is_instance_valid(session.arena):
		session.arena.set_power(amount)


func _hold_the_blackout() -> void:
	session.director.event = &""
	events.finish()
	facts.note(&"blackout_held", place)


func _work(delta: float) -> void:
	if system() == &"repair":
		session.health.heal(_system["health"] * delta)
	if not _system.has("every"):
		return
	_beat = maxf(_beat - delta, 0.0)
	if _beat > 0.0:
		return
	var is_done: bool = true
	match system():
		&"defence":
			is_done = _strike()
		&"supply":
			_deliver()
		&"pulse":
			_push_away()
	if is_done:
		_beat = _system["every"]


## An arc for the nearest enemy that it sees, and rather for one that no dome covers. Returns false if there is none: it waits, ready.
func _strike() -> bool:
	var from: Vector3 = _at + Vector3.UP * ARC_HEIGHT
	var target: Enemy = null
	var reach: float = _system["reach"]
	var least: float = INF
	for enemy: Enemy in session.enemies:
		var distance: float = from.distance_to(enemy.global_position)
		if distance > reach or enemy.health <= 0.0:
			continue
		var worth: float = distance + (reach if Escort.cover_of(session.enemies, enemy, from) != null else 0.0)
		# From its edge: its own body would hide whoever is next to it.
		var side: Vector3 = Vector3(enemy.global_position.x - from.x, 0.0, enemy.global_position.z - from.z)
		var edge: Vector3 = from + side.limit_length(Generator.BODY_RADIUS + 0.15)
		if worth < least and session.ground().sees(edge, enemy.global_position):
			target = enemy
			least = worth
	if target == null:
		return false
	var to: Vector3 = target.global_position
	target.is_plain_blow = true
	target.hit(_system["damage"], from)
	target.is_plain_blow = false
	arc_struck.emit(from, to)
	return true


## Scrap to launch comes down around the player, as the one that comes back does: it hurts nobody.
func _deliver() -> void:
	for i: int in int(_system["light"]) + int(_system["heavy"]):
		var kinds: Array[Debris.Kind] = LIGHT_KINDS if i < int(_system["light"]) else HEAVY_KINDS
		var at: Vector3 = session.ground().sample(_rng, session.player.global_position, _system["near"], _system["far"])
		if at.is_finite():
			session.spawner.drop_at(kinds[_rng.randi() % kinds.size()], at, -1, SUPPLY_HEIGHT)
			delivered.emit(Vector3(at.x, session.arena.floor_height(at), at.z))


## Everybody near the player goes back, and the shots too.
func _push_away() -> void:
	var middle: Vector3 = session.player.vortex_center()
	var reach: float = _system["reach"]
	for enemy: Enemy in session.enemies:
		var way: Vector3 = _away(middle, enemy.global_position)
		if enemy.global_position.distance_to(middle) <= reach:
			enemy.be_pushed(way * _system["push"])
	for shot: Projectile in session.projectiles:
		if shot.global_position.distance_to(middle) <= reach:
			shot.launch(shot.position, _away(middle, shot.global_position))
	pulsed.emit(session.player.global_position, reach)


static func _away(from: Vector3, to: Vector3) -> Vector3:
	var way: Vector3 = Vector3(to.x - from.x, 0.0, to.z - from.z)
	return way.normalized() if way.length() > 0.01 else Vector3.FORWARD


static func middle_of(ground: WalkGrid) -> Vector3:
	var middle: Vector3 = Vector3.ZERO
	for at: Vector3 in ground.free_places:
		middle += at / ground.free_places.size()
	return middle


## Somewhere that cuts no way, out of the fight, of the way out and of who arrives, and that is
## seen from most of the place. Vector3.INF if it fits nowhere.
static func choose_spot(ground: WalkGrid, boss_ground: WalkGrid, start: Vector3, doors: Array[Vector3], way_out: Vector3,
		rng: RandomNumberGenerator, suited: Array[Vector3] = []) -> Vector3:
	var middle: Vector3 = middle_of(ground)
	var ways: PackedVector3Array = []
	var entrances: Array[Vector3] = doors.duplicate()
	if way_out.is_finite():
		entrances.append(way_out)
		ways.append(start)
		ways.append_array(ground.path(start, way_out))
	var spots: Array[Dictionary] = []
	var share: float = minf(float(CANDIDATES) / ground.free_places.size(), 1.0) if suited.is_empty() else 1.0
	for at: Vector3 in ground.free_places:
		if rng.randf() > share or not (suited.is_empty() or suited.any(func(one: Vector3) -> bool: return _flat(one, at) < NEAR_SUITED)):
			continue
		var merit: float = minf(_flat(at, start) / FROM_START, _flat(at, middle) / FROM_MIDDLE)
		for door: Vector3 in entrances:
			merit = minf(merit, _flat(at, door) / FROM_DOORS)
		for i: int in ways.size() - 1:
			merit = minf(merit, _flat(at, Geometry3D.get_closest_point_to_segment(at, ways[i], ways[i + 1])) / FROM_WAY)
		# Of the ones that are good enough, any.
		spots.append({"at": at, "merit": minf(merit, 1.0), "luck": rng.randf()})
	spots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["merit"] > b["merit"] or (a["merit"] == b["merit"] and a["luck"] > b["luck"]))
	var good: Array[Vector3] = []
	var best: float = 0.0
	for spot: Dictionary in spots:
		if good.size() >= COMPARED or spot["merit"] < best * NEARLY:
			break
		if ground.can_stand(spot["at"], SOLID, SLOPE) and _leaves_room(boss_ground, spot["at"]):
			best = maxf(best, spot["merit"])
			good.append(spot["at"])
	return _most_seen(ground, good, rng) if not good.is_empty() else Vector3.INF


static func _leaves_room(boss_ground: WalkGrid, at: Vector3) -> bool:
	var before: int = boss_ground.free_places.size()
	boss_ground.block(at, SOLID)
	var after: int = boss_ground.free_places.size()
	boss_ground.unblock()
	return after >= before * LEAST_FOR_BOSS


static func _most_seen(ground: WalkGrid, spots: Array[Vector3], rng: RandomNumberGenerator) -> Vector3:
	var witnesses: Array[Vector3] = []
	for i: int in WITNESSES:
		witnesses.append(ground.free_places[rng.randi() % ground.free_places.size()] + Vector3.UP * 1.5)
	var best: Vector3 = spots[0]
	var most: int = -1
	for spot: Vector3 in spots:
		var seen: int = witnesses.filter(func(from: Vector3) -> bool:
			return ground.sees(from, spot + Vector3.UP * ARC_HEIGHT)).size()
		if seen > most:
			most = seen
			best = spot
	return best


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

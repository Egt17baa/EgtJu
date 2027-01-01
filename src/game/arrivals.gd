class_name Arrivals
extends RefCounted
## Where each enemy of the endless mode comes from: all around the player, in turns, from
## different heights and, those that walk, also from the doors. Never twice in a row from
## the same place.

## Around the player, all of them as wide.
const SECTORS: int = 8
## From the player, over the floor. Where there is no room that far, from closer.
const NEAREST: float = 13.0
const FURTHEST: float = 26.0
const CLOSEST: float = 9.0
## The further the better, up to here; and what each metre is worth against the room around it.
const FAR_ENOUGH: float = 21.0
const FAR_WORTH: float = 1.0
const CLOSE_EVERY: int = 3
const SAMPLES: int = 96
## From where the last one came, and from those that are there.
const APART: float = 7.0
## What does not walk can come from low; what walks lands, unless it comes from a door.
const FLYING: Array[StringName] = [&"drone", &"gnat", &"sniper"]
const FLYING_HEIGHT: Vector2 = Vector2(3.5, 14.0)
const FALLING_HEIGHT: Vector2 = Vector2(7.0, 14.0)
const DOOR_HEIGHT: float = 2.6
const DOOR_ODDS: float = 0.5
## Of those that come to a place with somewhere high to stand, how many go up there, and how many can be there at once.
const HIGH_ODDS: float = 0.4
const MOST_HIGH: int = 2
## Of the doors of a place, the part that is open on each visit.
const OPEN_DOORS: float = 0.5
## Off the middle of the screen, more than this is out of sight.
const SEEN_ANGLE: float = deg_to_rad(45.0)
## How long who comes from out of sight waits before its first attack: from the edge of the
## screen, and from right behind. Once it has been seen, no longer than the last one.
const GRACE: Vector2 = Vector2(2.0, 3.6)
const SEEN_GRACE: float = 0.5

## Points of the floor. Open ones only; see open_doors().
var doors: Array[Vector3] = []
## The one before, on the floor. Vector3.INF if there is none.
var last: Vector3 = Vector3.INF

## When each sector had its last turn.
var _turns: PackedInt32Array = []
var _count: int = 0


func _init() -> void:
	_turns.resize(SECTORS)


## Another place, or another run.
func forget() -> void:
	last = Vector3.INF
	_turns.fill(0)
	_count = 0


## visit: of that place in this run, from 0. Each visit opens others than the one before.
func open_doors(all: Array[Vector3], of_seed: int, visit: int) -> void:
	var order: Array[Vector3] = all.duplicate()
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = hash([of_seed, &"doors"])
	for i: int in range(order.size() - 1, 0, -1):
		var other: int = random.randi_range(0, i)
		var kept: Vector3 = order[i]
		order[i] = order[other]
		order[other] = kept
	doors.clear()
	var open: int = ceili(order.size() * OPEN_DOORS)
	for i: int in open:
		doors.append(order[(visit * open + i) % order.size()])


## Which one a point is in, seen from the player.
static func sector_of(from: Vector3, at: Vector3) -> int:
	return posmod(floori((atan2(at.x - from.x, at.z - from.z) + PI) / TAU * SECTORS), SECTORS)


## On the floor. Vector3.INF if there is nowhere.
func choose(rng: RandomNumberGenerator, ground: WalkGrid, from: Vector3, others: Array[Enemy], kind: StringName) -> Vector3:
	if kind == &"walker" and not ground.high_places.is_empty() and rng.randf() < HIGH_ODDS:
		var high: Vector3 = _choose_high(rng, ground, from, others)
		if high.is_finite():
			last = high
			return high
	var best: Array[Vector3] = []
	best.resize(SECTORS)
	best.fill(Vector3.INF)
	var merits: PackedFloat32Array = []
	merits.resize(SECTORS)
	merits.fill(-INF)
	for i: int in SAMPLES if not ground.is_empty() else 0:
		var place: Vector3 = ground.free_places[rng.randi() % ground.free_places.size()]
		var merit: float = _merit(place, from, others) + rng.randf() * APART
		var sector: int = sector_of(from, place)
		if merit > merits[sector]:
			merits[sector] = merit
			best[sector] = place
	# From a side without room, as in a narrow place, only now and then.
	var least: float = NEAREST if _count % CLOSE_EVERY != 0 and best.any(func(place: Vector3) -> bool:
		return place.is_finite() and _distance(from, place) >= NEAREST) else 0.0
	var chosen: int = -1
	var start: int = rng.randi() % SECTORS
	for i: int in SECTORS:
		var sector: int = (start + i) % SECTORS
		if best[sector].is_finite() and _distance(from, best[sector]) >= least and (chosen < 0 or _turns[sector] < _turns[chosen]):
			chosen = sector
	if chosen < 0:
		return Vector3.INF
	_count += 1
	_turns[chosen] = _count
	last = best[chosen]
	if kind not in FLYING and rng.randf() < DOOR_ODDS:
		for door: Vector3 in doors:
			var place: Vector3 = ground.nearest(door)
			if sector_of(from, place) == chosen and _distance(from, place) >= least and _merit(place, from, others) > 0.0:
				last = place
	return last


## Up on something, if there is room.
func _choose_high(rng: RandomNumberGenerator, ground: WalkGrid, from: Vector3, others: Array[Enemy]) -> Vector3:
	var best: Vector3 = Vector3.INF
	if others.filter(func(one: Enemy) -> bool: return ground.is_high(one.global_position)).size() >= MOST_HIGH:
		return best
	var highest: float = 0.0
	for i: int in SAMPLES / SECTORS:
		var place: Vector3 = ground.high_places[rng.randi() % ground.high_places.size()]
		var merit: float = _merit(place, from, others)
		if merit > highest:
			highest = merit
			best = place
	return best


## Over the floor.
func height(rng: RandomNumberGenerator, kind: StringName) -> float:
	if kind not in FLYING and doors.any(func(door: Vector3) -> bool: return door.distance_to(last) < 1.5):
		return DOOR_HEIGHT
	var range_of_it: Vector2 = FLYING_HEIGHT if kind in FLYING else FALLING_HEIGHT
	if kind == &"sniper":
		# From higher up, what is on its way down to its post can stop it, too high to be reached.
		range_of_it.y = Sniper.FLY_HEIGHT
	return rng.randf_range(range_of_it.x, range_of_it.y)


## How far from the middle of what the player looks at, over the floor.
static func angle_from(player: Player, at: Vector3) -> float:
	var to: Vector3 = at - player.global_position
	return absf(angle_difference(player.look_yaw, atan2(-to.x, -to.z)))


static func grace_of(angle: float) -> float:
	return 0.0 if angle <= SEEN_ANGLE else remap(angle, SEEN_ANGLE, PI, GRACE.x, GRACE.y)


## -INF where nobody can come from. The more room around it, the better.
func _merit(place: Vector3, from: Vector3, others: Array[Enemy]) -> float:
	var distance: float = _distance(from, place)
	if distance < CLOSEST or distance > FURTHEST or place.distance_to(last) < APART:
		return -INF
	var merit: float = APART + minf(distance, FAR_ENOUGH) * FAR_WORTH
	for other: Enemy in others:
		merit -= maxf(APART - other.global_position.distance_to(place), 0.0)
	return merit


static func _distance(from: Vector3, at: Vector3) -> float:
	return Vector2(at.x - from.x, at.z - from.z).length()

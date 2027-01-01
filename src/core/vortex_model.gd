class_name VortexModel
extends RefCounted
## Rules of the vortex: what orbits, how heavy it is, launching, shielding and overload.

const CAPACITY: float = 100.0
const MAX_ITEMS: int = 24
const OVERLOAD_SECONDS: float = 2.0
const OVERLOAD_DAMAGE: float = 30.0
const LAUNCH_INTERVAL: float = 0.12
## Hits that a piece stops.
const SHIELD_HITS: int = 1

const DAMAGE_PER_MASS: float = 2.0
const FULL_LOAD_SLOWDOWN: float = 0.2
## Absorbs the rounding error of adding up many deltas.
const TIME_EPSILON: float = 0.000001

## Items are dealt out to three tilted rings. The gap between radii keeps the
## rings apart at any time, so each one can turn at its own speed. The tilts keep
## everything within 1 m of the center's height, above the floor.
const RING_RADII: Array[float] = [1.9, 2.5, 3.1]
const RING_TILTS: Array[float] = [0.45, -0.35, 0.2]
const RING_SPEEDS: Array[float] = [2.6, 2.1, 1.7]

## The upgrades of the campaign raise these.
var capacity: float = CAPACITY
var overload_seconds: float = OVERLOAD_SECONDS
var shield_hits: int = SHIELD_HITS
## Pieces per volley.
var launch_count: int = 1

## Mass by id, from oldest to newest.
var _items: Dictionary[int, float] = {}
## Hits that each piece has already stopped, by id.
var _hits: Dictionary[int, int] = {}
var _launch_cooldown: float = 0.0
var _overload_time: float = 0.0
var _has_burst: bool = false


func try_absorb(id: int, mass: float) -> bool:
	if _items.has(id) or _items.size() >= MAX_ITEMS or not is_finite(mass) or mass <= 0.0:
		return false
	_items[id] = mass
	return true


## Takes out the heaviest item. Returns {id, mass, damage}, or {} if it cannot launch yet.
func launch() -> Dictionary:
	if _items.is_empty() or _launch_cooldown > TIME_EPSILON:
		return {}
	_launch_cooldown = LAUNCH_INTERVAL
	return _take_heaviest()


## Takes out up to `launch_count` items at once, from the heaviest, each as launch()
## returns it. Empty if it cannot launch yet.
func launch_volley() -> Array[Dictionary]:
	var shots: Array[Dictionary] = []
	var first: Dictionary = launch()
	if first.is_empty():
		return shots
	shots.append(first)
	while shots.size() < launch_count and not _items.is_empty():
		shots.append(_take_heaviest())
	return shots


## Stops a hit with the lightest item, which is spent after `shield_hits`. Returns its
## id, or -1 if there is none; has_item() tells whether it is still there.
func shield_hit() -> int:
	if _items.is_empty():
		return -1
	var lightest: int = _items.keys()[0]
	for id: int in _items:
		if _items[id] < _items[lightest]:
			lightest = id
	var hits: int = _hits.get(lightest, 0) + 1
	_hits[lightest] = hits
	if hits >= shield_hits:
		remove(lightest)
	return lightest


func has_item(id: int) -> bool:
	return _items.has(id)


func remove(id: int) -> void:
	_items.erase(id)
	_hits.erase(id)
	if load_mass() <= capacity:
		_overload_time = 0.0
		_has_burst = false


func release_all() -> Array[int]:
	var ids: Array[int] = item_ids()
	_items.clear()
	_hits.clear()
	_overload_time = 0.0
	_has_burst = false
	return ids


## Returns true only in the tick in which the vortex bursts. It does not empty it:
## the caller decides what happens to the items.
func tick(delta: float) -> bool:
	_launch_cooldown = maxf(_launch_cooldown - delta, 0.0)
	if load_mass() <= capacity:
		# The capacity may have grown during an overload.
		_overload_time = 0.0
		_has_burst = false
		return false
	if _has_burst:
		return false
	_overload_time += delta
	_has_burst = _overload_time >= overload_seconds - TIME_EPSILON
	return _has_burst


func load_mass() -> float:
	var total: float = 0.0
	for mass: float in _items.values():
		total += mass
	return total


## 1.0 is full capacity; it goes above that when overloaded.
func load_ratio() -> float:
	return load_mass() / capacity


func speed_multiplier() -> float:
	return 1.0 - FULL_LOAD_SLOWDOWN * minf(load_ratio(), 1.0)


func overload_progress() -> float:
	return clampf(_overload_time / overload_seconds, 0.0, 1.0)


## From oldest to newest.
func item_ids() -> Array[int]:
	var ids: Array[int] = []
	ids.assign(_items.keys())
	return ids


## 0 without any.
func heaviest_mass() -> float:
	return _items.values().max() if not _items.is_empty() else 0.0


## Takes out the heaviest item for something else than a launch. Returns its id, or -1 if there
## is none.
func give_heaviest() -> int:
	return _take_heaviest()["id"] if not _items.is_empty() else -1


func _take_heaviest() -> Dictionary:
	var heaviest: int = _items.keys()[0]
	for id: int in _items:
		if _items[id] > _items[heaviest]:
			heaviest = id
	var mass: float = _items[heaviest]
	# By the original capacity: with more of it, the same load must not hit less.
	var damage: float = mass * DAMAGE_PER_MASS * (1.0 + minf(load_mass() / CAPACITY, 1.0))
	remove(heaviest)
	return {"id": heaviest, "mass": mass, "damage": damage}


## Position of item `index` of `count` relative to the center of the vortex.
static func orbit_offset(index: int, count: int, time: float) -> Vector3:
	var rings: int = RING_RADII.size()
	var ring: int = index % rings
	@warning_ignore("integer_division")
	var slot: int = index / rings
	@warning_ignore("integer_division")
	var slots: int = maxi((count - ring + rings - 1) / rings, 1)
	var angle: float = TAU * slot / slots + RING_SPEEDS[ring] * time
	var flat: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * RING_RADII[ring]
	return flat.rotated(Vector3.RIGHT, RING_TILTS[ring])

class_name UpgradeModel
extends RefCounted
## The upgrades of the campaign: which ones the player has and what they are worth.

const IDS: Array[StringName] = [&"capacity", &"wide_magnet", &"double_launch", &"blast",
		&"tough_shield", &"repair", &"fast_legs", &"late_overload"]
const OFFER_SIZE: int = 3
## What each upgrade changes. The values go by level: first without the upgrade, and
## last the cap.
const STATS: Dictionary[StringName, Dictionary] = {
	## Load from which the vortex is overloaded.
	&"capacity": {"upgrade": &"capacity", "values": [VortexModel.CAPACITY, 125.0, 150.0]},
	## Meters. The first one is Vortex.PULL_RADIUS.
	&"pull_radius": {"upgrade": &"wide_magnet", "values": [10.0, 12.5, 15.0]},
	## Pieces per launch.
	&"launch_count": {"upgrade": &"double_launch", "values": [1.0, 2.0]},
	## Meters around a hit in which the rest are hurt too, and which part of its damage
	## they take.
	&"blast_radius": {"upgrade": &"blast", "values": [0.0, 3.0, 4.5]},
	&"blast_ratio": {"upgrade": &"blast", "values": [0.0, 0.3, 0.45]},
	## Shots that each piece stops.
	&"shield_hits": {"upgrade": &"tough_shield", "values": [1.0, 2.0]},
	## Health recovered on taking the upgrade and after each fight.
	&"repair": {"upgrade": &"repair", "values": [0.0, 35.0, 60.0]},
	## Meters per second. The first one is Player.BASE_SPEED.
	&"move_speed": {"upgrade": &"fast_legs", "values": [9.0, 10.0, 11.0]},
	## Time overloaded before the vortex bursts.
	&"overload_seconds": {"upgrade": &"late_overload", "values": [VortexModel.OVERLOAD_SECONDS, 3.0, 4.0]},
}

var _levels: Dictionary[StringName, int] = {}


static func max_level(id: StringName) -> int:
	for stat: StringName in STATS:
		if STATS[stat]["upgrade"] == id:
			return (STATS[stat]["values"] as Array).size() - 1
	return 0


## The most that a stat can reach.
static func cap(stat: StringName) -> float:
	return (STATS[stat]["values"] as Array).back()


## Three different upgrades that can still improve. Fewer only if there are no more,
## which takes many more upgrades than the campaign gives.
func offer(rng: RandomNumberGenerator) -> Array[StringName]:
	var left: Array[StringName] = IDS.filter(
			func(id: StringName) -> bool: return level(id) < max_level(id))
	var offered: Array[StringName] = []
	while offered.size() < OFFER_SIZE and not left.is_empty():
		offered.append(left.pop_at(rng.randi_range(0, left.size() - 1)))
	return offered


## Ignores an unknown upgrade, or one at its cap.
func take(id: StringName) -> void:
	if level(id) < max_level(id):
		_levels[id] = level(id) + 1


func level(id: StringName) -> int:
	return _levels.get(id, 0)


func value(stat: StringName) -> float:
	return STATS[stat]["values"][level(STATS[stat]["upgrade"])]


## Of every upgrade, for restore().
func levels() -> Dictionary[StringName, int]:
	var all: Dictionary[StringName, int] = {}
	for id: StringName in IDS:
		all[id] = level(id)
	return all


## If anything is not valid, it is left without upgrades and returns false.
func restore(data: Dictionary) -> bool:
	_levels.clear()
	if data.size() != IDS.size():
		return false
	for id: StringName in IDS:
		var saved: Variant = data.get(id)
		if not saved is int or saved < 0 or saved > max_level(id):
			_levels.clear()
			return false
		_levels[id] = saved
	return true

class_name PlaceActs
extends RefCounted
## What the story has done in a place, by the names of its acts, and how far those that are seen happening have gone.

## No act takes longer than this.
const LONGEST: float = 12.0

var _names: Array[StringName] = []
## Seconds since each one began. The ones that are not here are over.
var _going: Dictionary[StringName, float] = {}


## Returns false if it was already done.
func begin(act: StringName) -> bool:
	if act in _names:
		return false
	_names.append(act)
	_going[act] = 0.0
	return true


## Only those, and all of them are over.
func restore(acts: Array[StringName]) -> void:
	_names.assign(acts)
	_going.clear()


func has(act: StringName) -> bool:
	return act in _names


## Returns whether anything may have moved.
func advance(delta: float) -> bool:
	if _going.is_empty():
		return false
	for act: StringName in _going.keys() as Array[StringName]:
		_going[act] += delta
		if _going[act] > LONGEST:
			_going.erase(act)
	return true


## From 0 to 1, how far an act has gone, if it takes those seconds.
func part(act: StringName, seconds: float) -> float:
	if act not in _names:
		return 0.0
	return minf(_going[act] / seconds, 1.0) if _going.has(act) else 1.0


## The same, slower at its start and at its end.
func eased(act: StringName, seconds: float) -> float:
	return smoothstep(0.0, 1.0, part(act, seconds))

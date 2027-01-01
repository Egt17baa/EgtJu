class_name FactLog
extends RefCounted
## What has happened in this run, for whoever wants to talk about it: nobody has to listen
## at that moment. Each fact is {id: StringName, place: StringName, who: StringName,
## time: float, amount: float}, and read-only.

signal noted(fact: Dictionary)

## The oldest go first.
const MOST: int = 128

var _facts: Array[Dictionary] = []
var _time: float = 0.0


func note(id: StringName, place: StringName = &"", who: StringName = &"", amount: float = 0.0) -> void:
	if id.is_empty():
		return
	var fact: Dictionary = {"id": id, "place": place, "who": who, "time": _time,
			"amount": amount if is_finite(amount) else 0.0}
	fact.make_read_only()
	_facts.append(fact)
	if _facts.size() > MOST:
		_facts.pop_front()
	noted.emit(fact)


func advance(delta: float) -> void:
	if delta > 0.0 and is_finite(_time + delta):
		_time += delta


## Of the ones still kept. Without a place, anywhere.
func count(id: StringName, place: StringName = &"") -> int:
	return _facts.filter(func(fact: Dictionary) -> bool: return _is(fact, id, place)).size()


## {} if there is none.
func latest(id: StringName, place: StringName = &"") -> Dictionary:
	for i: int in range(_facts.size() - 1, -1, -1):
		if _is(_facts[i], id, place):
			return _facts[i]
	return {}


## For another run: the time starts again too.
func clear() -> void:
	_facts.clear()
	_time = 0.0


func _is(fact: Dictionary, id: StringName, place: StringName) -> bool:
	return fact["id"] == id and (place.is_empty() or fact["place"] == place)

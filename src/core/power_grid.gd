class_name PowerGrid
extends RefCounted
## The generators of the station, one in each place: how full they are and which ones run.
## Each is filled with mass, runs for a while once full, and then is empty again.

signal started(place: StringName)
signal stopped(place: StringName)

## Mass that fills one while no other runs.
const FULL: float = 120.0
const RUN_SECONDS: float = 45.0
## Which part of FULL each other one that runs saves, and the least that is needed.
const HELP: float = 0.15
const LEAST_NEED: float = 0.55
## Absorbs the rounding error of adding up many pieces or deltas.
const EPSILON: float = 0.000001

## From 0 to 1: how full it is or, if it runs, how much it has left. A part and not a mass,
## so that when others start or stop only what is left to fill changes. Without the empty ones.
var _charges: Dictionary[StringName, float] = {}
## Only the ones that run.
var _running: Dictionary[StringName, bool] = {}


## What was used of the mass; 0 if it takes no more. While it runs, it adds time.
func feed(place: StringName, mass: float) -> float:
	if place.is_empty() or not is_finite(mass) or mass <= 0.0:
		return 0.0
	var whole: float = need(place)
	var used: float = minf(mass, (1.0 - charge(place)) * whole)
	if used <= 0.0:
		return 0.0
	_charges[place] = charge(place) + used / whole
	if _charges[place] >= 1.0 - EPSILON:
		_charges[place] = 1.0
		if not is_running(place):
			_running[place] = true
			started.emit(place)
	return used


## Only for the place where the fight is: the others stand still.
func advance(place: StringName, delta: float) -> void:
	if not is_running(place) or not is_finite(delta) or delta <= 0.0:
		return
	_charges[place] -= delta / RUN_SECONDS
	if _charges[place] <= EPSILON:
		_charges.erase(place)
		_running.erase(place)
		stopped.emit(place)


## From 0 to 1; while it runs, what is left.
func charge(place: StringName) -> float:
	return _charges.get(place, 0.0)


func is_running(place: StringName) -> bool:
	return _running.has(place)


## Mass to fill it from empty, with the help of the others that run.
func need(place: StringName) -> float:
	var others: int = _running.size() - (1 if is_running(place) else 0)
	return FULL * maxf(1.0 - HELP * others, LEAST_NEED)


## For another run. It tells nobody, and neither does restore(): ask again after them.
func reset() -> void:
	_charges.clear()
	_running.clear()


## {place: {"charge": float, "running": bool}}, only with what JSON has too.
func to_data() -> Dictionary:
	var data: Dictionary = {}
	for place: StringName in _charges:
		data[String(place)] = {"charge": _charges[place], "running": is_running(place)}
	return data


## Whole or nothing: if anything is not valid, it stays as it was and returns false.
func restore(data: Dictionary) -> bool:
	var charges: Dictionary[StringName, float] = {}
	var running: Dictionary[StringName, bool] = {}
	for place: Variant in data:
		if not (place is String or place is StringName) or place == "" or data[place] is not Dictionary:
			return false
		var state: Dictionary = data[place]
		var saved: Variant = state.get("charge")
		if state.size() != 2 or not (saved is float or saved is int) or state.get("running") is not bool:
			return false
		# One that is full runs, and one that runs has something left. NAN is in no range.
		var is_valid: bool = (saved > 0.0 and saved <= 1.0) if state["running"] else (saved >= 0.0 and saved < 1.0)
		if not is_valid:
			return false
		charges[StringName(place as String)] = saved
		if state["running"]:
			running[StringName(place as String)] = true
	_charges = charges
	_running = running
	return true

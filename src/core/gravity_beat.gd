class_name GravityBeat
extends RefCounted
## When a zone of gravity works: on for some seconds, off for others, and always the same. Both changes are told before
## they happen. Without a time off, it never stops.

## How long it takes to get to all its strength, and to lose it.
const RAMP_SECONDS: float = 0.45

var seconds_on: float
var seconds_off: float
## How long before each change it is told.
var notice: float
var start: float


## start: where in its cycle it is at first. The cycle begins as it goes on.
func _init(on: float = 1.0, off: float = 0.0, told: float = 1.2, at: float = 0.0) -> void:
	seconds_on = maxf(on, RAMP_SECONDS)
	seconds_off = maxf(off, 0.0)
	notice = told
	start = at


func is_steady() -> bool:
	return seconds_off <= 0.0


func is_on(time: float) -> bool:
	return is_steady() or _at(time) < seconds_on


## From 0 to 1.
func strength(time: float) -> float:
	if is_steady():
		return 1.0
	var at: float = _at(time)
	if at < seconds_on:
		return minf(at / RAMP_SECONDS, 1.0)
	return maxf(1.0 - (at - seconds_on) / RAMP_SECONDS, 0.0)


## From 0, nothing is about to change, to 1: now.
func warning(time: float) -> float:
	if is_steady():
		return 0.0
	var at: float = _at(time)
	var left: float = (seconds_on if at < seconds_on else seconds_on + seconds_off) - at
	return clampf(1.0 - left / notice, 0.0, 1.0) if left < notice else 0.0


func _at(time: float) -> float:
	return fposmod(time + start, seconds_on + seconds_off)

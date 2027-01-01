class_name SteadyRate
extends RefCounted
## Whether a phone that was asked for 120 frames a second gives them. If it goes flat out and does not get near, it
## heats up to give 60 with bumps: it is better off with 60 that are all alike. It does not go back by itself, or it
## would come and go: see start().

## What makes it worth it, in frames a second.
const LEAST: float = 90.0
## So long without them, in seconds. A second with them makes up for one without.
const PATIENCE: float = 30.0
## It thinks once in each of these, in seconds.
const WINDOW: float = 1.0

var has_given_up: bool = false

var _time: float = 0.0
var _frames: int = 0
var _short: float = 0.0


## They have asked for it, or something has changed that may make it possible.
func start() -> void:
	has_given_up = false
	_short = 0.0
	forget()


## What it was measuring: there has been a pause.
func forget() -> void:
	_time = 0.0
	_frames = 0


## One more frame, in real seconds. True if it gives up now.
func add(seconds: float) -> bool:
	if has_given_up or seconds > AutoResolution.HITCH:
		return false
	_time += seconds
	_frames += 1
	if _time < WINDOW:
		return false
	_short = _short + _time if _frames / _time < LEAST else maxf(_short - _time, 0.0)
	forget()
	has_given_up = _short >= PATIENCE
	return has_given_up

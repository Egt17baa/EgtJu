class_name AutoResolution
extends RefCounted
## Finds the size in which a computer can draw the place without being late: smaller little by little while it is, and
## larger again, after a while, if there is room. The words are not part of it.
## It looks at the time between frames, not at the one that the graphics say that they take: those of a laptop slow
## down when they have little to do, and then they seem busy when they are not.

const LEAST: float = 0.6
const STEP: float = 0.05
## It thinks once in each of these, in seconds.
const WINDOW: float = 1.0
## Times what a frame should take: from here it is late, and up to there it is not. In between, all stays as it is.
const LATE: float = 1.08
const ON_TIME: float = 1.03
## One slow moment does not count.
const PATIENCE: int = 3
## Calm seconds before it tries a larger one. Each time that it was too much, twice as many.
const REST: float = 15.0
const MOST_REST: float = 240.0
## A frame longer than this is something that loads, in seconds.
const HITCH: float = 0.1
## After so many steps, if each frame does not take this much less, it was not for the size: it goes back.
const TRIAL: int = 3
const GAIN: float = 0.95
## And it does not try again for so long, in seconds.
const GIVE_UP: float = 120.0

## The largest: the one of the quality.
var most: float = 1.0
var scale: float = 1.0

var _time: float = 0.0
var _frames: int = 0
var _late: int = 0
var _calm: float = 0.0
var _rest: float = REST
## Windows left to know if the larger one was too much.
var _trying: int = 0
## Where it began to go down, and how late it was.
var _from: float = 1.0
var _lateness: float = 0.0
var _given_up: float = 0.0


func start(largest: float) -> void:
	most = largest
	scale = largest
	_calm = 0.0
	_rest = REST
	_trying = 0
	_given_up = 0.0
	_lateness = 0.0
	forget()


## What it was measuring: there has been a pause.
func forget() -> void:
	_time = 0.0
	_frames = 0
	_late = 0


## One more frame. True if the size changes. seconds: real ones, since the one before. goal: what it should take.
func add(seconds: float, goal: float) -> bool:
	if seconds > HITCH:
		return false
	_time += seconds
	_frames += 1
	if _time < WINDOW:
		return false
	var ratio: float = _time / _frames / goal
	_given_up = maxf(_given_up - _time, 0.0)
	_time = 0.0
	_frames = 0
	var before: float = scale
	_think(ratio)
	return scale != before


func _think(ratio: float) -> void:
	if ratio > LATE:
		_calm = 0.0
		_be_late(ratio)
		return
	_late = 0
	_lateness = 0.0
	if _trying > 0:
		_trying -= 1
		if _trying == 0:
			_rest = REST
	if ratio > ON_TIME:
		return
	_calm += WINDOW
	if _calm >= _rest and scale < most:
		scale = minf(snappedf(scale + STEP, 0.01), most)
		_calm = 0.0
		_trying = PATIENCE


func _be_late(ratio: float) -> void:
	if _trying > 0:
		_trying = 0
		_rest = minf(_rest * 2.0, MOST_REST)
		_shrink()
		return
	_late += 1
	# On its way down, two of them are enough.
	if _late < (PATIENCE if _lateness == 0.0 else PATIENCE - 1) or _given_up > 0.0:
		return
	_late = 0
	if _lateness == 0.0:
		_from = scale
		_lateness = ratio
	elif scale < _from and (scale <= _from - STEP * (TRIAL - 0.5) or scale <= LEAST) and ratio > _lateness * GAIN:
		scale = _from
		_lateness = 0.0
		_given_up = GIVE_UP
		return
	_shrink()


func _shrink() -> void:
	scale = maxf(snappedf(scale - STEP, 0.01), LEAST)

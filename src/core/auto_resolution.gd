class_name AutoResolution
extends RefCounted
## Finds the size in which a device can draw the place without being late: smaller little by little while it is, and
## larger again, after a while, if there is room. The words are not part of it.
## It looks at the time between frames, not at the one that the graphics say that they take: those of a laptop or of a
## phone slow down when they have little to do, and then they seem busy when they are not.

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
## A larger one that has lasted this long is not too much. What is heavy only now and then shows later than at once.
const PROOF: float = 120.0
## A frame longer than this is something that loads, in seconds.
const HITCH: float = 0.1
## After so many steps, if each frame does not take this much less, it was not for the size: it goes back.
const TRIAL: int = 3
const GAIN: float = 0.95
## And it does not try again for so long, in seconds. Each time that it happens, twice as long.
const GIVE_UP: float = 120.0
const MOST_GIVE_UP: float = 960.0

## The largest: the one of the quality.
var most: float = 1.0
var scale: float = 1.0
## The frames go by steps, as with the pacing of a phone, which shows each one twice if once is too fast for it: a
## smaller size makes no difference until it is enough. Then it goes down to the least one before it judges.
var goes_to_the_end: bool = false

var _time: float = 0.0
var _frames: int = 0
var _late: int = 0
var _calm: float = 0.0
var _rest: float = REST
## Windows left to know if the larger one was too much.
var _trying: int = 0
## Seconds left until the larger one has lasted; 0 if it has, or if none is being proved.
var _proof: float = 0.0
## Where it began to go down, and how late it was.
var _from: float = 1.0
var _lateness: float = 0.0
var _given_up: float = 0.0
var _give_up: float = GIVE_UP


func start(largest: float) -> void:
	most = largest
	scale = largest
	_calm = 0.0
	_rest = REST
	_trying = 0
	_proof = 0.0
	_given_up = 0.0
	_give_up = GIVE_UP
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
	_trying = maxi(_trying - 1, 0)
	if _proof > 0.0:
		_proof -= WINDOW
		if _proof <= 0.0:
			_rest = REST
	if ratio > ON_TIME:
		return
	_calm += WINDOW
	if _calm >= _rest and scale < most:
		scale = minf(snappedf(scale + STEP, 0.01), most)
		_calm = 0.0
		_trying = PATIENCE
		_proof = PROOF


func _be_late(ratio: float) -> void:
	if _trying > 0:
		_trying = 0
		_refute()
		_shrink()
		return
	_late += 1
	# On its way down, two of them are enough.
	if _late < (PATIENCE if _lateness == 0.0 else PATIENCE - 1) or _given_up > 0.0:
		return
	_late = 0
	_refute()
	if _lateness == 0.0:
		_from = scale
		_lateness = ratio
	elif scale < _from and _is_judged() and ratio > _lateness * GAIN:
		scale = _from
		_lateness = 0.0
		_given_up = _give_up
		_give_up = minf(_give_up * 2.0, MOST_GIVE_UP)
		return
	_shrink()


## The last larger one was too much.
func _refute() -> void:
	if _proof > 0.0:
		_proof = 0.0
		_rest = minf(_rest * 2.0, MOST_REST)


func _is_judged() -> bool:
	return scale <= LEAST or not goes_to_the_end and scale <= _from - STEP * (TRIAL - 0.5)


func _shrink() -> void:
	scale = maxf(snappedf(scale - STEP, 0.01), LEAST)

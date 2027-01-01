class_name TimeWarp
extends Node
## Slow motion. It lasts real time and always gives back a scale of 1: when it
## ends, during a pause, on restarting and when it leaves the tree.

const FADE_SECONDS: float = 0.15
## Shorter than this it is only felt, as a blow: nothing is heard to slow down.
const BLINK_SECONDS: float = 0.1

## If there is one now, it is only a blink.
static var is_blink: bool = false

## Without it, time never slows down: see the comfort mode.
var is_allowed: bool = true:
	set(value):
		is_allowed = value
		if not is_allowed and is_active():
			cancel()

var _scale: float = 1.0
var _time_left: float = 0.0


func _process(delta: float) -> void:
	if _time_left <= 0.0:
		return
	_time_left -= RealTime.of(delta)
	if _time_left <= 0.0:
		cancel()
	else:
		# The last bit speeds up instead of jumping.
		RealTime.set_scale(lerpf(1.0, _scale, minf(_time_left / FADE_SECONDS, 1.0)))


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		if is_active():
			RealTime.set_scale(1.0)
	elif what == NOTIFICATION_UNPAUSED:
		if is_active():
			RealTime.set_scale(_scale)


func _exit_tree() -> void:
	cancel()


func is_active() -> bool:
	return _time_left > 0.0


## If there is already one, the one that takes the most time away stays.
func slow(to_scale: float, seconds: float) -> void:
	if not is_allowed:
		return
	if (1.0 - _scale) * maxf(_time_left - FADE_SECONDS, 0.0) > (1.0 - to_scale) * seconds:
		return
	_scale = to_scale
	_time_left = seconds + FADE_SECONDS
	is_blink = seconds < BLINK_SECONDS
	RealTime.set_scale(to_scale)


func cancel() -> void:
	_time_left = 0.0
	is_blink = false
	RealTime.set_scale(1.0)

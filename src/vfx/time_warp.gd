class_name TimeWarp
extends Node
## Slow motion. It lasts real time and always gives back a scale of 1: when it
## ends, during a pause, on restarting and when it leaves the tree.

const FADE_SECONDS: float = 0.15

var _scale: float = 1.0
var _time_left: float = 0.0
## The scale has just changed: the length of this frame still came from the old one.
var _is_fresh: bool = false


func _process(delta: float) -> void:
	if _time_left <= 0.0:
		return
	if _is_fresh:
		_is_fresh = false
		return
	_time_left -= delta / Engine.time_scale
	if _time_left <= 0.0:
		cancel()
	else:
		# The last bit speeds up instead of jumping.
		Engine.time_scale = lerpf(1.0, _scale, minf(_time_left / FADE_SECONDS, 1.0))


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		if is_active():
			Engine.time_scale = 1.0
	elif what == NOTIFICATION_UNPAUSED:
		if is_active():
			_set_scale(_scale)


func _exit_tree() -> void:
	cancel()


func is_active() -> bool:
	return _time_left > 0.0


func slow(to_scale: float, seconds: float) -> void:
	_scale = to_scale
	_time_left = seconds + FADE_SECONDS
	_set_scale(to_scale)


func cancel() -> void:
	_time_left = 0.0
	Engine.time_scale = 1.0


func _set_scale(to_scale: float) -> void:
	Engine.time_scale = to_scale
	_is_fresh = true

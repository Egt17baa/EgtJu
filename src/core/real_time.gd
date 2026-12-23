class_name RealTime
extends RefCounted
## Real seconds, under any slow motion. The engine makes the delta of a frame with the scale
## that it had when the frame began, and a blow changes it in the middle: whoever divided by
## the new one would take one frame for many. So everything that changes the scale does it
## here, and whoever needs real seconds asks here.

static var _changed_at: int = -1
## The scale with which that frame began.
static var _before: float = 1.0


static func set_scale(to: float) -> void:
	var frame: int = Engine.get_process_frames()
	if frame != _changed_at:
		_changed_at = frame
		_before = Engine.time_scale
	Engine.time_scale = to


## The real seconds of a frame, from its delta.
static func of(delta: float) -> float:
	return delta / (_before if Engine.get_process_frames() == _changed_at else Engine.time_scale)

class_name RealTime
extends RefCounted
## Real seconds, under any slow motion. The engine makes the delta of a frame with the scale
## that it had when the frame began, and a blow changes it in the middle: whoever divided by
## the new one would take one frame for many. So everything that changes the scale does it
## here, and whoever needs real seconds asks here.

static var _changed_at: int = -1
## The scale with which that frame began.
static var _before: float = 1.0
## The last frame that has begun to be processed.
static var _begun: int = -1
static var _is_watching: bool = false


static func set_scale(to: float) -> void:
	_watch()
	var frame: int = Engine.get_process_frames()
	if _begun != frame and not Engine.is_in_physics_frame():
		# What is pressed comes before the frame begins, which takes the new scale.
		_changed_at = -1
	elif frame != _changed_at:
		_changed_at = frame
		_before = Engine.time_scale
	Engine.time_scale = to


## The real seconds of a frame, from its delta.
static func of(delta: float) -> float:
	_watch()
	return delta / (_before if Engine.get_process_frames() == _changed_at else Engine.time_scale)


static func _watch() -> void:
	if _is_watching:
		return
	_is_watching = true
	# Whoever asks for the first time is already in it.
	_begun = Engine.get_process_frames()
	(Engine.get_main_loop() as SceneTree).process_frame.connect(func() -> void: _begun = Engine.get_process_frames())

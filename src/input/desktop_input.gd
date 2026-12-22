class_name DesktopInput
extends InputSource
## Keyboard and mouse, or gamepad. The mouse is captured except while paused.

const RADIANS_PER_PIXEL: float = 0.0022
## Turn speed with the right stick fully pushed, in radians per second.
const STICK_LOOK_SPEED: float = 3.4
const ACTIONS: Array[StringName] = [
	&"move_left", &"move_right", &"move_forward", &"move_back",
	&"look_left", &"look_right", &"look_up", &"look_down",
	&"absorb", &"launch",
]

var _mouse_look: Vector2 = Vector2.ZERO
## Physics tick of the last reset.
var _reset_tick: int = -1


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif what == NOTIFICATION_UNPAUSED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null:
		# screen_relative ignores the window scaling, so aiming feels the same at any size.
		_mouse_look += Vector2(motion.screen_relative.x, -motion.screen_relative.y) * RADIANS_PER_PIXEL


func poll(delta: float) -> PlayerIntent:
	var intent: PlayerIntent = PlayerIntent.new()
	intent.move = Input.get_vector(&"move_left", &"move_right", &"move_back", &"move_forward")
	var stick: Vector2 = Input.get_vector(&"look_left", &"look_right", &"look_down", &"look_up")
	# Squared, for fine aiming near the center of the stick.
	intent.look = _mouse_look + stick * stick.length() * STICK_LOOK_SPEED * delta
	intent.absorb = _is_held(&"absorb")
	intent.launch = _is_held(&"launch")
	_mouse_look = Vector2.ZERO
	return intent


func reset() -> void:
	_mouse_look = Vector2.ZERO
	_reset_tick = Engine.get_physics_frames()
	for action: StringName in ACTIONS:
		Input.action_release(action)


## Also true for a press that began and ended since the last tick, unless a reset
## came with it: "just pressed" outlives the release.
func _is_held(action: StringName) -> bool:
	return Input.is_action_pressed(action) or (Input.is_action_just_pressed(action)
			and Engine.get_physics_frames() != _reset_tick)

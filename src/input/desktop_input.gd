class_name DesktopInput
extends InputSource
## Keyboard and mouse, or gamepad. The mouse is captured while the player plays: not
## in a pause nor in a menu.
##
## With one hand it is only the keyboard, or half a gamepad: WASD and the space bar, or the
## arrows and Enter, and the mouse is let go. Both sets work, whichever hand it is. The rest
## is up to Assist.

const RADIANS_PER_PIXEL: float = 0.0022
## Turn speed with the right stick fully pushed, in radians per second.
const STICK_LOOK_SPEED: float = 3.4
const ACTIONS: Array[StringName] = [
	&"move_left", &"move_right", &"move_forward", &"move_back",
	&"look_left", &"look_right", &"look_up", &"look_down",
	&"absorb", &"launch",
	&"one_hand_left", &"one_hand_right", &"one_hand_forward", &"one_hand_back", &"one_hand_launch",
]
## Esc and the tabulator are far from a right hand on the arrows. These two are not, and
## they only count for it. Physical keys, by action.
const RIGHT_KEYS: Dictionary[StringName, Key] = {&"pause": KEY_BACKSPACE, &"skip": KEY_DELETE}
const STICK_AXES: Array[JoyAxis] = [
	JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y,
]
const MAX_GAMEPADS: int = 8

## If the mouse is for aiming, when there is no pause.
var captures_mouse: bool = true:
	set(value):
		captures_mouse = value
		if is_inside_tree() and not get_tree().paused:
			_apply_mouse()

## Last physics tick in which a press from before the reset still counts as "just
## pressed": the engine assigns each press to the tick after it.
var _reset_tick: int = -1


func _ready() -> void:
	_apply_mouse()


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif what == NOTIFICATION_UNPAUSED:
		_apply_mouse()


## The stick turns the camera on every frame, like the mouse, and not in steps.
func _process(delta: float) -> void:
	super(delta)
	if is_one_handed:
		return
	var stick: Vector2 = Input.get_vector(&"look_left", &"look_right", &"look_down", &"look_up")
	# Squared, for fine aiming near the center of the stick.
	# In real time, as the mouse: slow motion must not slow down the aim.
	_add_look(stick * stick.length() * STICK_LOOK_SPEED * delta / Engine.time_scale)


func _unhandled_input(event: InputEvent) -> void:
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and not is_one_handed:
		# screen_relative ignores the window scaling, so aiming feels the same at any size.
		_add_look(Vector2(motion.screen_relative.x, -motion.screen_relative.y) * RADIANS_PER_PIXEL)


## The keys that a right hand has close by, for everything that listens to those actions.
static func map_keys(hands: SettingsData.Hands) -> void:
	for action: StringName in RIGHT_KEYS:
		var event: InputEventKey = InputEventKey.new()
		# Any of them, as in the project settings.
		event.device = -1
		event.physical_keycode = RIGHT_KEYS[action]
		InputMap.action_erase_event(action, event)
		if hands == SettingsData.Hands.RIGHT:
			InputMap.action_add_event(action, event)
	LastInput.skip_key = "Supr" if hands == SettingsData.Hands.RIGHT else "Tab"


func configure(data: SettingsData) -> void:
	super(data)
	if is_inside_tree() and not get_tree().paused:
		_apply_mouse()


func poll(delta: float) -> PlayerIntent:
	var intent: PlayerIntent = _next_intent()
	if is_one_handed:
		intent.move = Input.get_vector(&"one_hand_left", &"one_hand_right", &"one_hand_back", &"one_hand_forward")
		intent.launch = _is_held(&"one_hand_launch")
		return _helped(intent, delta)
	intent.move = Input.get_vector(&"move_left", &"move_right", &"move_back", &"move_forward")
	intent.absorb = _is_held(&"absorb")
	intent.launch = _is_held(&"launch")
	return _helped(intent, delta)


func reset() -> void:
	super()
	_reset_tick = Engine.get_physics_frames() + 1
	for action: StringName in ACTIONS:
		Input.action_release(action)
	# Not now: an event with a newer position may be waiting in the queue, and this
	# one would go after it. If this node is freed first, the call is dropped.
	_restore_sticks.call_deferred()


func _apply_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captures_mouse and not is_one_handed else Input.MOUSE_MODE_VISIBLE


## A stick held still sends no events, so after a reset its actions would stay
## released until it moved. Its real position is known: announce it again.
func _restore_sticks() -> void:
	for device: int in MAX_GAMEPADS:
		for axis: JoyAxis in STICK_AXES:
			var value: float = Input.get_joy_axis(device, axis)
			if not is_zero_approx(value):
				var event: InputEventJoypadMotion = InputEventJoypadMotion.new()
				event.device = device
				event.axis = axis
				event.axis_value = value
				Input.parse_input_event(event)


## Also true for a press that began and ended since the last tick, unless a reset
## came with it: "just pressed" outlives the release.
func _is_held(action: StringName) -> bool:
	return Input.is_action_pressed(action) or (Input.is_action_just_pressed(action)
			and Engine.get_physics_frames() > _reset_tick)

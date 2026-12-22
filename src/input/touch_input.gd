class_name TouchInput
extends InputSource
## Touch controls: a floating joystick on the left half, camera dragging on the
## right half, and two buttons. Each finger keeps the role it got when it landed.
## A thumb on a button also turns the camera, so one can aim while absorbing.
## Coordinates are those of the canvas. TouchControls draws all this.

enum Role {MOVE, LOOK, ABSORB, LAUNCH}

const LOOK_RADIANS_PER_PIXEL: float = 0.005
const JOYSTICK_RADIUS: float = 95.0
const JOYSTICK_DEAD_ZONE: float = 0.12
const ABSORB_RADIUS: float = 82.0
const LAUNCH_RADIUS: float = 68.0
const EDGE_MARGIN: float = 28.0
## How far outside a button a finger may land and still press it.
const TOUCH_SLOP: float = 14.0

var absorb_center: Vector2 = Vector2.ZERO
var launch_center: Vector2 = Vector2.ZERO
var joystick_origin: Vector2 = Vector2.ZERO
## From -1 to 1 on each axis, with y down like the canvas.
var joystick_offset: Vector2 = Vector2.ZERO

var _middle_x: float = 640.0
var _roles: Dictionary[int, Role] = {}
var _look: Vector2 = Vector2.ZERO
## Buttons pressed since the last poll, even if already released.
var _tapped: Dictionary[Role, bool] = {}


## Places the controls for a canvas of this size, inside its safe area.
func set_area(canvas: Vector2, safe: Rect2) -> void:
	_middle_x = canvas.x / 2.0
	absorb_center = safe.end - Vector2.ONE * (EDGE_MARGIN + ABSORB_RADIUS)
	launch_center = absorb_center + Vector2(-125.0, -125.0)


func is_held(role: Role) -> bool:
	return _roles.values().has(role)


func poll(_delta: float) -> PlayerIntent:
	var intent: PlayerIntent = PlayerIntent.new()
	if joystick_offset.length() > JOYSTICK_DEAD_ZONE:
		intent.move = Vector2(joystick_offset.x, -joystick_offset.y)
	intent.look = _look
	intent.absorb = is_held(Role.ABSORB) or _tapped.has(Role.ABSORB)
	intent.launch = is_held(Role.LAUNCH) or _tapped.has(Role.LAUNCH)
	_look = Vector2.ZERO
	_tapped.clear()
	return intent


func reset() -> void:
	_roles.clear()
	_tapped.clear()
	_look = Vector2.ZERO
	joystick_offset = Vector2.ZERO


## Releases and drags come first through here: if a menu consumed them, the
## control would stay stuck.
func _input(event: InputEvent) -> void:
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch != null and not touch.pressed:
		_release(touch.index)
	var drag: InputEventScreenDrag = event as InputEventScreenDrag
	if drag != null:
		_drag(drag)


## Presses only count if no menu used them.
func _unhandled_input(event: InputEvent) -> void:
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch != null and touch.pressed:
		_press(touch.index, touch.position)


func _press(index: int, position: Vector2) -> void:
	# In case its release never arrived.
	_release(index)
	if position.distance_to(absorb_center) <= ABSORB_RADIUS + TOUCH_SLOP:
		_roles[index] = Role.ABSORB
		_tapped[Role.ABSORB] = true
	elif position.distance_to(launch_center) <= LAUNCH_RADIUS + TOUCH_SLOP:
		_roles[index] = Role.LAUNCH
		_tapped[Role.LAUNCH] = true
	elif position.x >= _middle_x:
		_roles[index] = Role.LOOK
	elif not is_held(Role.MOVE):
		_roles[index] = Role.MOVE
		joystick_origin = position


func _release(index: int) -> void:
	if _roles.get(index, -1) == Role.MOVE:
		joystick_offset = Vector2.ZERO
	_roles.erase(index)


func _drag(event: InputEventScreenDrag) -> void:
	if not _roles.has(event.index):
		return
	if _roles[event.index] == Role.MOVE:
		joystick_offset = ((event.position - joystick_origin) / JOYSTICK_RADIUS).limit_length()
	else:
		_look += Vector2(event.relative.x, -event.relative.y) * LOOK_RADIANS_PER_PIXEL

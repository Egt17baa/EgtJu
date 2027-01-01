class_name TouchInput
extends InputSource
## Touch controls. With both hands: a floating joystick on one half, camera dragging on the
## other half, and two buttons. Each finger keeps the role it got when it landed.
## A thumb on a button also turns the camera, so one can aim while absorbing.
##
## With one hand there are no halves nor buttons: dragging anywhere is the joystick, and a
## short tap anywhere launches. The rest is up to Assist.
##
## Coordinates are those of the canvas. TouchControls draws all this.

enum Role {MOVE, LOOK, ABSORB, LAUNCH}

## Of the canvas. With the usual view, what is in the middle goes by at three times the pace of the finger.
const LOOK_RADIANS_PER_PIXEL: float = 0.004
const JOYSTICK_RADIUS: float = 95.0
const JOYSTICK_DEAD_ZONE: float = 0.12
const ABSORB_RADIUS: float = 82.0
const LAUNCH_RADIUS: float = 68.0
const EDGE_MARGIN: float = 28.0
## How far outside a button a finger may land and still press it.
const TOUCH_SLOP: float = 14.0
## From ABSORBER to LANZAR. The larger they are, the more one goes above the other: aside,
## it would get into the middle of the screen.
const BUTTON_OFFSET: Vector2 = Vector2(-125.0, -125.0)
const STEEPEST: float = deg_to_rad(35.0)

# With one hand. A canvas unit is about 0.6 dp.
## How far a finger can go and still be tapping: 24 dp, three times what Android allows, as
## a hand that shakes needs. It is a quarter of the way to running.
const TAP_SLOP: float = 40.0
## A finger down for longer than this is resting. Android already takes 0.4 s for a long
## press; here that means nothing else, so there is time for a slow finger.
const TAP_SECONDS: float = 0.7
## In such an instant nobody walks anywhere, so a finger that slips is still a tap.
const QUICK_SECONDS: float = 0.2
const QUICK_SLOP: float = 80.0
## After resting that long, less is enough to walk: slowly, then.
const REST_SLOP: float = 20.0
## While a finger that drags moves the player, another one only takes its place if it goes
## this far. From one that has only slid a little, as a palm does, it takes it at once.
const TAKEOVER: float = 70.0
## In a fight, the player goes on walking this long after the finger is lifted, and while it
## taps: the same finger does both, and standing still to launch would be a sentence.
const COAST_SECONDS: float = 0.5

var absorb_center: Vector2 = Vector2.ZERO
var launch_center: Vector2 = Vector2.ZERO
var absorb_radius: float = ABSORB_RADIUS
var launch_radius: float = LAUNCH_RADIUS
var joystick_origin: Vector2 = Vector2.ZERO
## From -1 to 1 on each axis, with y down like the canvas.
var joystick_offset: Vector2 = Vector2.ZERO

var _canvas: Vector2 = Vector2(1280, 720)
var _safe: Rect2 = Rect2(0, 0, 1280, 720)
var _button_scale: float = 1.0
var _is_swapped: bool = false
var _roles: Dictionary[int, Role] = {}
## Buttons pressed since the last poll, even if already released.
var _tapped: Dictionary[Role, bool] = {}
## With one hand, all of them, by index, from the first to land.
var _fingers: Dictionary[int, Finger] = {}
## The finger that moves the player, or -1.
var _mover: int = -1
## How they were walking when the finger was lifted, and for how much longer.
var _coast: Vector2 = Vector2.ZERO
var _coast_seconds: float = 0.0


## Places the controls for a canvas of this size, inside its safe area.
func set_area(canvas: Vector2, safe: Rect2) -> void:
	_canvas = canvas
	_safe = safe
	absorb_radius = ABSORB_RADIUS * _button_scale
	launch_radius = LAUNCH_RADIUS * _button_scale
	absorb_center = safe.end - Vector2.ONE * (EDGE_MARGIN + absorb_radius)
	var growth: float = sqrt(clampf(inverse_lerp(1.0, SettingsData.MAX_BUTTON_SCALE, _button_scale), 0.0, 1.0))
	launch_center = absorb_center + (BUTTON_OFFSET * _button_scale).rotated(STEEPEST * growth)
	if _is_swapped:
		absorb_center.x = safe.position.x + safe.end.x - absorb_center.x
		launch_center.x = safe.position.x + safe.end.x - launch_center.x


func configure(data: SettingsData) -> void:
	super(data)
	_button_scale = data.button_scale
	_is_swapped = data.swap_sides
	set_area(_canvas, _safe)


func is_held(role: Role) -> bool:
	if is_one_handed:
		return role == Role.MOVE and _mover != -1
	return _roles.values().has(role)


func poll(delta: float) -> PlayerIntent:
	var intent: PlayerIntent = _next_intent()
	for finger: Finger in _fingers.values() as Array[Finger]:
		# Of real time: slow motion does not make a finger any slower.
		finger.seconds += RealTime.of(delta)
	if is_one_handed:
		_go_on(RealTime.of(delta))
	if joystick_offset.length() > JOYSTICK_DEAD_ZONE:
		intent.move = Vector2(joystick_offset.x, -joystick_offset.y)
	elif _coast_seconds > 0.0:
		intent.move = Vector2(_coast.x, -_coast.y)
	intent.absorb = is_held(Role.ABSORB) or _tapped.has(Role.ABSORB)
	intent.launch = is_held(Role.LAUNCH) or _tapped.has(Role.LAUNCH)
	_tapped.clear()
	return _helped(intent, delta)


func reset() -> void:
	super()
	_roles.clear()
	_tapped.clear()
	_fingers.clear()
	_mover = -1
	_coast_seconds = 0.0
	joystick_offset = Vector2.ZERO


## Releases and drags come first through here: if a menu consumed them, the
## control would stay stuck.
func _input(event: InputEvent) -> void:
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch != null and not touch.pressed:
		if is_one_handed:
			_lift(touch.index, touch.position, touch.canceled)
		else:
			_release(touch.index)
	var drag: InputEventScreenDrag = event as InputEventScreenDrag
	if drag != null:
		if is_one_handed:
			_slide(drag.index, drag.position)
		else:
			_drag(drag)


## Presses only count if no menu used them.
func _unhandled_input(event: InputEvent) -> void:
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch != null and touch.pressed:
		if is_one_handed:
			# In case its release never arrived.
			_lift(touch.index, touch.position, true)
			_fingers[touch.index] = Finger.new(touch.position)
		else:
			_press(touch.index, touch.position)


func _press(index: int, position: Vector2) -> void:
	# In case its release never arrived.
	_release(index)
	if position.distance_to(absorb_center) <= absorb_radius + TOUCH_SLOP:
		_roles[index] = Role.ABSORB
		_tapped[Role.ABSORB] = true
	elif position.distance_to(launch_center) <= launch_radius + TOUCH_SLOP:
		_roles[index] = Role.LAUNCH
		_tapped[Role.LAUNCH] = true
	elif (position.x >= _canvas.x / 2.0) != _is_swapped:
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
		_add_look(Vector2(event.relative.x, -event.relative.y) * LOOK_RADIANS_PER_PIXEL)


# ---- With one hand

func _slide(index: int, position: Vector2) -> void:
	if not _fingers.has(index):
		return
	var finger: Finger = _fingers[index]
	finger.position = position
	var far: float = finger.start.distance_to(position)
	finger.farthest = maxf(finger.farthest, far)
	finger.has_pushed = finger.has_pushed or far > TAP_SLOP
	# A rest long enough is no longer a tap: from then on, a small push is for walking slowly.
	if finger.has_pushed or (finger.seconds > TAP_SECONDS and far > REST_SLOP and not finger.was_replaced):
		finger.is_dragging = true
	if finger.is_dragging and index != _mover and _can_take_over(finger, far):
		_mover = index
	if index == _mover:
		finger.was_mover = true
		_point_joystick()


func _can_take_over(finger: Finger, far: float) -> bool:
	if _mover == -1:
		return true
	return not finger.was_mover and (far > TAKEOVER or (finger.has_pushed and not _fingers[_mover].has_pushed))


## is_canceled: the system says that it was no finger, but a palm or a gesture.
func _lift(index: int, position: Vector2, is_canceled: bool) -> void:
	if not _fingers.has(index):
		return
	var finger: Finger = _fingers[index]
	_fingers.erase(index)
	var far: float = maxf(finger.farthest, finger.start.distance_to(position))
	if not is_canceled and finger.seconds <= TAP_SECONDS \
			and far <= (QUICK_SLOP if finger.seconds <= QUICK_SECONDS else TAP_SLOP):
		_tapped[Role.LAUNCH] = true
	if index != _mover:
		return
	_mover = -1
	if not is_canceled and assist != null and assist.is_in_a_fight() and joystick_offset.length() > JOYSTICK_DEAD_ZONE:
		_coast = joystick_offset
		_coast_seconds = COAST_SECONDS
	joystick_offset = Vector2.ZERO
	# Another one that was dragging has to do it again, from where it is: it may be a palm, or
	# one whose release never arrived.
	for other: Finger in _fingers.values() as Array[Finger]:
		if other.is_dragging:
			other.start = other.position
			other.is_dragging = false
			other.has_pushed = false
			other.was_mover = false
			other.was_replaced = true


## A finger that may still be a tap keeps them walking.
func _go_on(seconds: float) -> void:
	if _coast_seconds <= 0.0:
		return
	_coast_seconds -= seconds
	if _mover != -1 or not assist.is_in_a_fight():
		_coast_seconds = 0.0
		return
	for finger: Finger in _fingers.values() as Array[Finger]:
		if finger.seconds <= TAP_SECONDS:
			_coast_seconds = COAST_SECONDS
		elif finger.seconds - seconds <= TAP_SECONDS:
			# It rests: the way to stop. A palm that was there before says nothing.
			_coast_seconds = 0.0


## Its center follows the finger, so that turning back is always at hand.
func _point_joystick() -> void:
	var finger: Finger = _fingers[_mover]
	var offset: Vector2 = finger.position - finger.start
	if offset.length() > JOYSTICK_RADIUS:
		offset = offset.limit_length(JOYSTICK_RADIUS)
		finger.start = finger.position - offset
	joystick_origin = finger.start
	joystick_offset = offset / JOYSTICK_RADIUS


## One that is on the screen, with one hand.
class Finger extends RefCounted:
	## Of the joystick too, if it drags.
	var start: Vector2
	var position: Vector2
	var farthest: float = 0.0
	var seconds: float = 0.0
	var is_dragging: bool = false
	## It has gone further than a tap or a palm would.
	var has_pushed: bool = false
	var was_mover: bool = false
	## Another one was in charge while it dragged.
	var was_replaced: bool = false

	func _init(at: Vector2) -> void:
		start = at
		position = at

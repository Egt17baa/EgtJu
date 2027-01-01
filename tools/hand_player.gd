class_name HandPlayer
extends BotInput
## Plays with one hand for tools/play_campaign.gd. It decides where to go as BotInput does,
## but it is not an input source: it only sends the events of one finger, or of the keys
## that one hand reaches, and the real controls of the game do the rest. It neither aims nor
## absorbs, which cannot be done with them.

## Between two taps, or two presses, and how long each one is: what a person does without
## hurry. Between them the finger has to leave the screen.
const PRESS_TICKS: int = 5
const REST_TICKS: int = 7
## Slower, for who asks for it.
const SLOW_REST_TICKS: int = 14
## After so many launches in a row, it moves for a while.
const SERIES: int = 4
const MOVE_TICKS: int = 30
## In units of the canvas: how fast the thumb slides, in each tick, and how much it shakes.
const THUMB_SPEED: float = 16.0
const THUMB_SHAKE: float = 4.0
const REACH: float = 95.0
const LATE_TICKS: int = 18
const KEYS: Dictionary[bool, Array] = {
	true: [KEY_A, KEY_D, KEY_W, KEY_S, KEY_SPACE],
	false: [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_ENTER],
}

var is_left: bool = true
var is_touch: bool = true
var is_clumsy: bool = false
## Only stands there.
var is_idle: bool = false
## Leaves it to the game while there are enemies.
var never_launches: bool = false
## If not 0, it does nothing but tap, once in so many ticks: as who hurries what is being said.
var steady_ticks: int = 0
var taps: int = 0
## Where it goes back to when it has nobody in sight: nobody will come to who does not move.
var post: Vector3 = Vector3.INF

var _facing: float = 0.0
var _late: Array[PlayerIntent] = []
var _ticks: int = 0
var _is_pressing: bool = false
var _series: int = 0
var _move_ticks: int = 0
var _is_down: bool = false
var _start: Vector2 = Vector2.ZERO
var _at: Vector2 = Vector2.ZERO
var _held: Dictionary[int, bool] = {}


func accept_key() -> Key:
	return KEYS[is_left][4]


func side_key() -> Key:
	return KEYS[is_left][1]


## One tick of the game. can_play: they have the control.
func play(delta: float, can_play: bool) -> void:
	if can_play and steady_ticks > 0:
		_tap_steadily()
		return
	if not can_play or is_idle:
		let_go()
		return
	if never_launches and vortex.model.item_ids().size() <= vortex.model.launch_count:
		# The game keeps these: it is time to get more, as when the glove is empty.
		_launching = false
	var wish: PlayerIntent = poll(delta)
	if is_clumsy:
		_late.append(wish)
		wish = _late.pop_front() if _late.size() > LATE_TICKS else PlayerIntent.new()
	var wants_launch: bool = wish.launch and not (never_launches and not session.enemies.is_empty())
	_ticks -= 1
	_move_ticks -= 1
	if is_touch:
		_play_finger(wish.move, wants_launch)
	else:
		_play_keys(wish.move, wants_launch)


func let_go() -> void:
	if _is_down:
		_touch(false)
	for key: int in _held:
		if _held[key]:
			_key(key as Key, false)
	_held.clear()
	_late.clear()
	_is_pressing = false
	_ticks = 0


func _tap_steadily() -> void:
	_ticks -= 1
	if _is_pressing and _ticks <= steady_ticks - PRESS_TICKS:
		if is_touch:
			_touch(false)
		else:
			_hold(accept_key(), false)
		_is_pressing = false
	if _ticks > 0:
		return
	let_go()
	if is_touch:
		_at = _home()
		_touch(true)
	else:
		_hold(accept_key(), true)
	taps += 1
	_is_pressing = true
	_ticks = steady_ticks


## The same finger drags to move and taps to launch, so it cannot do both at once.
func _play_finger(move: Vector2, wants_launch: bool) -> void:
	if _is_pressing:
		if _ticks <= 0:
			_touch(false)
			_is_pressing = false
			_ticks = SLOW_REST_TICKS if is_clumsy else REST_TICKS
			_series += 1
			if _series >= SERIES:
				_series = 0
				_move_ticks = MOVE_TICKS
		return
	if wants_launch and _move_ticks <= 0:
		if _is_down:
			# It has to be lifted first.
			_touch(false)
			_ticks = REST_TICKS
		elif _ticks <= 0:
			_at = _home()
			_touch(true)
			taps += 1
			_is_pressing = true
			_ticks = PRESS_TICKS
		return
	if move == Vector2.ZERO:
		if _is_down:
			_touch(false)
			_ticks = REST_TICKS
		return
	if not _is_down:
		if _ticks <= 0:
			_at = _home()
			_start = _at
			_touch(true)
		return
	var shake: Vector2 = Vector2(sin(_time * 31.0), cos(_time * 23.0)) * THUMB_SHAKE
	var wanted: Vector2 = _start + Vector2(move.x, -move.y) * REACH + shake
	var before: Vector2 = _at
	_at = _at.move_toward(wanted, THUMB_SPEED)
	var event: InputEventScreenDrag = InputEventScreenDrag.new()
	event.position = get_tree().root.get_final_transform() * _at
	event.relative = _at - before
	_send(event)


## The keys of moving go down by the nearest of eight directions.
func _play_keys(move: Vector2, wants_launch: bool) -> void:
	var keys: Array = KEYS[is_left]
	var way: Vector2 = Vector2.from_angle(snappedf(move.angle(), PI / 4.0)) if move != Vector2.ZERO else Vector2.ZERO
	for i: int in 4:
		var axis: float = way.x if i < 2 else way.y
		_hold(keys[i], axis < -0.3 if i in [0, 3] else axis > 0.3)
	if _is_pressing:
		if _ticks <= 0:
			_hold(keys[4], false)
			_is_pressing = false
			_ticks = SLOW_REST_TICKS if is_clumsy else REST_TICKS
	elif wants_launch and _ticks <= 0:
		_hold(keys[4], true)
		taps += 1
		_is_pressing = true
		_ticks = PRESS_TICKS


func _hold(key: Key, pressed: bool) -> void:
	if _held.get(key, false) != pressed:
		_held[key] = pressed
		_key(key, pressed)


## Where the thumb of that hand lands.
func _home() -> Vector2:
	var canvas: Vector2 = get_tree().root.get_visible_rect().size
	return Vector2(canvas.x * (0.2 if is_left else 0.8) + randf_range(-40, 40), canvas.y * 0.65 + randf_range(-40, 40))


func _touch(pressed: bool) -> void:
	_is_down = pressed
	touch_at(_at, pressed)


func touch_at(at: Vector2, pressed: bool) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.position = get_tree().root.get_final_transform() * at
	event.pressed = pressed
	_send(event)


static func _key(key: Key, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	_send(event)


static func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


# ---- What to do: BotInput, which would turn first, walks there from where it looks

func _look_at(_intent: PlayerIntent, at: Vector3, _pitch: float, _delta: float) -> void:
	_facing = Assist.angles_to(player.global_position, at).x


func _gather(intent: PlayerIntent, delta: float) -> void:
	super(intent, delta)
	if intent.move.y > 0.0:
		intent.move = intent.move.rotated(angle_difference(player.look_yaw, _facing))


## It taps when it sees something in the crosshair.
func _attack(intent: PlayerIntent, _delta: float) -> void:
	intent.move = _weave()
	if post.is_finite() and vortex.clear_target() == null:
		var yaw: float = Assist.angles_to(player.global_position, post).x
		intent.move = Vector2.UP.rotated(PI + angle_difference(player.look_yaw, yaw))
	intent.launch = vortex.clear_target() != null or (vortex.target_provider.call() as Array).is_empty()

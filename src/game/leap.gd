class_name Leap
extends Errand
## Leaps from one slab to the next one: they step on a circle, the floor lets go of them, and they
## cross by themselves. There is no right moment and nothing to fall into: in the air they only
## steer a little, for fun, and they always come down within the other circle. The view never
## leans: height is told by what is left below, and by how the weight comes back at once.

## Something else holds them no longer, or holds them again. See `held`.
signal floated(is_on: bool)

const RADIUS: float = 3.0
const FILL_SECONDS: float = 1.0
## The height of a leap for each metre that it crosses, and its limits.
const HEIGHT: float = 0.3
const HEIGHTS: Vector2 = Vector2(4.5, 7.5)
## Moments of the leap, as parts of it: the highest one, and the one in which they weigh again.
const TOP: float = 0.5
const FALLS: float = 0.84
## Of its height, what is left then.
const FALLS_FROM: float = 0.74
## To each side of the way, in metres, and how fast they get there.
const SIDE: float = 3.0
const SIDE_SPEED: float = 3.6
## Of that, what is left when they land.
const LANDING_SIDE: float = 0.5
## A launch pushes them the other way.
const RECOIL: float = 1.0
const RECOIL_RATE: float = 4.0
## Nothing holds them: how fast they go on going up, what each launch takes from it, and how soon it
## comes back.
const FLOAT_SPEED: float = 1.7
const FLOAT_BRAKE: float = 1.5
const FLOAT_RETURN: float = 0.9
## To have something to launch there.
const PIECES: int = 3
const LIFT_REACH: float = 6.0

enum Phase { WALKING, FLYING, ENDING }

var _phase: Phase = Phase.WALKING
var _jumps: Array = []
var _index: int = 0
var _filled: float = 0.0
var _from: Vector3 = Vector3.ZERO
var _land: Vector3 = Vector3.ZERO
var _height: float = 0.0
## Part of the leap that is done, and seconds that they have been without weight.
var _part: float = 0.0
var _held_time: float = 0.0
var _is_floating: bool = false
var _climb: float = 0.0
var _climb_speed: float = 0.0
## Out of the way, on the floor: what they steer, and what a launch still has to push.
var _aside: Vector3 = Vector3.ZERO
var _recoil: Vector3 = Vector3.ZERO
var _dust_time: float = 0.0
var _phase_time: float = 0.0


func _ready() -> void:
	super()
	vortex.launched.connect(_on_launched)


func _begin() -> void:
	_jumps = _step["jumps"]
	_index = 0
	_tell(&"start")
	_wait_for_jump()


func _act(delta: float) -> void:
	_phase_time += delta
	match _phase:
		Phase.WALKING:
			_fill(delta)
		Phase.FLYING:
			_fly(delta)
		Phase.ENDING:
			if _phase_time >= REST_SECONDS and not hud.barks.is_busy():
				_end()


func _leave() -> void:
	_float(false)
	if _phase == Phase.FLYING:
		# Nobody stays in the air.
		player.is_carried = false
		player.teleport(_land)
	_phase = Phase.WALKING


func _wait_for_jump() -> void:
	_phase = Phase.WALKING
	_filled = 0.0
	hud.objective.present(_step["text"], _step["hint"])
	_show_goal(_at(_jumps[_index]["from"]), RADIUS)


func _fill(delta: float) -> void:
	if not _goal.covers(player.global_position):
		_filled = 0.0
	else:
		_filled = minf(_filled + delta / FILL_SECONDS, 1.0)
		_loosen(delta)
	_goal.progress = _filled
	hud.objective.set_progress(_filled)
	var to: Vector3 = _at(_jumps[_index]["to"])
	hud.goal = _goal.position + Vector3.UP * EYE_HEIGHT if _filled <= 0.0 else Vector3.INF
	session.point_of_interest = (to if _filled > 0.0 else _goal.position) + Vector3.UP * EYE_HEIGHT
	if _filled >= 1.0:
		_take_off(to)


## Dust and stones go up around them: what holds everything is letting go.
func _loosen(delta: float) -> void:
	session.rumble = 0.16 * _filled
	_dust_time -= delta
	if _dust_time > 0.0:
		return
	_dust_time = 0.07
	var around: Vector3 = Vector3(randf_range(0.6, RADIUS), 0.05, 0.0).rotated(Vector3.UP, randf() * TAU)
	session.dusted.emit(player.global_position + around, Vector3.UP * lerpf(0.6, 3.0, _filled), 0.3 + 0.5 * _filled)
	for piece: Debris in Debris.active:
		if piece.state == Debris.State.LOOSE and _apart(piece.global_position, player.global_position) < LIFT_REACH \
				and piece.linear_velocity.y < 1.5 * _filled:
			piece.sleeping = false
			piece.linear_velocity.y = 1.5 * _filled


func _take_off(to: Vector3) -> void:
	_phase = Phase.FLYING
	_part = 0.0
	_held_time = 0.0
	_climb = 0.0
	_climb_speed = FLOAT_SPEED
	_aside = Vector3.ZERO
	_recoil = Vector3.ZERO
	_from = player.global_position
	_land = to
	_height = clampf(_apart(_from, to) * HEIGHT, HEIGHTS.x, HEIGHTS.y)
	if _jumps[_index].has("held"):
		_fill_the_glove()
	_do(StringName("jump_%d" % (_index + 1)))
	_goal.present(to, RADIUS)
	_goal.progress = 1.0
	hud.goal = Vector3.INF
	session.rumble = 0.0
	session.sounded.emit(&"let_go", -14.0, 1.0)
	session.dusted.emit(_from, Vector3.UP * 3.0, 1.0)
	player.is_carried = true


## They try it there: something has to be in it.
func _fill_the_glove() -> void:
	if not vortex.model.item_ids().is_empty():
		return
	var pieces: Array[Debris] = []
	for i: int in PIECES:
		pieces.append(session.spawner.drop_at(Debris.Kind.CRATE, player.global_position + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / PIECES) * 1.5))
	vortex.carry(pieces)


func _fly(delta: float) -> void:
	var jump: Dictionary = _jumps[_index]
	var held: float = jump.get("held", 0.0)
	if _part >= TOP and _held_time < held:
		_float(true)
		_held_time += delta
		_climb_speed = move_toward(_climb_speed, FLOAT_SPEED, FLOAT_RETURN * delta)
		_climb += _climb_speed * delta
		if _held_time >= held:
			_catch()
	else:
		_part = minf(_part + delta / (jump["seconds"] as float), 1.0)
	_steer(delta)
	var at: Vector3 = _place(_part) + _aside * _freedom(_part)
	var before: Vector3 = player.global_position
	player.velocity = (at - before) / delta
	player.global_position = at
	if _part >= 1.0:
		_come_down()


## Held again, all at once.
func _catch() -> void:
	_float(false)
	session.thudded.emit(player.global_position + Vector3.DOWN * player.global_position.y, 0.0)
	session.sounded.emit(&"weight", -3.0, 1.0)


## Where they are at that part of the leap, if they do not steer.
func _place(part: float) -> Vector3:
	var at: Vector3 = _from.lerp(_land, smoothstep(0.04, 0.96, part))
	return Vector3(at.x, (_height + _climb) * rise(part), at.z)


## The height at each part of a leap, from 0 to 1: up with ease, a while almost still, and then all the weight.
static func rise(part: float) -> float:
	if part <= TOP:
		return sin(part / TOP * PI / 2.0)
	if part <= FALLS:
		return lerpf(1.0, FALLS_FROM, pow((part - TOP) / (FALLS - TOP), 2.0))
	return FALLS_FROM * (1.0 - pow((part - FALLS) / (1.0 - FALLS), 1.6))


## Of what they steer, how much counts at each part: nothing on the floor that they leave.
static func _freedom(part: float) -> float:
	return smoothstep(0.0, 0.25, part) * lerpf(1.0, LANDING_SIDE, smoothstep(0.6, 1.0, part))


func _steer(delta: float) -> void:
	var move: Vector2 = player.intent.move.limit_length()
	_aside += Basis(Vector3.UP, player.look_yaw) * Vector3(move.x, 0.0, -move.y) * SIDE_SPEED * delta
	var push: Vector3 = _recoil.limit_length(RECOIL_RATE * delta)
	_recoil -= push
	_aside = (_aside + push).limit_length(SIDE)


func _on_launched(_piece: Debris) -> void:
	if not is_active() or _phase != Phase.FLYING:
		return
	_recoil -= _flat(player.aim_direction()).normalized() * RECOIL
	if _is_floating:
		_climb_speed = maxf(_climb_speed - FLOAT_BRAKE, 0.1)


func _float(is_on: bool) -> void:
	if _is_floating != is_on:
		_is_floating = is_on
		floated.emit(is_on)


func _come_down() -> void:
	player.is_carried = false
	player.global_position.y = _land.y
	_goal.stop()
	session.thudded.emit(player.global_position, 0.85)
	session.sounded.emit(&"landing", -7.0, 1.0)
	for i: int in 10:
		var way: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 10.0)
		session.dusted.emit(player.global_position + way * 0.7, way * 3.2 + Vector3.UP * 0.5, 0.7)
	_index += 1
	if _index < _jumps.size():
		_wait_for_jump()
		return
	_phase = Phase.ENDING
	_phase_time = 0.0
	_hide_goal()
	hud.objective.complete()
	_tell(&"done")

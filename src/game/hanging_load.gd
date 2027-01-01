class_name HangingLoad
extends Node3D
## Cargo that a beam of antigravity holds up in the air. A launch cuts its beam: it comes down at once on whoever is under
## it, robots only, and pushes everybody else out. A moment later the beam takes it up again, so that it is never in the
## way for long. While somebody is under it, the glove finds it: see GameSession._targets().

const HEIGHT: float = 5.2
## Of the fall, in m/s for each second.
const FALL: float = 34.0
const REST_SECONDS: float = 1.1
const RISE_SECONDS: float = 2.6
## Under this circle it strikes, with this blow: a sentinel does not get up from it.
const RADIUS: float = 3.2
const DAMAGE: float = 80.0
## Under it, for the glove: a bit less, so that a launch arrives in time.
const UNDER: float = 3.0
const OFFER_SECONDS: float = 4.0
const PUSH_SPEED: float = 7.0
const ROOM: float = 0.7
const BOB: float = 0.14
const SWING: float = 0.05
const BEAM: float = 2.5

enum State { HANGING, FALLING, RESTING, RISING }

static var active: Array[HangingLoad] = []

var state: State = State.HANGING
var session: GameSession
var _view: Node3D
var _body: MovingLoad
var _aim: Node3D = Node3D.new()
## For how long there has been somebody under it.
var _offered: float = 0.0
var _box: AABB
var _beam: GravityView.Beam
var _time: float = 0.0
var _state_time: float = 0.0
var _height: float = HEIGHT
var _speed: float = 0.0


## view: what is seen; its origin is on its floor, under its middle. It keeps it.
func _init(view: Node3D = null) -> void:
	name = "HangingLoad"
	_view = view if view != null else Node3D.new()


func _enter_tree() -> void:
	active.append(self)
	_beam = GravityView.add(GravityView.HANGS, position, BEAM, HEIGHT + 0.6, RADIUS)


func _exit_tree() -> void:
	active.erase(self)
	GravityView.remove(_beam)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_physics_priority = -10
	add_child(_view)
	_box = FloatingLoad.box_of(_view)
	if _box.size == Vector3.ZERO:
		_box = AABB(Vector3(-1.0, 0.0, -2.0), Vector3(2.0, 2.0, 4.0))
	_body = MovingLoad.new(_box)
	_body.collision_layer |= Debris.LAYER_TARGET
	add_child(_body)
	_aim.position = _box.get_center()
	_body.add_child(_aim)
	_time = GravityField.own_height(get_instance_id(), 0.0, 6.0)
	_pose(0.0)


## The one that a solid body belongs to, or null.
static func of(body: Node) -> HangingLoad:
	return body.get_parent() as HangingLoad if body is MovingLoad else null


## If a launch would drop it on somebody now.
func is_ready_for(enemy: Enemy) -> bool:
	return state == State.HANGING and enemy.global_position.y < global_position.y + HEIGHT \
			and Vector2(enemy.global_position.x - global_position.x, enemy.global_position.z - global_position.z).length() < UNDER


## The same, for who cannot aim: only for a while, so that nothing waits for a blow that never comes.
func is_offered_to(enemy: Enemy) -> bool:
	return _offered < OFFER_SECONDS and is_ready_for(enemy)


## What to aim at: its middle.
func aim_node() -> Node3D:
	return _aim


func drop() -> void:
	if state != State.HANGING:
		return
	_enter(State.FALLING)
	_speed = 2.0
	session.sounded.emit(&"creak", -6.0, 1.2)
	session.sounded.emit(&"weight", -9.0, 1.2)


func _physics_process(delta: float) -> void:
	_time += delta
	_state_time += delta
	_offered = _offered + delta if session != null and session.enemies.any(is_ready_for) else 0.0
	match state:
		State.HANGING:
			_height = move_toward(_height, HEIGHT + (0.0 if Settings.data.comfort else BOB * sin(_time * 1.4)), delta)
		State.FALLING:
			_speed += FALL * delta
			_height = maxf(_height - _speed * delta, 0.0)
			if _height <= 0.0:
				_land()
		State.RESTING:
			if _state_time >= REST_SECONDS:
				_enter(State.RISING)
				session.sounded.emit(&"let_go", -13.0, 0.9)
		State.RISING:
			_height = HEIGHT * smoothstep(0.0, 1.0, _state_time / RISE_SECONDS)
			if _state_time >= RISE_SECONDS:
				_enter(State.HANGING)
	_pose(delta)
	if _height < 2.4:
		_push_out()


func _enter(next: State) -> void:
	state = next
	_state_time = 0.0


func _land() -> void:
	_enter(State.RESTING)
	var at: Vector3 = global_position
	session.thudded.emit(at, 1.0)
	session.sounded.emit(&"set_down", 0.0, 0.85)
	for i: int in 12:
		var way: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 12.0)
		session.dusted.emit(at + way * 1.6, way * 4.0 + Vector3.UP * 0.6, 0.9)
	for enemy: Enemy in session.enemies.duplicate() as Array[Enemy]:
		var away: Vector3 = (enemy.global_position - at) * Vector3(1, 0, 1)
		if away.length() > RADIUS or enemy.global_position.y > at.y + 4.0 or enemy not in session.enemies:
			continue
		enemy.is_heavy_blow = true
		enemy.hit(DAMAGE, at)
		enemy.is_heavy_blow = false
		if is_instance_valid(enemy) and enemy in session.enemies:
			enemy.be_pushed(away.normalized() * 7.0)
	for piece: Debris in Debris.active:
		var away: Vector3 = piece.global_position - at
		if piece.state == Debris.State.LOOSE and away.length() < RADIUS + 1.5:
			piece.sleeping = false
			piece.linear_velocity += (away * Vector3(1, 0, 1)).normalized() * 3.0 + Vector3.UP * 2.5


## Nobody is ever under it: whoever is, slides out while it falls, and is not hurt.
func _push_out() -> void:
	var player: Player = session.player
	if player.global_position.y > global_position.y + 2.5 + _height or player.is_carried:
		return
	var local: Vector3 = global_transform.affine_inverse() * player.global_position - _box.get_center()
	var over: Vector2 = Vector2(_box.size.x / 2.0 + ROOM - absf(local.x), _box.size.z / 2.0 + ROOM - absf(local.z))
	if minf(over.x, over.y) <= 0.0:
		return
	var out: Vector3 = Vector3(1.0 if local.x >= 0.0 else -1.0, 0.0, 0.0) if over.x < over.y else Vector3(0.0, 0.0, 1.0 if local.z >= 0.0 else -1.0)
	player.swept = global_basis * out * minf(minf(over.x, over.y) * 10.0 + 1.0, PUSH_SPEED)


func _pose(_delta: float) -> void:
	var hangs: float = 0.0 if Settings.data.comfort else clampf(_height / HEIGHT, 0.0, 1.0)
	var swing: Basis = Basis(Vector3.RIGHT, sin(_time * 0.9) * SWING * hangs) * Basis(Vector3.BACK, sin(_time * 0.7 + 1.0) * SWING * hangs)
	var at: Transform3D = Transform3D(swing, Vector3.UP * _height)
	_view.transform = at
	_body.is_out_of_reach = state == State.HANGING
	_body.go(global_transform * at)
	_beam.at = global_position
	_beam.strength = 0.75 if state in [State.HANGING, State.RISING] else 0.0

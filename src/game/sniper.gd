class_name Sniper
extends Enemy
## It keeps far and high. A thin line of aim follows the player for a long time, stops, and
## then comes one strong shot, that a piece in orbit stops as any other. It does not guess
## where they will be: whoever does not stand still is missed. After it, it changes place.

enum State { MOVING, WATCHING, AIMING }

const MESH: Mesh = preload("res://assets/godot_tps_demo/enemies/sniper.res")
const SHADOW: Mesh = preload("res://assets/godot_tps_demo/enemies/sniper_shadow.res")
const COLOR: Color = Color(0.95, 0.2, 0.75)
const HEALTH: float = 35.0
const HIT_RADIUS: float = 1.4
## It is far: it has to be told all the same.
const SIZE: float = 1.5
const FLY_HEIGHT: float = 7.0
const SPEED: float = 9.0
const ACCELERATION: float = 20.0
const WARNING_SECONDS: float = 2.0
## The end of the warning, when the line no longer follows.
const LOCK_SECONDS: float = 0.45
## Between arriving at a place and aiming, in MEDIUM.
const WAIT_SECONDS: float = 1.6
const DAMAGE: float = 24.0
const SHOT_SPEED: float = 28.0
## Where it posts, from the player, and how far from the last post at least.
const NEAREST: float = 17.0
const FURTHEST: float = 26.0
const MOVE_AWAY: float = 9.0
## It gives up reaching a post after this long.
const MOVE_SECONDS: float = 5.0
const STAGGER_DAMAGE: float = 12.0
const KNOCKBACK: float = 6.0
const MUZZLE: Vector3 = Vector3(0, -0.52, -2.75)
const REACH: int = 8

var state: State = State.MOVING

var _post: Vector3 = Vector3.INF
var _state_time: float = 0.0
var _target: Vector3 = Vector3.ZERO
var _model: MeshInstance3D
var _time: float = 0.0
var _shaken: float = 0.0
var _recoil: float = 0.0


func _init() -> void:
	max_health = HEALTH
	health = HEALTH
	takes_aim = true
	shot_damage = DAMAGE
	shot_speed = SHOT_SPEED
	shot_weight = 1.6
	_reach = REACH


func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = Debris.LAYER_TARGET
	collision_mask = Level.LAYER_WORLD | Level.LAYER_BARRIER
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = HIT_RADIUS
	_add_shape(self, sphere, Transform3D.IDENTITY)
	_model = _add_model(self, MESH, SHADOW)
	_wear(COLOR)
	_model.scale = Vector3.ONE * SIZE
	_time = randf() * 10.0
	_turn_towards(player.global_position, INF, 1.0)
	_choose_post()


func wreck_parts() -> Array[StringName]:
	return [&"body", &"shield_l", &"shield_r", &"cannon", &"tank"]


func wreck_transform() -> Transform3D:
	return Drone.wreck_of(_model.global_transform)


## Where it is going to, or where it shoots from.
func post() -> Vector3:
	return _post


func _act(delta: float) -> void:
	_time += delta
	_state_time += delta
	_flicker(delta)
	_turn_towards(player.global_position, 5.0, delta)
	match state:
		State.MOVING:
			_fly(delta)
		State.WATCHING:
			_fly(delta)
			if can_fire and sees_player and _state_time >= WAIT_SECONDS * difficulty.rest - 0.001 \
					and _may_aim() and _has_turn(_warned(WARNING_SECONDS)):
				_enter(State.AIMING)
		State.AIMING:
			velocity = velocity.move_toward(Vector3.ZERO, ACCELERATION * delta)
			move_and_slide()
			_take_aim()
	_pose(delta)


func _enter(next: State) -> void:
	state = next
	_state_time = 0.0
	if next == State.AIMING:
		_target = player.vortex_center()
		_start_charging(_warned(WARNING_SECONDS))


func _take_aim() -> void:
	if not can_fire:
		_stop_charging()
		_enter(State.WATCHING)
		return
	var seconds: float = _warned(WARNING_SECONDS)
	var left: float = seconds - _state_time
	if left > LOCK_SECONDS:
		_target = player.vortex_center()
	if left > 0.001:
		_show_charge(to_global(MUZZLE), _target, _state_time / seconds, 0.9)
		return
	_stop_charging()
	var from: Vector3 = to_global(MUZZLE)
	_recoil = 0.8
	_shaken = 0.4
	fired.emit(from, from.direction_to(_target))
	_choose_post()
	_enter(State.MOVING)


## Somewhere far with a view of the player, and away from where it was; else wherever there
## is room.
func _choose_post() -> void:
	if ground == null or ground.is_empty():
		_post = global_position
		return
	var place: Vector3 = Vector3.INF
	for distance: Vector2 in [Vector2(NEAREST, FURTHEST), Vector2(13.0, NEAREST), Vector2(8.0, FURTHEST)] as Array[Vector2]:
		for attempt: int in 6:
			var one: Vector3 = ground.sample(rng, player.global_position, distance.x, distance.y, FLY_HEIGHT)
			if one.is_finite() and one.distance_to(Vector3(global_position.x, 0.0, global_position.z)) >= MOVE_AWAY:
				place = one
				break
		if place.is_finite():
			break
	if not place.is_finite():
		place = ground.farthest(player.global_position)
	_post = Place.below_ceiling(self, place, FLY_HEIGHT)


func _fly(delta: float) -> void:
	var way: Vector3 = _post - global_position
	var wanted: Vector3 = way.limit_length(1.0) * SPEED + _separation(4.0) * 3.0
	velocity = velocity.move_toward(wanted, ACCELERATION * delta)
	move_and_slide()
	if state == State.MOVING and (way.length() < 0.8 or _state_time >= MOVE_SECONDS):
		_post = global_position if way.length() >= 0.8 else _post
		_enter(State.WATCHING)


func _appear(at: Vector3) -> void:
	velocity = Vector3.ZERO
	global_position = Place.below_ceiling(self, at, FLY_HEIGHT)
	reset_physics_interpolation()
	_post = global_position
	_stop_charging()
	_enter(State.WATCHING)


func _react(damage: float, from: Vector3) -> void:
	velocity += from.direction_to(global_position) * KNOCKBACK
	_shaken = 1.0
	if damage >= STAGGER_DAMAGE and state == State.AIMING:
		_stop_charging()
		_enter(State.WATCHING)


func _pose(delta: float) -> void:
	_shaken = move_toward(_shaken, 0.0, 2.0 * delta)
	_recoil *= exp(-6.0 * delta)
	_model.rotation.x = _shaken * 0.5
	_model.rotation.z = sin(_time * 30.0) * _shaken * _shaken * 0.15
	_model.position = Vector3(0.0, sin(_time * 1.7) * 0.15, _recoil)

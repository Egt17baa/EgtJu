class_name Drone
extends Enemy
## An enemy that flies: comes down from above, circles the player at a distance and
## shoots. Before each shot it stops circling and turns red. Its body is made by tools/build_characters.py.

const MESH: Mesh = preload("res://assets/vortice/characters/drone.res")
const SHADOW: Mesh = preload("res://assets/vortice/characters/drone_shadow.res")
const HEALTH: float = 40.0
const SPEED: float = 6.0
const ACCELERATION: float = 16.0
const HOVER_HEIGHT: float = 3.0
const MIN_DISTANCE: float = 10.0
const MAX_DISTANCE: float = 16.0
const FIRE_INTERVAL: float = 2.6
## How much faster it circles while another one aims: the player has two to follow.
const FLANKING: float = 1.5
const WARNING_SECONDS: float = 0.7
## It gets ready sooner if nothing protects the player.
const HASTE_SECONDS: float = 0.8
## The end of the warning, when it no longer follows the player.
const LOCK_SECONDS: float = 0.2
## Room that they leave between each other.
const SEPARATION: float = 4.5
const KNOCKBACK: float = 7.0
## A hit of this much stops the shot that it was preparing.
const STAGGER_DAMAGE: float = 12.0
## Where it comes from when it has to move elsewhere.
const APPEAR_HEIGHT: float = 9.0
## A bit larger than what is seen: hitting should feel generous.
const HIT_RADIUS: float = 1.15
const MUZZLE: Vector3 = Vector3(0, -0.4, -0.75)
## It flies over the obstacles.
const REACH: int = 5
const BANK: float = 0.09
## One of a swarm: smaller, weaker and faster than the usual one.
const GNAT_HEALTH: float = 18.0
const GNAT_SPEED: float = 1.5
const GNAT_SIZE: float = 0.72
const GNAT_DAMAGE: float = 0.6
## Many shooting at once would be too much.
const GNAT_REST: float = 1.5
const WRECK_SCALE: float = 0.5
const RECOIL: float = 0.55
const RECOIL_RATE: float = 7.0
## Angle at which its wing hangs once it is about to break, and how much it swings.
const LOOSE: float = -0.55
const LOOSE_SWING: float = 0.16

## Set it with make_gnat().
var is_gnat: bool = false
var _reload: float = 0.0
## 1 or -1: which way it circles.
var _side: float = 1.0
var _target: Vector3 = Vector3.ZERO
var _model: MeshInstance3D
var _time: float = 0.0
## Spins it for a moment after a hit.
var _shaken: float = 0.0
## How far its own shot has thrown its body back, in metres. Only what is seen.
var _recoil: float = 0.0


func _init() -> void:
	max_health = HEALTH
	health = HEALTH
	_reach = REACH
	shot_weight = 0.85


func is_light() -> bool:
	return true


## Before it gets its difficulty and enters the tree.
func make_gnat() -> void:
	is_gnat = true
	max_health = GNAT_HEALTH
	health = GNAT_HEALTH
	shot_damage *= GNAT_DAMAGE
	shot_weight = 0.6


func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = Debris.LAYER_TARGET
	collision_mask = Level.LAYER_WORLD | Level.LAYER_BARRIER
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = HIT_RADIUS
	_add_shape(self, sphere, Transform3D.IDENTITY)
	_side = 1.0 if randf() < 0.5 else -1.0
	_time = randf() * 10.0
	# So that those that come together do not shoot together.
	_reload = randf() * 0.8
	_model = _add_model(self, MESH, SHADOW)
	if is_gnat:
		_model.scale = Vector3.ONE * GNAT_SIZE
	_turn_towards(player.global_position, INF, 1.0)


func wreck_parts() -> Array[StringName]:
	return [&"drone_body", &"drone_nose", &"drone_wing_l", &"drone_wing_r", &"drone_engine_l", &"drone_engine_r"]


func model_transform() -> Transform3D:
	return _model.global_transform


func wreck_transform() -> Transform3D:
	return wreck_of(_model.global_transform)


## Where a robot would stand, for its parts to be where a drone has them.
static func wreck_of(model: Transform3D) -> Transform3D:
	return model * Transform3D(Basis(Vector3.UP, PI) * WRECK_SCALE, Vector3(0, -0.5, 0))


func _act(delta: float) -> void:
	_time += delta
	_flicker(delta)
	_move(delta)
	_turn_towards(player.global_position, 7.0, delta)
	_update_gun(delta)
	_pose(delta)


func _appear(at: Vector3) -> void:
	velocity = Vector3.ZERO
	global_position = Place.below_ceiling(self, at, APPEAR_HEIGHT)
	reset_physics_interpolation()


func _react(damage: float, from: Vector3) -> void:
	velocity += from.direction_to(global_position) * KNOCKBACK
	_shaken = 1.0
	if damage >= STAGGER_DAMAGE and _is_charging:
		_reload = 0.0
		_stop_charging()


func _move(delta: float) -> void:
	var offset: Vector3 = player.global_position - global_position
	var flat: Vector3 = Vector3(offset.x, 0.0, offset.z)
	var middle: float = (MIN_DISTANCE + MAX_DISTANCE) / 2.0
	var towards: Vector3 = flat.normalized() if flat.length() > 0.01 else Vector3.FORWARD
	# From -1, too close, to 1, too far. In the middle it just circles, and nearly
	# stops to aim.
	var pull: float = clampf((flat.length() - middle) / (MAX_DISTANCE - middle), -1.0, 1.0)
	var circling: float = (1.0 - absf(pull)) * (0.25 if _is_charging else 1.0)
	var is_flanking: bool = not _is_charging and _is_other_aiming()
	var wanted: Vector3 = towards * pull + towards.cross(Vector3.UP) * _side * circling
	wanted += _separation(SEPARATION) * 1.5
	wanted = wanted.limit_length()
	wanted.y = clampf((_floor_height() + HOVER_HEIGHT - global_position.y) * 1.5, -1.0, 1.0)
	var speed: float = SPEED * (FLANKING if is_flanking else 1.0) * (GNAT_SPEED if is_gnat else 1.0)
	velocity = velocity.move_toward(wanted.limit_length() * speed, ACCELERATION * delta)
	_advance()
	# Blocked: turns around, unless it is already leaving.
	if is_on_wall() and get_wall_normal().dot(towards.cross(Vector3.UP) * _side) < -0.3:
		_side = -_side


func _update_gun(delta: float) -> void:
	if not can_fire:
		return
	var warning_seconds: float = _warned(WARNING_SECONDS)
	_reload += delta
	if not _is_charging:
		# It is not fair to shoot from where it cannot be seen.
		if _reload >= _rest_seconds() - 0.001 and sees_player and _has_turn(warning_seconds):
			_reload = 0.0
			_start_charging(warning_seconds)
		return
	var left: float = warning_seconds - _reload
	if left > LOCK_SECONDS:
		_target = player.vortex_center()
	if left <= 0.001:
		_reload = 0.0
		_stop_charging()
		_shoot()
	else:
		_show_charge(to_global(MUZZLE), _target, 1.0 - left / warning_seconds, 0.7)


func _ready_in() -> float:
	return _rest_seconds() - _reload


## Between two shots.
func _rest_seconds() -> float:
	return (FIRE_INTERVAL - WARNING_SECONDS - (HASTE_SECONDS if is_bare() else 0.0)) * difficulty.rest \
			* (GNAT_REST if is_gnat else 1.0)


## Leads the player by a random part, so that running in a straight line does not dodge
## everything.
func _shoot() -> void:
	var from: Vector3 = to_global(MUZZLE)
	var target: Vector3 = _ahead(from, _target, _skill() * randf_range(0.2, 1.0))
	_shaken = maxf(_shaken, 0.35)
	_recoil = RECOIL
	fired.emit(from, from.direction_to(target))


## Leans into its movement and floats.
func _pose(delta: float) -> void:
	_shaken = move_toward(_shaken, 0.0, 2.2 * delta)
	var local: Vector3 = velocity * global_basis
	var smoothing: float = 1.0 - exp(-7.0 * delta)
	_model.rotation.x = lerpf(_model.rotation.x, local.z * BANK * 0.6 + _shaken * 0.5, smoothing)
	_model.rotation.z = lerpf(_model.rotation.z, -local.x * BANK, smoothing) + sin(_time * 34.0) * _shaken * _shaken * 0.12
	_recoil *= exp(-RECOIL_RATE * delta)
	if health <= max_health * BROKEN:
		_model.set_instance_shader_parameter(&"loose", LOOSE + LOOSE_SWING * (sin(_time * 9.0) + 2.0 * _shaken))
		# It can hardly hold itself up.
		_model.rotation.z += 0.1 * sin(_time * 5.3) * smoothing
	_model.position.z = _recoil
	_model.position.y = sin(_time * 2.1) * 0.12

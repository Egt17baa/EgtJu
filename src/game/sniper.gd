class_name Sniper
extends Enemy
## It keeps far and high. A thin line of aim follows the player for a long time, stops, and
## then comes one strong shot, that a piece in orbit stops as any other. It does not guess
## where they will be: whoever does not stand still is missed. After it, it changes place. Its body is made
## with Blender: see tools/blender/things/sniper.py.

enum State { MOVING, WATCHING, AIMING }

const MESH: Mesh = preload("res://assets/vortice/characters/sniper.res")
const SHADOW: Mesh = preload("res://assets/vortice/characters/sniper_shadow.res")
const HEALTH: float = 35.0
const HIT_RADIUS: float = 1.7
## It is far: it has to be told all the same.
const SIZE: float = 2.0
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
const NEAREST: float = 14.0
const FURTHEST: float = 18.0
const MOVE_AWAY: float = 9.0
## It gives up reaching a post after this long.
const MOVE_SECONDS: float = 5.0
const STAGGER_DAMAGE: float = 12.0
const KNOCKBACK: float = 6.0
## The ring at the end of its barrel, as its mesh has it.
const MUZZLE: Vector3 = Vector3(0, -0.35, -1.75) * SIZE
const REACH: int = 8
## It never gets between the player and less than this angle from what shines so much that it
## would hide it: the core of the reactor.
const GLARE_CLEAR: float = deg_to_rad(24.0)
## The flare of its lens when it starts to aim.
const GLINT_SECONDS: float = 0.6
const GLINT_SIZE: float = 4.0
## How much thicker than any other its line is, and how it brightens until the shot.
const BEAM_WIDTH: float = 2.0
const BEAM_ENERGY: Vector2 = Vector2(0.8, 4.5)
const BEAM_ALPHA: Vector2 = Vector2(0.4, 0.95)

static var _glint_mesh: Mesh

var state: State = State.MOVING

## See Place.glare().
var glare: Vector3 = Vector3.INF

var _post: Vector3 = Vector3.INF
var _state_time: float = 0.0
var _target: Vector3 = Vector3.ZERO
var _model: MeshInstance3D
var _time: float = 0.0
var _shaken: float = 0.0
var _recoil: float = 0.0
var _glint: MeshInstance3D
var _beam_material: StandardMaterial3D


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
	_model.scale = Vector3.ONE * SIZE
	# Each one floats in its own way, without drawing on the dice of the fight.
	_time = fposmod(global_position.x * 7.3 + global_position.z, 10.0)
	_turn_towards(player.global_position, INF, 1.0)
	_choose_post()


func wreck_parts() -> Array[StringName]:
	return [&"sniper_body", &"sniper_shield_l", &"sniper_shield_r", &"sniper_cannon", &"sniper_pod_l", &"sniper_pod_r"]


func wreck_transform() -> Transform3D:
	return _model.global_transform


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
				if hides_in_the_glare(global_position):
					_choose_post()
					_enter(State.MOVING)
				else:
					_enter(State.AIMING)
		State.AIMING:
			velocity = velocity.move_toward(Vector3.ZERO, ACCELERATION * delta)
			_advance()
			_take_aim()
	_pose(delta)


func _ready_in() -> float:
	return WAIT_SECONDS * difficulty.rest - _state_time if state == State.WATCHING else INF


func _enter(next: State) -> void:
	state = next
	_state_time = 0.0
	if next == State.AIMING:
		_target = player.vortex_center()
		_show_glint()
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
		_show_aim(_state_time / seconds)
		return
	_stop_charging()
	var from: Vector3 = to_global(MUZZLE)
	_recoil = 0.8
	_shaken = 0.4
	fired.emit(from, from.direction_to(_target))
	_choose_post()
	_enter(State.MOVING)


## For the loading screen: its glint and its own line.
func show_warning(target: Vector3) -> void:
	_target = target
	_show_glint()
	_glint.scale = Vector3.ONE
	_show_aim(0.5)


## Whether, from where the player is, it would be seen against that light.
func hides_in_the_glare(at: Vector3) -> bool:
	if not glare.is_finite():
		return false
	var eye: Vector3 = player.global_position + Vector3.UP * 2.0
	return (at - eye).angle_to(glare - eye) < GLARE_CLEAR


## The line, twice as thick as that of others, and brighter the nearer the shot.
func _show_aim(progress: float) -> void:
	_show_charge(to_global(MUZZLE), _target, progress, 0.9)
	var beam: MeshInstance3D = _beams[0]
	if _beam_material == null:
		_beam_material = light_material(Color(1.0, 0.03, 0.01), BEAM_ENERGY.x, BEAM_ALPHA.x)
		beam.material_override = _beam_material
	beam.global_basis = beam.global_basis.scaled_local(Vector3(BEAM_WIDTH, BEAM_WIDTH, 1.0))
	var near: float = progress * progress
	_beam_material.emission_energy_multiplier = lerpf(BEAM_ENERGY.x, BEAM_ENERGY.y, near)
	_beam_material.albedo_color.a = lerpf(BEAM_ALPHA.x, BEAM_ALPHA.y, near)


func _show_glint() -> void:
	if _glint == null:
		_glint = MeshInstance3D.new()
		_glint.mesh = _glint_cross()
		_glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_glint.position = MUZZLE / SIZE
		_model.add_child(_glint)
	_glint.show()


## Two thin flares across, always towards the camera.
static func _glint_cross() -> Mesh:
	if _glint_mesh == null:
		var mesh: ArrayMesh = ArrayMesh.new()
		var material: StandardMaterial3D = light_material(Color(1.0, 0.95, 0.9), 4.0, 0.9)
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		material.billboard_keep_scale = true
		material.no_depth_test = true
		var tool: SurfaceTool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		# A four pointed star.
		var tips: Array[Vector3] = [Vector3(0, 0.5, 0), Vector3(0.06, 0.06, 0), Vector3(0.5, 0, 0), Vector3(0.06, -0.06, 0),
				Vector3(0, -0.5, 0), Vector3(-0.06, -0.06, 0), Vector3(-0.5, 0, 0), Vector3(-0.06, 0.06, 0)]
		for i: int in tips.size():
			for point: Vector3 in [Vector3.ZERO, tips[i], tips[(i + 1) % tips.size()]] as Array[Vector3]:
				tool.add_vertex(point)
		tool.set_material(material)
		tool.commit(mesh)
		_glint_mesh = mesh
	return _glint_mesh


## Somewhere far with a view of the player, and away from where it was; else wherever there
## is room.
func _choose_post() -> void:
	if ground == null or ground.is_empty():
		_post = global_position
		return
	var place: Vector3 = Vector3.INF
	for distance: Vector2 in [Vector2(NEAREST, FURTHEST), Vector2(11.0, 22.0), Vector2(8.0, 26.0)] as Array[Vector2]:
		for attempt: int in 6:
			var one: Vector3 = ground.sample(rng, player.global_position, distance.x, distance.y, FLY_HEIGHT)
			if one.is_finite() and not hides_in_the_glare(one + Vector3.UP * FLY_HEIGHT) and one.distance_to(Vector3(global_position.x, one.y, global_position.z)) >= MOVE_AWAY:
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
	_advance()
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
	if _glint != null and _glint.visible:
		var lit: float = _state_time / GLINT_SECONDS if state == State.AIMING else 1.0
		_glint.visible = lit < 1.0
		_glint.scale = Vector3.ONE * maxf(GLINT_SIZE * sin(PI * clampf(lit, 0.0, 1.0)) / SIZE, 0.01)
	_model.rotation.x = _shaken * 0.5
	_model.rotation.z = sin(_time * 30.0) * _shaken * _shaken * 0.15
	_model.position = Vector3(0.0, sin(_time * 1.7) * 0.15, _recoil)

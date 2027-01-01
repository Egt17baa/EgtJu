class_name FallingDrones
extends Node3D
## The drones that have been beaten: they lose their lift, spin and crash. They are only
## seen: nothing meets them, and nobody can aim at them.

## It has met the floor or a wall that is seen. at: as the model was; speed: as it came.
signal crashed(at: Transform3D, speed: Vector3)

const COUNT: int = 8
const GRAVITY: float = 17.0
const SPIN: Vector3 = Vector3(3.0, 11.0, 6.0)
const RADIUS: float = 0.35
## In case there is no floor.
const SECONDS: float = 2.5
const KICK: float = 4.5
## Of its speed along the floor, after meeting what is not seen.
const BOUNCE: float = 0.3
## From this height of the normal on, a floor.
const FLOOR: float = 0.5


class Husk:
	var model: MeshInstance3D
	var speed: Vector3
	var spin: Vector3
	var left: float = 0.0


var _husks: Array[Husk] = []
var _next: int = 0
var _query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	_query.collision_mask = Level.LAYER_WORLD | Level.LAYER_BARRIER
	for i: int in COUNT:
		var husk: Husk = Husk.new()
		husk.model = MeshInstance3D.new()
		husk.model.mesh = Drone.MESH
		husk.model.lod_bias = Enemy.LOD_BIAS
		husk.model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		husk.model.set_instance_shader_parameter(&"wound", 1.0)
		husk.model.set_instance_shader_parameter(&"power", 0.0)
		husk.model.set_instance_shader_parameter(&"loose", Drone.LOOSE * 2.0)
		husk.model.hide()
		_husks.append(husk)
		add_child(husk.model)


func _physics_process(delta: float) -> void:
	for husk: Husk in _husks:
		if husk.left > 0.0:
			_fall(husk, delta)


## Gives back what falls, which others can follow.
func drop(drone: Drone) -> Node3D:
	var husk: Husk = _husks[_next]
	_next = (_next + 1) % COUNT
	if husk.left > 0.0:
		_crash(husk)
	husk.left = SECONDS
	husk.model.global_transform = drone.model_transform()
	husk.speed = drone.velocity * 0.4 + drone.last_push.limit_length(1.0) * KICK + Vector3.UP * 2.0
	husk.spin = SPIN * Vector3(randf_range(-1, 1), 1.0 if randf() < 0.5 else -1.0, randf_range(-1, 1))
	for i: int in Enemy.MARKS:
		husk.model.set_instance_shader_parameter(Enemy.MARK_NAMES[i],
				drone.marks[i] if i < drone.marks.size() else Vector4.ZERO)
	husk.model.reset_physics_interpolation()
	husk.model.show()
	return husk.model


func falling() -> int:
	var total: int = 0
	for husk: Husk in _husks:
		total += int(husk.left > 0.0)
	return total


func clear() -> void:
	for husk: Husk in _husks:
		husk.left = 0.0
		husk.model.hide()


func _fall(husk: Husk, delta: float) -> void:
	husk.left -= delta
	husk.speed.y -= GRAVITY * delta
	var from: Vector3 = husk.model.global_position
	var step: Vector3 = husk.speed * delta
	_query.from = from
	_query.to = from + step + step.normalized() * RADIUS
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_query)
	if husk.left <= 0.0 or (not hit.is_empty() and _is_hard(hit)):
		_crash(husk)
		return
	if not hit.is_empty():
		# As if it had run out of push.
		husk.speed = husk.speed.bounce(hit["normal"] as Vector3) * Vector3(BOUNCE, 1.0, BOUNCE)
		step = Vector3.ZERO
	var turned: Basis = Basis.from_euler(husk.spin * delta) * husk.model.global_basis
	husk.model.global_transform = Transform3D(turned.orthonormalized(), from + step)


## A floor or a wall. Nobody sees what keeps the player inside, and a ceiling lets go.
func _is_hard(hit: Dictionary) -> bool:
	var normal: Vector3 = hit["normal"]
	var is_seen: bool = (hit["collider"] as CollisionObject3D).collision_layer & Level.LAYER_WORLD != 0
	return normal.y >= FLOOR or (is_seen and normal.y > -FLOOR)


func _crash(husk: Husk) -> void:
	husk.left = 0.0
	husk.model.hide()
	crashed.emit(husk.model.global_transform, husk.speed)

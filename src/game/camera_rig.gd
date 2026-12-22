class_name CameraRig
extends Node3D
## Third-person camera, over the right shoulder: the character stays below and to
## the left of the crosshair. It comes closer when a solid object is in the way. It
## follows the player in physics ticks, and the engine interpolates that; but it
## turns on every rendered frame, ahead of the ticks, so that aiming answers at
## once. Place it after the player in the tree.

const DISTANCE: float = 6.5
## High enough to see over the orbiting debris.
const HEIGHT: float = 3.0
const SHOULDER: float = 1.35
const FOV: float = 72.0
## The camera keeps this far from solid objects.
const PROBE_RADIUS: float = 0.3
## Points closer than this would make the shots cross in front of the player.
const MIN_AIM_DISTANCE: float = 3.0

static var _probe: SphereShape3D = _create_probe()

@export var target: Player
var camera: Camera3D

## Turns around the player.
var _pivot: Node3D
## To the right of the player, or less when a wall is there. The camera turns up
## and down around it.
var _shoulder: Node3D
var _arm: SpringArm3D


func _ready() -> void:
	# After the input source, wherever it is, to show this very frame's turn.
	process_priority = 100
	_pivot = Node3D.new()
	_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_pivot)
	# The shoulder and the arm change their length in ticks, so that is interpolated too.
	_shoulder = Node3D.new()
	_shoulder.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	_pivot.add_child(_shoulder)
	_arm = SpringArm3D.new()
	_arm.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_arm.spring_length = DISTANCE
	_arm.margin = 0.1
	_arm.collision_mask = Arena.LAYER_WORLD
	_arm.shape = _probe
	_shoulder.add_child(_arm)
	camera = Camera3D.new()
	camera.fov = FOV
	camera.near = 0.15
	camera.far = 600.0
	camera.position.z = DISTANCE
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	_arm.add_child(camera)
	camera.make_current()
	target.teleported.connect(_snap)
	_snap()


func _process(_delta: float) -> void:
	_turn()


func _physics_process(_delta: float) -> void:
	_follow()


## Where the line of the crosshair passes next to the player. From here, along
## player.aim_direction(), is exactly the center of the screen. Like the rest of
## the aim, it depends only on the state of the tick. It queries the physics, so
## call it from physics code, and once per shot rather than once per target.
static func aim_origin(player: Player) -> Vector3:
	return _above(player) + _right(player) * _free_shoulder(player)


## What the crosshair covers: the first body in the way that is on one of the
## layers of mask, or the point at that distance if there is none.
static func aim_point(player: Player, distance: float, mask: int) -> Vector3:
	var from: Vector3 = aim_origin(player)
	var aim: Vector3 = player.aim_direction()
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			from, from + aim * distance, mask, [player.get_rid()])
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return query.to
	return from + aim * maxf(from.distance_to(hit["position"]), MIN_AIM_DISTANCE)


static func _above(player: Player) -> Vector3:
	return player.global_position + Vector3.UP * HEIGHT


static func _right(player: Player) -> Vector3:
	return Basis(Vector3.UP, player.look_yaw) * Vector3.RIGHT


## How far to the right the camera fits, starting from above the player.
static func _free_shoulder(player: Player) -> float:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = _probe
	query.transform.origin = _above(player)
	query.motion = _right(player) * SHOULDER
	query.collision_mask = Arena.LAYER_WORLD
	var fractions: PackedFloat32Array = player.get_world_3d().direct_space_state.cast_motion(query)
	if fractions[0] >= 1.0:
		return SHOULDER
	# A little less: the arm needs a start that touches nothing.
	return maxf(SHOULDER * fractions[0] - 0.05, 0.0)


static func _create_probe() -> SphereShape3D:
	var probe: SphereShape3D = SphereShape3D.new()
	probe.radius = PROBE_RADIUS
	return probe


func _follow() -> void:
	global_position = _above(target)
	_shoulder.position.x = _free_shoulder(target)
	_turn()


## The next tick will apply the pending look in this same way.
func _turn() -> void:
	var pending: Vector2 = target.intent.pending_look
	_pivot.rotation.y = target.look_yaw - pending.x
	_arm.rotation.x = clampf(target.look_pitch + pending.y, Player.MIN_PITCH, Player.MAX_PITCH)


func _snap() -> void:
	_follow()
	reset_physics_interpolation()

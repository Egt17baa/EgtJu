class_name CameraRig
extends Node3D
## Third-person camera, over the right shoulder: the character stays below and to
## the left of the crosshair. The shoulder passes above or away from everything in the
## place, so the line of the crosshair never moves aside. If a solid object is behind,
## the camera comes closer along that line.
##
## Everything is decided in physics ticks and interpolated here, except turning: that
## follows the input on every rendered frame, ahead of the ticks, so that aiming
## answers at once. Place it after the player in the tree.

const DISTANCE: float = 5.4
## High enough to see over the orbiting debris, and above the obstacles.
const HEIGHT: float = 2.85
const SHOULDER: float = 1.1
const FOV: float = 72.0
## The camera keeps this far from solid objects. It covers the corners of the near
## plane up to a screen of 3:1. On one of 32:9 they stick out 4 cm.
const PROBE_RADIUS: float = 0.3
const NEAR: float = 0.12
## Points closer than this would make the shots cross in front of the player.
const MIN_AIM_DISTANCE: float = 3.0

## Obstacles start to bring the camera closer when the player is this far from the
## place where they would block it, so that it zooms in instead of jumping.
const ANTICIPATION: float = 3.0
const ANTICIPATION_RINGS: int = 6
const ANTICIPATION_DIRECTIONS: int = 8
## From so close to a wall, the least angle puts it in front of the camera. In the rooms
## the player never gets there.
const WALL_MARGIN: float = 0.25
## The enemies do not bring the camera closer: they move too much. What is nearer to it than
## the player, less this, is seen through. See robot.gdshaderinc.
const VEIL_MARGIN: float = 0.9
## In metres per tick.
const SHORTEN_STEP: float = 0.4
const LENGTHEN_STEP: float = 0.2

@export var target: Player
var camera: Camera3D

## Turns around the player.
var _pivot: Node3D
## To the right of the player. The camera turns up and down around it.
var _arm: Node3D
## Distance to the camera in the last tick and in the one before.
var _length: float = DISTANCE
var _last_length: float = DISTANCE
## Same, for the position of the player.
var _center: Vector3
var _last_center: Vector3
var _query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	# After the input source, wherever it is, to show this very frame's turn.
	process_priority = 100
	# The engine cannot interpolate this: each frame depends on the interpolated pose.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var probe: SphereShape3D = SphereShape3D.new()
	probe.radius = PROBE_RADIUS
	_query.shape = probe
	_query.collision_mask = Level.LAYER_WORLD | Level.LAYER_CAMERA
	_pivot = Node3D.new()
	add_child(_pivot)
	_arm = Node3D.new()
	_arm.position.x = SHOULDER
	_pivot.add_child(_arm)
	camera = Camera3D.new()
	camera.fov = FOV
	camera.near = NEAR
	camera.far = 600.0
	_arm.add_child(camera)
	camera.make_current()
	target.teleported.connect(_snap)
	_snap()


func _process(_delta: float) -> void:
	_show(Engine.get_physics_interpolation_fraction())


func _physics_process(_delta: float) -> void:
	_last_center = _center
	_center = _above(target)
	_last_length = _length
	var wanted: float = _anticipated_length()
	_length = move_toward(_length, wanted, SHORTEN_STEP if wanted < _length else LENGTHEN_STEP)


## Where the line of the crosshair passes next to the player. From here, along
## player.aim_direction(), is exactly the center of the screen. Like the rest of
## the aim, it depends only on the state of the tick.
static func aim_origin(player: Player) -> Vector3:
	return _above(player) + Basis(Vector3.UP, player.look_yaw) * Vector3.RIGHT * SHOULDER


## What the crosshair covers: the first body in the way that is on one of the
## layers of mask, or the point at that distance if there is none. It queries the
## physics, so call it from physics code, and once per shot.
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


## How close the camera should be, given what blocks it here and what would block it
## if the player were a bit further in any direction. The further, the less it counts.
## Where a wall is in the way does not count, nor what is behind it: the player cannot
## get there.
func _anticipated_length() -> float:
	var origin: Vector3 = aim_origin(target)
	var aim: Vector3 = target.aim_direction()
	var shortest: float = _free_length(origin, aim)
	for direction: int in ANTICIPATION_DIRECTIONS:
		var angle: float = target.look_yaw + direction * TAU / ANTICIPATION_DIRECTIONS
		var way: Vector3 = Vector3(sin(angle), 0.0, cos(angle))
		var free: float = _free_part(origin, way * ANTICIPATION)
		var reach: float = ANTICIPATION if free == 1.0 else ANTICIPATION * free - WALL_MARGIN
		for ring: int in range(1, ANTICIPATION_RINGS + 1):
			var away: float = ANTICIPATION * ring / ANTICIPATION_RINGS
			if away > reach:
				break
			# Counted from the ring before, as the obstacle may already be anywhere up to there.
			var weight: float = float(ring - 1) / ANTICIPATION_RINGS
			shortest = minf(shortest, lerpf(_free_length(origin + way * away, aim), DISTANCE, weight))
	return shortest


func _free_length(origin: Vector3, aim: Vector3) -> float:
	return DISTANCE * _free_part(origin, aim * -DISTANCE)


## How much of this motion the probe can do, from 0 to 1.
func _free_part(origin: Vector3, motion: Vector3) -> float:
	_query.transform.origin = origin
	_query.motion = motion
	return get_world_3d().direct_space_state.cast_motion(_query)[0]


## Places the camera for this frame. The next tick will apply the pending look in
## this same way.
func _show(fraction: float) -> void:
	var pending: Vector2 = target.intent.pending_look
	global_position = _last_center.lerp(_center, fraction)
	_pivot.rotation.y = target.look_yaw - pending.x
	_arm.rotation.x = clampf(target.look_pitch + pending.y, Player.MIN_PITCH, Player.MAX_PITCH)
	# The turn may have brought something in the way since the tick.
	var free: float = _free_length(_arm.global_position, -_arm.global_basis.z)
	camera.position.z = minf(lerpf(_last_length, _length, fraction), free)
	RenderingServer.global_shader_parameter_set(&"veil_depth", veil_depth())


## How far from the camera the enemies are seen through. The scenes have a camera of their
## own, and there everybody is whole.
func veil_depth() -> float:
	return maxf(camera.position.z - VEIL_MARGIN, 0.0) if camera.is_current() else 0.0


## Goes straight to its place, without passing through the space in between.
func _snap() -> void:
	_center = _above(target)
	_last_center = _center
	_length = _anticipated_length()
	_last_length = _length
	_show(1.0)

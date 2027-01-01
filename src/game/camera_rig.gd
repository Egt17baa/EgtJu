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

const DISTANCE: float = 6.4
## The most, when they look down this much or more: from so high, any further would be in the crowns of the trees. In
## between, it goes from one to the other as they look down, and nothing moves by itself.
const HIGH_DISTANCE: float = 5.2
const HIGH_PITCH: float = deg_to_rad(-20.0)
## High enough to see over the orbiting debris, and above the obstacles.
const HEIGHT: float = 2.85
const SHOULDER: float = 1.1
## The most that is seen from top to bottom. On a wide screen it is less, so that from side to side it is what the settings
## say: with more, whatever is at the sides is stretched, and rushes by in every turn.
const FOV: float = 72.0
## The camera keeps this far from solid objects. It covers the corners of the near
## plane up to a screen of 3:1. On one of 32:9 they stick out 4 cm.
const PROBE_RADIUS: float = 0.3
const NEAR: float = 0.12
## Points closer than this would make the shots cross in front of the player.
const MIN_AIM_DISTANCE: float = 3.0

## Where the player will be, and look at, up to so many seconds from now: what will be in the way there starts to bring the
## camera closer, just in time to get there without a jump.
const AHEAD_SECONDS: float = 0.7
const AHEAD_STEPS: int = 12
## Of what they turned in this tick, how much it believes.
const TURN_WEIGHT: float = 0.25
## They may also step aside or turn back all at once: with something so close, it is never further than this from where
## that would leave it.
const AROUND: float = 0.8
const AROUND_DIRECTIONS: int = 4
const AROUND_ROOM: float = 1.0
## The part of what comes in which it counts.
const AROUND_STEP: int = 4
## Nobody turns for long: what they turn counts for so many seconds.
const TURN_SECONDS: float = 0.5
## From so close to a wall, the least angle puts it in front of the camera. In the rooms
## the player never gets there.
const WALL_MARGIN: float = 0.25
## The enemies do not bring the camera closer: they move too much. What is nearer to it than
## the player, less this, is seen through. See robot.gdshaderinc.
const VEIL_MARGIN: float = 0.9
## How it comes closer: no faster than it needs to be in time, up to this, in m/s, and not until it needs START_SPEED. And how
## soon it gets to a speed, in m/s for each second.
const SHORTEN_SPEED: float = 24.0
const START_SPEED: float = 6.0
const SHORTEN_ACCELERATION: float = 180.0
## How it goes away again. Each metre that is left asks for this much speed, so that it ends softly.
const LENGTHEN_SPEED: float = 8.0
const LENGTHEN_ACCELERATION: float = 20.0
const LENGTH_GAIN: float = 4.0
## It only goes away after this long without anything in the way, and not for less than this: beside a row of things it stays
## where it is, instead of coming and going at each one.
const REST_SECONDS: float = 0.15
const SLACK: float = 0.3
## The same in the comfort mode.
const CALM_LENGTHEN_SPEED: float = 4.0
const CALM_LENGTHEN_ACCELERATION: float = 10.0
const CALM_REST_SECONDS: float = 0.3

@export var target: Player
var camera: Camera3D

## Turns around the player.
var _pivot: Node3D
## To the right of the player. The camera turns up and down around it.
var _arm: Node3D
## Distance to the camera in the last tick and in the one before.
var _length: float = DISTANCE
var _last_length: float = DISTANCE
var _length_speed: float = 0.0
var _clear_time: float = 0.0
## In radians per second, more or less.
var _turn_speed: float = 0.0
var _last_yaw: float = 0.0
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
	camera.near = NEAR
	camera.far = 600.0
	_arm.add_child(camera)
	camera.make_current()
	Settings.changed.connect(_fit)
	get_viewport().size_changed.connect(_fit)
	_fit()
	target.teleported.connect(_snap)
	_snap()


func _process(_delta: float) -> void:
	_show(Engine.get_physics_interpolation_fraction())


func _physics_process(delta: float) -> void:
	_last_center = _center
	_center = _above(target)
	_last_length = _length
	_follow_length(_look_ahead(delta), delta)


## From top to bottom, in degrees, on a screen with these proportions.
static func vertical_fov(size: Vector2, wide_degrees: float) -> float:
	return minf(rad_to_deg(2.0 * atan(tan(deg_to_rad(wide_degrees) / 2.0) * size.y / maxf(size.x, 1.0))), FOV)


func _fit() -> void:
	camera.fov = vertical_fov(get_viewport().get_visible_rect().size, Settings.data.view_degrees)


## frees: how close it has to be now, and in each part of what comes.
func _follow_length(frees: PackedFloat64Array, delta: float) -> void:
	var is_calm: bool = Settings.data.comfort
	var least: float = DISTANCE
	var needed: float = 0.0
	for i: int in frees.size():
		least = minf(least, frees[i])
		needed = maxf(needed, (_length - frees[i]) / maxf(AHEAD_SECONDS * i / AHEAD_STEPS, delta))
	var speed: float = 0.0
	if needed > (START_SPEED if _length_speed >= 0.0 else 0.0):
		speed = -minf(needed, SHORTEN_SPEED)
	_clear_time = _clear_time + delta if least > _length else 0.0
	if _clear_time >= (CALM_REST_SECONDS if is_calm else REST_SECONDS) and (least - _length > SLACK or _length_speed > 0.0):
		speed = minf((least - _length) * LENGTH_GAIN, CALM_LENGTHEN_SPEED if is_calm else LENGTHEN_SPEED)
	var away: float = CALM_LENGTHEN_ACCELERATION if is_calm else LENGTHEN_ACCELERATION
	var pace: float = away if speed > maxf(_length_speed, 0.0) else SHORTEN_ACCELERATION
	_length_speed = move_toward(_length_speed, speed, pace * delta)
	_length = clampf(_length + _length_speed * delta, 0.0, DISTANCE)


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
	return Vector3(player.global_position.x, player.eye_y + HEIGHT, player.global_position.z)


## How far the camera can be now and, in equal parts, until AHEAD_SECONDS from now, going on as they go and turn. Beyond a
## wall nothing counts: the player cannot get there.
func _look_ahead(delta: float) -> PackedFloat64Array:
	var origin: Vector3 = aim_origin(target)
	var aim: Vector3 = target.aim_direction()
	_turn_speed = lerpf(_turn_speed, angle_difference(_last_yaw, target.look_yaw) / delta, TURN_WEIGHT)
	_last_yaw = target.look_yaw
	var speed: Vector3 = Vector3(target.velocity.x, 0.0, target.velocity.z)
	var wish: Vector3 = target.wish()
	if wish.length() > 0.1 and not target.is_carried:
		# As soon as they set off, and not once they run.
		speed = wish * maxf(speed.length(), target.base_speed * target.speed_multiplier)
	var way: Vector3 = speed * AHEAD_SECONDS
	var center: Vector3 = _above(target)
	var reach: float = _reach(center, way)
	var frees: PackedFloat64Array = [_free_length(origin, aim)]
	for step: int in range(1, AHEAD_STEPS + 1):
		var part: float = float(step) / AHEAD_STEPS
		# The shoulder goes round them too.
		var turned: Basis = Basis(Vector3.UP, _turn_speed * minf(AHEAD_SECONDS * part, TURN_SECONDS))
		frees.append(_free_length(center + turned * (origin - center) + way * minf(part, reach), turned * aim))
	for direction: int in AROUND_DIRECTIONS:
		var aside: Vector3 = Basis(Vector3.UP, target.look_yaw + direction * TAU / AROUND_DIRECTIONS) * Vector3.FORWARD * AROUND
		if _reach(center, aside) >= 1.0:
			frees[AROUND_STEP] = minf(frees[AROUND_STEP], _free_length(origin + aside, aim) + AROUND_ROOM)
	return frees


## How much of this way they can do before a wall, from 0 to 1.
func _reach(origin: Vector3, way: Vector3) -> float:
	var length: float = way.length()
	if length < 0.01:
		return 0.0
	var free: float = _free_part(origin, way)
	return 1.0 if free == 1.0 else maxf(free - WALL_MARGIN / length, 0.0)


func _free_length(origin: Vector3, aim: Vector3) -> float:
	return DISTANCE * _free_part(origin, aim * -DISTANCE)


## How much of this motion the probe can do, from 0 to 1.
func _free_part(origin: Vector3, motion: Vector3) -> float:
	_query.transform.origin = origin
	_query.motion = motion
	return get_world_3d().direct_space_state.cast_motion(_query)[0]


static func farthest(pitch: float) -> float:
	return lerpf(DISTANCE, HIGH_DISTANCE, clampf(pitch / HIGH_PITCH, 0.0, 1.0))


## Places the camera for this frame. The next tick will apply the pending look in
## this same way.
func _show(fraction: float) -> void:
	var pending: Vector2 = target.intent.pending_look
	global_position = _last_center.lerp(_center, fraction)
	_pivot.rotation.y = target.look_yaw - pending.x
	_arm.rotation.x = clampf(target.look_pitch + pending.y, Player.MIN_PITCH, Player.MAX_PITCH)
	# The turn may have brought something in the way since the tick.
	var free: float = _free_length(_arm.global_position, -_arm.global_basis.z)
	var length: float = lerpf(_last_length, _length, fraction)
	if free < length:
		# It stays there: it does not come back as soon as the turn goes on.
		length = free
		_length = minf(_length, free)
		_last_length = minf(_last_length, free)
		_length_speed = 0.0
	camera.position.z = minf(length, farthest(_arm.rotation.x))
	RenderingServer.global_shader_parameter_set(&"veil_depth", veil_depth())


## How far from the camera the enemies are seen through. The scenes have a camera of their
## own, and there everybody is whole.
func veil_depth() -> float:
	return maxf(camera.position.z - VEIL_MARGIN, 0.0) if camera.is_current() else 0.0


## Goes straight to its place, without passing through the space in between.
func _snap() -> void:
	_center = _above(target)
	_last_center = _center
	_length = _free_length(aim_origin(target), target.aim_direction())
	_last_yaw = target.look_yaw
	_turn_speed = 0.0
	_length_speed = 0.0
	_clear_time = 0.0
	_last_length = _length
	_show(1.0)

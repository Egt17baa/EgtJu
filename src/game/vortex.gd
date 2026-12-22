class_name Vortex
extends Node3D
## The player's vortex: pulls loose debris in, keeps it in orbit and launches it.
## The rules are in VortexModel; here are the bodies. It stays at the player's
## vortex center. Place it after the player in the tree.

signal absorbed(debris: Debris)
signal launched(debris: Debris)
## A piece was spent to stop a hit, at that position.
signal shielded(position: Vector3)
## It burst. The pieces are already loose.
signal overloaded(position: Vector3)

const PULL_RADIUS: float = 10.0
const CAPTURE_RADIUS: float = 2.5
const PULL_SPEED: float = 17.0
## Sideways part of the pull, in the direction of the orbits.
const SWIRL_SPEED: float = 6.0
const PULL_ACCELERATION: float = 75.0
const PULL_RESPONSE: float = 9.0

## Stiffness of the spring that holds each piece in its orbit.
const ORBIT_FREQUENCY: float = 13.0
## How much of the player's speed the orbits follow without lagging behind.
const ORBIT_DRAG: float = 0.6
const ORBIT_SHRINK_RATE: float = 9.0
const SPIN_SPEED: float = 3.0
## Pieces spin much faster right after being captured.
const CAPTURE_SPIN: float = 16.0
const SPIN_DECAY: float = 2.5
## An overloaded vortex spins up to this much faster before it bursts.
const OVERLOAD_SPIN_UP: float = 1.6

## Angle from the aim up to which a target attracts the shot.
const AIM_CONE: float = deg_to_rad(20.0)
## Without a target, shots cross the center of the screen at this distance.
const AIM_DISTANCE: float = 40.0
const BURST_SPEED: float = 13.0
## After a burst it cannot absorb for a moment, or it would swallow it all again.
const BURST_RECOVERY: float = 0.8

@export var player: Player
var model: VortexModel = VortexModel.new()
## Returns the Array[Node3D] of live targets for the aim assist.
var target_provider: Callable

## Same order as in the model, which decides the place of each one in the orbit.
var _orbiting: Array[Debris] = []
var _time: float = 0.0
var _recovery: float = 0.0
var _obstacle_query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	_obstacle_query.collision_mask = Arena.LAYER_WORLD | Arena.LAYER_BARRIER
	_obstacle_query.margin = 0.04
	player.teleported.connect(_follow_teleport)
	_follow_teleport()


func _exit_tree() -> void:
	for piece: Debris in _orbiting.duplicate() as Array[Debris]:
		_forget(piece)
		piece.release(piece.global_transform, Vector3.ZERO)


func _physics_process(delta: float) -> void:
	global_position = player.vortex_center()
	_time += delta * (1.0 + OVERLOAD_SPIN_UP * model.overload_progress())
	_recovery = maxf(_recovery - delta, 0.0)
	var has_burst: bool = model.tick(delta)
	if player.intent.launch:
		_launch()
	if player.intent.absorb and _recovery <= 0.0 and not has_burst:
		_pull(delta)
	_move_orbits(delta)
	if has_burst:
		_burst()
	player.speed_multiplier = model.speed_multiplier()


## Spends the lightest piece to stop a hit. Returns false if there is none.
func try_shield() -> bool:
	var piece: Debris = _find(model.shield_hit())
	if piece == null:
		return false
	_forget(piece)
	piece.queue_free()
	shielded.emit(piece.global_position)
	return true


## Lets go of everything, outwards.
func release_all() -> void:
	for piece: Debris in _orbiting.duplicate() as Array[Debris]:
		_forget(piece)
		var from: Transform3D = _unblocked(piece, piece.global_transform)
		var outwards: Vector3 = (piece.global_position - global_position).normalized()
		piece.release(from, (outwards + Vector3.UP * 0.35) * BURST_SPEED)


func _burst() -> void:
	release_all()
	_recovery = BURST_RECOVERY
	overloaded.emit(global_position)


func _pull(delta: float) -> void:
	# By index: a listener of absorbed() could free a piece.
	for i: int in range(Debris.active.size() - 1, -1, -1):
		if _orbiting.size() >= VortexModel.MAX_ITEMS:
			return
		if i >= Debris.active.size():
			continue
		var piece: Debris = Debris.active[i]
		if piece.state != Debris.State.LOOSE or piece.is_queued_for_deletion():
			continue
		var offset: Vector3 = piece.global_position - global_position
		var distance: float = offset.length()
		if distance <= CAPTURE_RADIUS:
			_capture(piece)
		elif distance <= PULL_RADIUS:
			_attract(piece, offset, distance, delta)


## Steers the piece in a spiral towards the center. The heavy ones take longer.
func _attract(piece: Debris, offset: Vector3, distance: float, delta: float) -> void:
	var lightness: float = 1.0 - 0.4 * piece.mass_value / Debris.MASSES[Debris.Kind.CAR]
	var strength: float = lerpf(1.0, 0.45, distance / PULL_RADIUS) * lightness
	var wanted: Vector3 = offset / -distance * PULL_SPEED + _tangent(offset) * SWIRL_SPEED
	var acceleration: Vector3 = (wanted * strength - piece.linear_velocity) * PULL_RESPONSE
	acceleration = acceleration.limit_length(PULL_ACCELERATION * strength) - player.get_gravity()
	piece.apply_central_force(acceleration * piece.mass)
	piece.angular_velocity = piece.angular_velocity.lerp(_spin_axis(piece) * SPIN_SPEED * 2.0, 6.0 * delta)


func _capture(piece: Debris) -> void:
	if not model.try_absorb(piece.get_instance_id(), piece.mass_value):
		return
	_orbiting.append(piece)
	piece.tree_exiting.connect(_on_piece_exiting.bind(piece))
	piece.capture(_spin_axis(piece) * CAPTURE_SPIN)
	absorbed.emit(piece)


func _move_orbits(delta: float) -> void:
	var count: int = _orbiting.size()
	var carried: Vector3 = player.velocity * ORBIT_DRAG
	var shrink: float = 1.0 - exp(-ORBIT_SHRINK_RATE * delta)
	for i: int in count:
		var piece: Debris = _orbiting[i]
		var at: Vector3 = piece.global_position
		var target: Vector3 = global_position + VortexModel.orbit_offset(i, count, _time)
		# A critically damped spring: pieces swing in with the speed they bring.
		var pull: Vector3 = (target - at) * ORBIT_FREQUENCY
		piece.orbit_velocity += (pull - (piece.orbit_velocity - carried) * 2.0) * ORBIT_FREQUENCY * delta
		var spin: float = piece.orbit_spin.length()
		var axis: Vector3 = piece.orbit_spin / spin
		piece.orbit_spin = axis * lerpf(spin, SPIN_SPEED, 1.0 - exp(-SPIN_DECAY * delta))
		var turned: Basis = (Basis(axis, spin * delta) * piece.global_basis).orthonormalized()
		piece.move_in_orbit(Transform3D(turned, at + piece.orbit_velocity * delta), shrink)


func _launch() -> void:
	var shot: Dictionary = model.launch()
	if shot.is_empty():
		return
	var piece: Debris = _find(shot["id"])
	_forget(piece)
	var target: Node3D = _find_target()
	var direction: Vector3 = _shot_direction(piece.global_position, target)
	var from: Transform3D = _unblocked(piece,
			Transform3D(Basis.looking_at(direction), piece.global_position))
	# From where it really starts.
	direction = _shot_direction(from.origin, target)
	piece.launch(from, direction, shot["damage"])
	launched.emit(piece)


## The target closest to the center of the screen, inside the cone; null if none.
func _find_target() -> Node3D:
	if not target_provider.is_valid():
		return null
	var best: Node3D = null
	var smallest: float = AIM_CONE
	var targets: Array[Node3D] = target_provider.call()
	for target: Node3D in targets:
		var angle: float = player.aim_direction().angle_to(target.global_position - _aim_origin())
		if angle <= smallest and not target.is_queued_for_deletion():
			best = target
			smallest = angle
	return best


func _shot_direction(from: Vector3, target: Node3D) -> Vector3:
	if target == null:
		return from.direction_to(_aim_origin() + player.aim_direction() * AIM_DISTANCE)
	var at: Vector3 = target.global_position
	if target is CharacterBody3D:
		# Aims where it will be. Twice is precise enough for something this slow.
		for step: int in 2:
			var seconds: float = from.distance_to(at) / Debris.LAUNCH_SPEED
			at = target.global_position + (target as CharacterBody3D).velocity * seconds
	return from.direction_to(at)


## The camera turns around this point, so the line of the aim through it is
## exactly the center of the screen.
func _aim_origin() -> Vector3:
	return player.global_position + Vector3.UP * CameraRig.HEIGHT


## Orbits go through walls. This moves a piece back along the line from the center
## until its body fits, before it becomes solid again.
func _unblocked(piece: Debris, wanted: Transform3D) -> Transform3D:
	var motion: Vector3 = wanted.origin - global_position
	_obstacle_query.shape = piece.shape()
	_obstacle_query.transform = Transform3D(wanted.basis, global_position)
	_obstacle_query.motion = motion
	var fractions: PackedFloat32Array = get_world_3d().direct_space_state.cast_motion(_obstacle_query)
	return Transform3D(wanted.basis, global_position + motion * fractions[0])


func _find(id: int) -> Debris:
	for piece: Debris in _orbiting:
		if piece.get_instance_id() == id:
			return piece
	return null


func _forget(piece: Debris) -> void:
	_orbiting.erase(piece)
	model.remove(piece.get_instance_id())
	piece.tree_exiting.disconnect(_on_piece_exiting)


func _on_piece_exiting(piece: Debris) -> void:
	_forget(piece)


## The player jumped: the orbit goes along instead of flying across the roof.
func _follow_teleport() -> void:
	var jump: Vector3 = player.vortex_center() - global_position
	global_position += jump
	reset_physics_interpolation()
	for piece: Debris in _orbiting:
		piece.global_position += jump
		piece.reset_physics_interpolation()


## Direction in which the orbits turn.
func _tangent(offset: Vector3) -> Vector3:
	return offset.cross(Vector3.UP).normalized()


## Its own for each piece, and always the same.
func _spin_axis(piece: Debris) -> Vector3:
	var seed_value: float = float(piece.get_instance_id() % 997)
	return Vector3(sin(seed_value), 1.2, cos(seed_value * 1.7)).normalized()

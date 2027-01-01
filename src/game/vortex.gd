class_name Vortex
extends Node3D
## The player's vortex: pulls loose debris in, keeps it in orbit and launches it.
## The rules are in VortexModel; here are the bodies. It stays at the player's
## vortex center. Place it after the player in the tree.

signal absorbed(debris: Debris)
signal launched(debris: Debris)
## A piece stopped a hit, at that position.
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

## Loose pieces get out of the player's way with a push of limited strength.
const SHOVE_MARGIN: float = 0.7
## More room for each m/s of the player towards the piece, to have the time to move it.
const SHOVE_LOOKAHEAD: float = 0.17
const SHOVE_ACCELERATION: float = 100.0
const SHOVE_HEIGHT: float = 2.0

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
## Without a target, shots go to what the crosshair covers, up to this distance.
const AIM_DISTANCE: float = 100.0
## The player always stays this far from the walls, so this fits in the center.
const CLEAR_RADIUS: float = 0.35
const PUSH_STEPS: int = 8
## Air left between a pushed piece and the wall.
const PUSH_GAP: float = 0.03
const BURST_SPEED: float = 13.0
## After a burst it cannot absorb for a moment, or it would swallow it all again.
const BURST_RECOVERY: float = 0.8
const NO_TARGETS: Array[Node3D] = []

@export var player: Player
var model: VortexModel = VortexModel.new()
## An upgrade raises it.
var pull_radius: float = PULL_RADIUS
## Someone can close the glove: then it does not take anything, or does not launch it.
var can_take: bool = true
var can_launch: bool = true
## Returns the Array[Node3D] of live targets for the aim assist.
var target_provider: Callable

## Same order as in the model, which decides the place of each one in the orbit.
var _orbiting: Array[Debris] = []
var _time: float = 0.0
var _recovery: float = 0.0
var _path_query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _overlap_query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	var probe: SphereShape3D = SphereShape3D.new()
	probe.radius = CLEAR_RADIUS
	_path_query.shape = probe
	_path_query.collision_mask = Level.LAYER_WORLD | Level.LAYER_BARRIER | MovingLoad.LAYER
	_overlap_query.collision_mask = _path_query.collision_mask
	player.teleported.connect(_follow_teleport)
	_follow_teleport()


func _exit_tree() -> void:
	for piece: Debris in _orbiting.duplicate() as Array[Debris]:
		_forget(piece)
		piece.release(piece.global_transform, Vector3.ZERO)


func _physics_process(delta: float) -> void:
	global_position = player.vortex_center()
	_clear_the_view()
	_time += delta * (1.0 + OVERLOAD_SPIN_UP * model.overload_progress())
	_recovery = maxf(_recovery - delta, 0.0)
	var has_burst: bool = model.tick(delta)
	if player.intent.launch and can_launch and not has_burst:
		_launch()
	var is_pulling: bool = player.intent.absorb and can_absorb() and not has_burst
	if is_pulling:
		_pull(delta)
	# While there is room, what comes near is captured instead.
	if not is_pulling or _orbiting.size() >= VortexModel.MAX_ITEMS:
		_shove()
	_move_orbits(delta)
	if has_burst:
		_burst()
	player.speed_multiplier = model.speed_multiplier()
	# Last, or what was just captured or launched would show a tick late.
	player.show_load(model.load_ratio(), model.overload_progress())


## Not right after a burst, nor while it is closed.
func can_absorb() -> bool:
	return can_take and _recovery <= 0.0


## Stops a hit with the lightest piece, which may be spent. Returns false if there is none.
func try_shield() -> bool:
	var piece: Debris = _find(model.shield_hit())
	if piece == null:
		return false
	if not model.has_item(piece.get_instance_id()):
		_forget(piece)
		piece.queue_free()
	shielded.emit(piece.global_position)
	return true


## Hands over the heaviest piece, still as it orbited: whoever asks for it has to move it from
## then on. Null if there is none.
func give_heaviest() -> Debris:
	var piece: Debris = _find(model.give_heaviest())
	if piece != null:
		_forget(piece)
	return piece


## Pieces in orbit thin out where they would cover the character or an enemy.
func _clear_the_view() -> void:
	# Without anything in orbit, nothing thins out.
	if not _orbiting.is_empty():
		DebrisView.keep_clear(global_position, target_provider.call() if target_provider.is_valid() else NO_TARGETS)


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
		elif distance <= pull_radius:
			_attract(piece, offset, distance, delta)


## Keeps loose pieces from standing inside the player.
func _shove() -> void:
	var feet: Vector3 = player.global_position
	for piece: Debris in Debris.active:
		if piece.state != Debris.State.LOOSE:
			continue
		var offset: Vector3 = piece.global_position - feet
		if absf(offset.y) > SHOVE_HEIGHT:
			continue
		offset.y = 0.0
		var away: Vector3 = offset.normalized()
		var margin: float = SHOVE_MARGIN + SHOVE_LOOKAHEAD * maxf(player.velocity.dot(away), 0.0)
		var overlap: float = 1.0 - offset.length() / (Debris.footprint_radius(piece.kind) + margin)
		if overlap > 0.0:
			piece.apply_central_force(away * SHOVE_ACCELERATION * overlap * piece.mass)


## Whether anything in orbit breaks the dome of an escort.
func holds_heavy() -> bool:
	return _orbiting.any(Escort.breaks)


## Steers the piece in a spiral towards the center. The heavy ones take longer.
func _attract(piece: Debris, offset: Vector3, distance: float, delta: float) -> void:
	var lightness: float = 1.0 - 0.4 * piece.mass_value / Debris.MASSES[Debris.Kind.CAR]
	var strength: float = lerpf(1.0, 0.45, distance / pull_radius) * lightness
	var wanted: Vector3 = offset / -distance * PULL_SPEED + _tangent(offset) * SWIRL_SPEED
	var acceleration: Vector3 = (wanted * strength - piece.linear_velocity) * PULL_RESPONSE
	acceleration = acceleration.limit_length(PULL_ACCELERATION * strength) - player.get_gravity()
	piece.apply_central_force(acceleration * piece.mass)
	piece.pulled_tick = Engine.get_physics_frames()
	piece.angular_velocity = piece.angular_velocity.lerp(_spin_axis(piece) * SPIN_SPEED * 2.0, 6.0 * delta)


func _capture(piece: Debris) -> void:
	if not model.try_absorb(piece.get_instance_id(), piece.mass_value):
		return
	_begin_orbit(piece)
	absorbed.emit(piece)


func _begin_orbit(piece: Debris) -> void:
	_orbiting.append(piece)
	piece.tree_exiting.connect(_on_piece_exiting.bind(piece))
	piece.capture(_spin_axis(piece) * CAPTURE_SPIN)


## These are already in orbit, only to be seen: nobody is told.
func carry(pieces: Array[Debris]) -> void:
	for piece: Debris in pieces:
		if model.try_absorb(piece.get_instance_id(), piece.mass_value):
			_begin_orbit(piece)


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
		var next: Vector3 = at + piece.orbit_velocity * delta
		for load: MovingLoad in MovingLoad.active:
			# Something large on its way, unlike the walls, is right there to be seen: they go round it.
			next = load.keep_out(next, piece.size.length() * piece.visual_scale / 2.0)
		piece.move_in_orbit(Transform3D(turned, next), shrink)


func _launch() -> void:
	var shots: Array[Dictionary] = model.launch_volley()
	if shots.is_empty():
		return
	player.show_launch()
	var target: Node3D = _find_target()
	var aimed: Vector3 = Vector3.ZERO
	if target == null:
		aimed = CameraRig.aim_point(player, AIM_DISTANCE, Debris.LAUNCHED_MASK)
	for shot: Dictionary in shots:
		_launch_piece(_find(shot["id"]), shot["damage"], target, aimed)


func _launch_piece(piece: Debris, damage: float, target: Node3D, aimed: Vector3) -> void:
	_forget(piece)
	var direction: Vector3 = _shot_direction(piece.global_position, target, aimed)
	var from: Transform3D = _unblocked(piece,
			Transform3D(Basis.looking_at(direction), piece.global_position))
	# From where it really starts.
	direction = _shot_direction(from.origin, target, aimed)
	piece.launch(from, direction, damage)
	launched.emit(piece)


## What a launch would go to now, if nothing solid is in the way of the pieces either;
## null if there is none.
func clear_target() -> Node3D:
	var target: Node3D = _find_target()
	return target if target != null and is_in_sight(global_position, target) else null


## The target closest to the crosshair, inside the cone and in sight; null if none.
func _find_target() -> Node3D:
	if not target_provider.is_valid():
		return null
	var best: Node3D = null
	var smallest: float = AIM_CONE
	var from: Vector3 = CameraRig.aim_origin(player)
	var targets: Array[Node3D] = target_provider.call()
	for target: Node3D in targets:
		var angle: float = player.aim_direction().angle_to(target.global_position - from)
		if angle <= smallest and not target.is_queued_for_deletion() \
				and is_in_sight(from, target):
			best = target
			smallest = angle
	return best


## If there is nothing before it, other than what it is the middle of.
func is_in_sight(from: Vector3, target: Node3D) -> bool:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			from, target.global_position, _path_query.collision_mask)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit["collider"] is MovingLoad and target.get_parent() == hit["collider"]


## Towards the target, or towards the aimed point if there is none.
func _shot_direction(from: Vector3, target: Node3D, aimed: Vector3) -> Vector3:
	if target == null:
		return from.direction_to(aimed)
	var at: Vector3 = target.global_position
	if target is CharacterBody3D:
		# Aims where it will be. Twice is precise enough for something this slow.
		var moves: Vector3 = (target as CharacterBody3D).velocity
		if target is Enemy:
			moves = Vector3(moves.x * Enemy.pace, moves.y, moves.z * Enemy.pace)
		for step: int in 2:
			var seconds: float = from.distance_to(at) / Debris.LAUNCH_SPEED
			at = target.global_position + moves * seconds
	return from.direction_to(at)


## Orbits go through walls. This brings a piece back to this side, and pushes it
## out of whatever it overlaps, before it becomes solid again.
func _unblocked(piece: Debris, wanted: Transform3D) -> Transform3D:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	# A cast ignores what it overlaps at the start, so it is done with a sphere
	# that always fits there and not with the piece.
	_path_query.transform.origin = global_position
	_path_query.motion = wanted.origin - global_position
	var fraction: float = space.cast_motion(_path_query)[0]
	var placed: Transform3D = Transform3D(wanted.basis, global_position + _path_query.motion * fraction)
	_overlap_query.shape = piece.shape()
	var reach: float = piece.size.length() / 2.0
	for step: int in PUSH_STEPS:
		_overlap_query.transform = placed
		# Pairs of points: the deepest of the piece and the surface it went through.
		var contacts: PackedVector3Array = space.collide_shape(_overlap_query, 8)
		var push: Vector3 = Vector3.ZERO
		for i: int in range(0, contacts.size(), 2):
			var way_out: Vector3 = contacts[i + 1] - contacts[i]
			# Its middle is on this side, so this side is never farther than its
			# own reach. Sometimes the engine offers the far side of the wall.
			if way_out.length() > reach:
				way_out = way_out.normalized() * reach * -0.25
			if way_out.length_squared() > push.length_squared():
				push = way_out
		if push.is_zero_approx():
			break
		placed.origin += push + push.normalized() * PUSH_GAP
	return placed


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


## The player jumped: the orbit goes along instead of flying across the place.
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

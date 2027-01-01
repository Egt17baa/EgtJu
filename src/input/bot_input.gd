class_name BotInput
extends InputSource
## Plays on its own, for tests and screenshots (--bot): gathers debris, launches it
## at the targets and starts again. With a session it also leaves the red circles and the
## lines of the hunters, goes for what no dome covers and saves its load for the moments in which the guardian is open.

const TURN_SPEED: float = 4.0
## Starts launching with this load, well below the overload.
const FULL_LOAD: float = 45.0
const LAUNCH_PITCH: float = deg_to_rad(4.0)
const GATHER_PITCH: float = deg_to_rad(-9.0)
## Looks for debris a bit closer than the vortex reaches.
const STOP_DISTANCE: float = 5.0
const STUCK_SECONDS: float = 0.5
const DODGE_SECONDS: float = 0.8
## A piece that does not come in this long is caught somewhere: it forgets it for a while.
const PATIENCE: float = 3.0
const FORGET_SECONDS: float = 12.0
## Where it goes when it is stuck, and how much that turns each time: some way is free.
const DODGE_WAY: Vector2 = Vector2(-0.95, -0.3)
const DODGE_TURN: float = 2.4
## A full load goes to the generator, if it needs it, when no more enemies than these are left:
## it is its shield as well. And not for longer than that.
const FEED_ENEMIES: int = 2
const FEED_SECONDS: float = 12.0
## A generator with more than this left is let be.
const FED_ENOUGH: float = 0.25
const PATH_SECONDS: float = 0.5
## Changes sides this often, so that the shots of the drones do not follow it.
const WEAVE_SECONDS: float = 1.3

var player: Player
var vortex: Vortex
## Optional.
var session: GameSession
## Optional: with it, it feeds the generators of the endless mode.
var station: Station

var _launching: bool = false
var _stuck_time: float = 0.0
var _dodge_time: float = 0.0
var _dodges: int = 0
var _time: float = 0.0
var _wanted: Debris
var _wanted_time: float = 0.0
## Until when it leaves each piece alone, by its id.
var _ignored: Dictionary[int, float] = {}
## Until when it goes on feeding the generator.
var _feed_until: float = 0.0
var _way: PackedVector3Array = []
var _way_time: float = 0.0


func poll(delta: float) -> PlayerIntent:
	var intent: PlayerIntent = PlayerIntent.new()
	_time += delta
	var load_mass: float = vortex.model.load_mass()
	if load_mass >= FULL_LOAD:
		if not _launching:
			_feed_until = _time + FEED_SECONDS if session != null and session.enemies.size() <= FEED_ENEMIES else 0.0
		_launching = true
	elif load_mass <= 0.0:
		_launching = false
	if _launching and _is_waiting():
		_wait_for_heart(intent, delta)
	elif _launching and _time < _feed_until and _is_hungry():
		_go_to_feed(intent, delta)
	elif _launching:
		_attack(intent, delta)
	else:
		_gather(intent, delta)
	_leave_circles(intent)
	_leave_lines(intent)
	_avoid_obstacles(intent, delta)
	return intent


func _gather(intent: PlayerIntent, delta: float) -> void:
	intent.absorb = true
	intent.move = _weave()
	var piece: Debris = null
	for candidate: Debris in Debris.active:
		if candidate.state == Debris.State.LOOSE and _ignored.get(candidate.get_instance_id(), 0.0) < _time \
				and (piece == null or _distance(candidate) < _distance(piece)):
			piece = candidate
	if piece == null:
		return
	_wanted_time = _wanted_time + delta if piece == _wanted else 0.0
	_wanted = piece
	if _wanted_time > PATIENCE:
		_ignored[piece.get_instance_id()] = _time + FORGET_SECONDS
	_look_at(intent, piece.global_position, GATHER_PITCH, delta)
	if _distance(piece) > STOP_DISTANCE:
		intent.move = Vector2(0, 1)


func _is_hungry() -> bool:
	return station != null and not station.place.is_empty() \
			and not (station.is_on and station.grid.charge(station.place) > FED_ENOUGH)


## To its circle, and there it only waits: the generator takes what it wants.
func _go_to_feed(intent: PlayerIntent, delta: float) -> void:
	var at: Vector3 = station.generator.global_position
	_look_at(intent, at, 0.0, delta)
	if station.generator.covers(player.global_position):
		return
	if _time >= _way_time:
		_way_time = _time + PATH_SECONDS
		_way = session.ground().path(player.global_position, at)
	while not _way.is_empty() and Vector2(_way[0].x - player.global_position.x, _way[0].z - player.global_position.z).length() < 1.0:
		_way.remove_at(0)
	var goal: Vector3 = at if _way.is_empty() else _way[0]
	var way: Vector3 = (goal - player.global_position).rotated(Vector3.UP, -player.look_yaw)
	intent.move = Vector2(way.x, -way.z).normalized()


## The guardian is not worth a launch while nothing of it can be hurt.
func _is_waiting() -> bool:
	return Assist.is_guarded(session)


## The orbit is a shield meanwhile.
func _wait_for_heart(intent: PlayerIntent, delta: float) -> void:
	intent.move = _weave()
	intent.absorb = vortex.model.load_mass() < FULL_LOAD * 1.5
	_look_at(intent, session.guardian.global_position, 0.0, delta)


## The shortest way out of the first one that it is in.
func _leave_circles(intent: PlayerIntent) -> void:
	if session == null:
		return
	for child: Node in session.get_children():
		var zone: StrikeZone = child as StrikeZone
		if zone != null and zone.is_active() and zone.covers(player.global_position):
			var out: Vector3 = zone.position.direction_to(player.global_position).rotated(Vector3.UP, -player.look_yaw)
			intent.move = Vector2(out.x, -out.z).normalized() if out.length() > 0.1 else Vector2.RIGHT
			return


## Sideways off the line that a hunter has marked.
func _leave_lines(intent: PlayerIntent) -> void:
	if session == null:
		return
	for enemy: Enemy in session.enemies:
		var hunter: Hunter = enemy as Hunter
		if hunter != null and hunter.threatens(player.global_position):
			var out: Vector3 = hunter.way_out(player.global_position).rotated(Vector3.UP, -player.look_yaw)
			intent.move = Vector2(out.x, -out.z).normalized()
			return


func _attack(intent: PlayerIntent, delta: float) -> void:
	var target: Node3D = null
	if vortex.target_provider.is_valid():
		target = choose(vortex.target_provider.call() as Array[Node3D])
	intent.move = _weave()
	if target == null:
		_look_at(intent, player.global_position + player.aim_direction(), LAUNCH_PITCH, delta)
		intent.launch = true
		return
	var eye: Vector3 = CameraRig.aim_origin(player)
	var direction: Vector3 = eye.direction_to(target.global_position)
	# From the eye, which is over a shoulder: next to the target, whoever looks from the player never has it in the crosshair.
	_look_at(intent, player.global_position + target.global_position - eye, asin(direction.y), delta)
	intent.launch = player.aim_direction().angle_to(direction) < Vortex.AIM_CONE / 2.0


## The nearest, leaving for later those that a dome covers from where it is.
func choose(targets: Array[Node3D]) -> Node3D:
	var best: Node3D = null
	var best_covered: bool = true
	for candidate: Node3D in targets:
		var enemy: Enemy = Enemy.of(candidate)
		var covered: bool = session != null and enemy != null \
				and Escort.cover_of(session.enemies, enemy, player.global_position) != null
		if best == null or (best_covered and not covered) \
				or (covered == best_covered and _distance(candidate) < _distance(best)):
			best = candidate
			best_covered = covered
	return best


## Keeps moving sideways, as a person would.
func _weave() -> Vector2:
	return Vector2(1.0 if fmod(_time, WEAVE_SECONDS * 2.0) < WEAVE_SECONDS else -1.0, 0.0)


func _look_at(intent: PlayerIntent, at: Vector3, pitch: float, delta: float) -> void:
	var yaw: float = Assist.angles_to(player.global_position, at).x
	var most: float = TURN_SPEED * delta
	intent.look.x = clampf(-angle_difference(player.look_yaw, yaw), -most, most)
	intent.look.y = clampf(pitch - player.look_pitch, -most, most)


## If it wants to move and cannot, goes around for a while.
func _avoid_obstacles(intent: PlayerIntent, delta: float) -> void:
	var speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	var is_stuck: bool = intent.move != Vector2.ZERO and speed < 1.0
	_stuck_time = _stuck_time + delta if is_stuck else 0.0
	if _stuck_time > STUCK_SECONDS:
		_dodge_time = DODGE_SECONDS
		_dodges += 1
		_stuck_time = 0.0
	_dodge_time = maxf(_dodge_time - delta, 0.0)
	if _dodge_time > 0.0:
		intent.move = DODGE_WAY.rotated(DODGE_TURN * (_dodges - 1))


func _distance(node: Node3D) -> float:
	return node.global_position.distance_to(player.global_position)

class_name Tow
extends Errand
## To take something heavy somewhere: they come close and it is tied to the glove, and from then on
## it goes behind them, over the floor that they have walked. So there is nothing to steer nor to get
## stuck on. The weight is in how hard it is to start, and in that it does not stop at once.

## It is tied from this far, or from a bit further than its own size.
const HOOK_REACH: float = 3.0
const HOOK_ROOM: float = 1.6
## Of the thread, from the player to the middle of what they tow.
const THREAD: float = 3.5
const THREAD_ROOM: float = 1.9
## How fast the player goes while it does not move yet, and how fast it can start and stop, in m/s
## and in m/s for each second.
const HEAVE_SPEED: float = 0.9
const START: float = 1.5
## Of the speed of the step, the one with which it no longer holds them back.
const EASED: float = 0.85
const BRAKE: float = 2.2
## It may go faster than who tows it, to catch up.
const CATCH_UP: float = 1.35
const TURN_RATE: float = 2.4
## The last stretch, which it does by itself.
const SETTLE_SECONDS: float = 1.0
const SETTLE_SPEED: float = 5.0
const MOST_SETTLING: float = 4.0
## Between the player and its edge: they are pushed out, softly, so that it never goes over them.
const ROOM: float = 0.7
const PUSH_SPEED: float = 4.5
## Whoever leans on it slides along it, to one of its ends and past it. The other way if there is
## something there. In m/s and in seconds.
const SLIP_SPEED: float = 2.6
const SLIP_BLOCKED: float = 0.4
const SLIP_FORGET: float = 0.3
const SCRAPE_SECONDS: float = 0.16
const RUMBLE: float = 0.13
const GROAN_SECONDS: float = 0.9
const STEP: float = 0.25

enum Phase { GOING, TOWING, SETTLING, ENDING }

var _phase: Phase = Phase.GOING
var _load: Node3D
## Half of its longest and of its shortest side, and its height.
var _half: Vector2 = Vector2.ONE
var _height: float = 1.0
var _is_long_in_z: bool = true
var _to: Vector3 = Vector3.ZERO
var _whole_way: float = 1.0
var _has_told_half: bool = false
## Where the player has walked since it was tied, from what they tow to them.
var _trail: PackedVector3Array = []
var _speed: float = 0.0
var _phase_time: float = 0.0
var _settle_from: Vector3 = Vector3.ZERO
var _settle_seconds: float = 1.0
## The same, of how it is turned. NAN if it does not turn.
var _settle_yaw: float = 0.0
var _settle_turn: float = NAN
var _scrape_time: float = 0.0
var _groan_time: float = 0.0
## To which side they slide, 0 if to none, how long they have been stopped, and since they let go.
var _slip: float = 0.0
var _slip_stopped: float = 0.0
var _slip_idle: float = 0.0
var _thread: LightThread = LightThread.new()


func _ready() -> void:
	super()
	add_child(_thread)
	set_process(false)


## The thread is of what is seen, and not of the ticks.
func _process(_delta: float) -> void:
	var from: Vector3 = player.glove_position()
	var to: Vector3 = _load.get_global_transform_interpolated() * Vector3.UP * _height * 0.6
	to = to.move_toward(from, _half.x * 0.6)
	_thread.stretch(from, to, clampf(inverse_lerp(_thread_length() - 1.0, _thread_length() + 0.3, _apart(from, _load.position)), 0.0, 1.0))


func _begin() -> void:
	_phase = Phase.GOING
	_phase_time = 0.0
	_speed = 0.0
	_scrape_time = 0.0
	_groan_time = 0.0
	_has_told_half = false
	_slip = 0.0
	_trail.clear()
	var level: Level = session.arena as Level
	_load = level.tow_load(_step["load"]) if level != null else null
	if _load == null:
		push_warning("%s: nobody knows what %s is" % [_step["id"], _step["load"]])
		_load = Node3D.new()
		_load.position = _flat(player.global_position)
		session.arena.add_child(_load)
	_measure()
	_to = _at(_step["to"])
	# On its way there they walk as always.
	player.speed_limit = INF
	hud.objective.present(_step["text"], _step["hint"])
	_show_goal(_flat(_load.global_position), _hook_reach())
	_tell(&"start")


func _act(delta: float) -> void:
	_phase_time += delta
	match _phase:
		Phase.GOING:
			if _apart(player.global_position, _load.global_position) <= _hook_reach():
				_hook()
		Phase.TOWING:
			_pull(delta)
			_push_out(delta)
			if _goal.covers(player.global_position):
				_arrive()
		Phase.SETTLING:
			_settle()
			_push_out(delta)
		Phase.ENDING:
			_push_out(delta)
			if _phase_time >= REST_SECONDS and not hud.barks.is_busy():
				_end()


func _leave() -> void:
	set_process(false)
	_thread.hide()
	_load = null


## How fast it scrapes the floor, from 0 to 1.
func scraping() -> float:
	if not is_active():
		return 0.0
	match _phase:
		Phase.TOWING:
			return clampf(_speed / (_step.get("speed", 3.0) as float), 0.0, 1.0)
		Phase.SETTLING:
			var part: float = clampf(_phase_time / _settle_seconds, 0.0, 1.0)
			return 4.0 * part * (1.0 - part)
	return 0.0


## Where it is, while there is something to tow.
func load_place() -> Vector3:
	return _load.global_position


func _hook_reach() -> float:
	return maxf(HOOK_REACH, _half.x + HOOK_ROOM)


func _thread_length() -> float:
	return maxf(THREAD, _half.x + THREAD_ROOM)


## Of what is seen of it, whatever it is.
func _measure() -> void:
	var box: AABB = AABB()
	var inside: Transform3D = _load.global_transform.affine_inverse()
	for part: Node in _load.find_children("*", "VisualInstance3D", true, false):
		var seen: VisualInstance3D = part as VisualInstance3D
		if seen is Light3D:
			continue
		var its: AABB = inside * seen.global_transform * seen.get_aabb()
		box = its if box.size == Vector3.ZERO else box.merge(its)
	box = AABB(box.position * _load.global_basis.get_scale(), box.size * _load.global_basis.get_scale())
	_is_long_in_z = box.size.z >= box.size.x
	_half = Vector2(maxf(box.size.x, box.size.z), minf(box.size.x, box.size.z)) / 2.0
	_height = box.end.y


func _hook() -> void:
	_phase = Phase.TOWING
	_phase_time = 0.0
	_close_glove()
	player.show_pointing(0.8)
	player.speed_limit = HEAVE_SPEED
	_trail = [_flat(_load.global_position), _flat(player.global_position)]
	_whole_way = maxf(_apart(_load.global_position, _to), 1.0)
	_show_goal(_to, _step["radius"])
	set_process(true)
	session.sounded.emit(&"absorb", -8.0, 0.6)
	session.thudded.emit(_load.global_position, 0.25)
	_tell(&"hook")


func _pull(delta: float) -> void:
	_follow_steps()
	var gap: float = _length_of_trail() - _thread_length()
	var pace: float = _step.get("speed", 3.0)
	var wanted: float = clampf(gap * 2.2, 0.0, pace * CATCH_UP)
	_speed = move_toward(_speed, wanted, (START if wanted > _speed else BRAKE) * delta)
	# It weighs until it moves, and again whenever it stops.
	player.speed_limit = lerpf(HEAVE_SPEED, pace, clampf(_speed / pace / EASED, 0.0, 1.0))
	var before: Vector3 = _load.global_position
	_advance(_speed * delta)
	_turn(_load.global_position - before, delta)
	session.rumble = RUMBLE * clampf(_speed / pace, 0.0, 1.0)
	_sweep(delta)
	hud.objective.set_progress(1.0 - clampf(_apart(player.global_position, _to) / _whole_way, 0.0, 1.0))
	if not _has_told_half and _apart(player.global_position, _to) <= _whole_way / 2.0:
		_tell_half()


func _tell_half() -> void:
	_has_told_half = true
	_tell(&"half")


## Where the player is now goes at the end. If nothing is in between, the way is straight: what they
## walk around it, or back to it, does not count.
func _follow_steps() -> void:
	var at: Vector3 = _flat(player.global_position)
	if _apart(_trail[_trail.size() - 1], at) >= STEP:
		_trail.append(at)
	else:
		_trail[_trail.size() - 1] = at
	if _trail.size() > 2 and _is_clear(_trail[0], at):
		_trail = [_trail[0], at]


## For all its width.
func _is_clear(from: Vector3, to: Vector3) -> bool:
	var side: Vector3 = (to - from).cross(Vector3.UP).normalized() * _half.y
	var space: PhysicsDirectSpaceState3D = session.arena.get_world_3d().direct_space_state
	for off: Vector3 in [Vector3.ZERO, side, -side] as Array[Vector3]:
		var line: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from + off + Vector3.UP * 0.5, to + off + Vector3.UP * 0.5,
				Level.LAYER_WORLD | Level.LAYER_BARRIER)
		if not space.intersect_ray(line).is_empty():
			return false
	return true


func _length_of_trail() -> float:
	var length: float = 0.0
	for i: int in _trail.size() - 1:
		length += _apart(_trail[i], _trail[i + 1])
	return length


func _advance(metres: float) -> void:
	while metres > 0.0 and _trail.size() > 1:
		var left: float = _apart(_trail[0], _trail[1])
		if left > metres:
			_trail[0] = _trail[0].move_toward(_trail[1], metres)
			break
		metres -= left
		_trail.remove_at(0)
	_load.global_position = Vector3(_trail[0].x, _load.global_position.y, _trail[0].z)


## Its long side goes along its way, whichever end is ahead.
func _turn(way: Vector3, delta: float) -> void:
	if _speed < 0.2 or way.length() < 0.0005:
		return
	var course: float = atan2(way.x, way.z) + (0.0 if _is_long_in_z else PI / 2.0)
	var off: float = wrapf(course - _load.global_rotation.y, -PI / 2.0, PI / 2.0)
	_load.global_rotation.y += off * (1.0 - exp(-TURN_RATE * minf(_speed / 2.0, 1.0) * delta))


## Whatever lies loose ahead of it goes away, and it scrapes the floor.
func _sweep(delta: float) -> void:
	var at: Vector3 = _load.global_position
	for piece: Debris in Debris.active:
		if piece.state != Debris.State.LOOSE or piece.global_position.y > _height + 1.0:
			continue
		var reach: float = _half.x + Debris.footprint_radius(piece.kind)
		var away: Vector3 = _flat(piece.global_position - at)
		if away.length() < reach and away.length() > 0.01:
			piece.sleeping = false
			var out: Vector3 = away.normalized() * maxf(_speed, 1.0) * 1.6
			piece.linear_velocity = Vector3(out.x, minf(piece.linear_velocity.y, 1.0), out.z)
	if _speed < 0.3:
		return
	_scrape_time -= delta
	if _scrape_time <= 0.0:
		_scrape_time = SCRAPE_SECONDS
		var corner: Vector3 = _load.global_basis.orthonormalized() * Vector3(randf_range(-1.0, 1.0) * _half.y, 0.0, randf_range(-1.0, 1.0) * _half.x)
		session.scraped.emit(at + corner + Vector3.UP * 0.05, -_load.global_basis.z)
		session.dusted.emit(at + corner, Vector3.UP * 0.3, 0.25)
	_groan_time -= delta
	if _groan_time <= 0.0:
		_groan_time = GROAN_SECONDS * randf_range(0.8, 1.3)
		session.sounded.emit(&"creak", -23.0, randf_range(0.6, 0.75))


## It cannot catch them: it has no body, and would go through them. Nor is it a wall for them.
func _push_out(delta: float) -> void:
	var turned: Basis = _load.global_basis.orthonormalized()
	var local: Vector3 = turned.inverse() * _flat(player.global_position - _load.global_position)
	var half: Vector2 = Vector2(_half.y, _half.x) if _is_long_in_z else _half
	var over: Vector2 = Vector2(half.x + ROOM - absf(local.x), half.y + ROOM - absf(local.z))
	if minf(over.x, over.y) <= 0.0:
		player.drag = Vector3.ZERO
		_slip_idle += delta
		if _slip_idle > SLIP_FORGET:
			_slip = 0.0
		return
	var is_beside: bool = over.x < over.y
	var out: Vector3 = Vector3(signf(local.x) if local.x != 0.0 else 1.0, 0.0, 0.0) if is_beside \
			else Vector3(0.0, 0.0, signf(local.z) if local.z != 0.0 else 1.0)
	var push: Vector3 = turned * out * minf(minf(over.x, over.y) * 8.0 + 0.6, PUSH_SPEED)
	player.drag = push + _slide(turned, local, out, is_beside, delta)


## The way along it for whoever walks against it. The side is chosen once, or they would go back
## and forth in front of its middle.
func _slide(turned: Basis, local: Vector3, out: Vector3, is_beside: bool, delta: float) -> Vector3:
	var wish: Vector3 = turned.inverse() * player.wish()
	if wish.dot(out) > -0.2:
		_slip_idle += delta
		if _slip_idle > SLIP_FORGET:
			_slip = 0.0
		return Vector3.ZERO
	_slip_idle = 0.0
	var along: Vector3 = Vector3.BACK if is_beside else Vector3.RIGHT
	if _slip == 0.0:
		var side: float = wish.dot(along) if absf(wish.dot(along)) > 0.35 else local.dot(along)
		_slip = 1.0 if side >= 0.0 else -1.0
		_slip_stopped = 0.0
	var pace: float = (turned.inverse() * player.velocity).dot(along) * _slip
	_slip_stopped = _slip_stopped + delta if pace < SLIP_SPEED * 0.25 else 0.0
	if _slip_stopped > SLIP_BLOCKED:
		_slip = -_slip
		_slip_stopped = 0.0
	return turned * along * _slip * SLIP_SPEED


func _arrive() -> void:
	if not _has_told_half:
		_tell_half()
	_phase = Phase.SETTLING
	_phase_time = 0.0
	_settle_from = _load.global_position
	_settle_yaw = _load.global_rotation.y
	_settle_turn = NAN
	if _step["to"] is not Array and session.arena is Level:
		_settle_turn = (session.arena as Level).tow_turn(_step["load"], _step["to"])
	_settle_seconds = maxf(SETTLE_SECONDS, _apart(_settle_from, _to) / SETTLE_SPEED)
	player.speed_limit = INF
	session.rumble = RUMBLE
	hud.goal = Vector3.INF
	hud.objective.complete()


func _settle() -> void:
	var part: float = clampf(_phase_time / _settle_seconds, 0.0, 1.0)
	var eased: float = smoothstep(0.0, 1.0, part)
	var at: Vector3 = _settle_from.lerp(_to, eased)
	_load.global_position = Vector3(at.x, _load.global_position.y, at.z)
	if is_finite(_settle_turn):
		_load.global_rotation.y = lerp_angle(_settle_yaw, _settle_turn, eased)
	# Not on top of anybody.
	if part < 1.0 or (player.drag != Vector3.ZERO and _phase_time < _settle_seconds + MOST_SETTLING):
		return
	_phase = Phase.ENDING
	_phase_time = 0.0
	session.rumble = 0.0
	set_process(false)
	_thread.hide()
	_hide_goal()
	_open_glove(player.has_glove)
	session.thudded.emit(_to, 0.6)
	session.sounded.emit(&"set_down", -4.0, 1.0)
	_tell(&"done")

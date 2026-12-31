class_name Ride
extends Errand
## Something large floats, and they climb on it and fly it: it goes where they walk to, with the weight that it has. They
## take it through some circles of light in the air and it goes by itself into the place where it belongs, as they jump
## down. It cannot fall, nobody can fall from it, and what is solid is gone over.

const CLIMB_SECONDS: float = 1.0
const CLIMB_HEIGHT: float = 1.6
## In the comfort mode, so many times slower.
const CALM: float = 1.6
const HOP_SECONDS: float = 1.0
const HOP_HEIGHT: float = 1.2
const SPEED: float = 10.0
## How high its lowest part goes, and more in the middle of the way.
const HEIGHT: float = 3.4
## Through a circle of light, for a moment it goes faster.
const PUSH: float = 1.35
const PUSH_SECONDS: float = 0.7
const DOCK_SECONDS: float = 1.5
## Where they are, if it cannot get to the circle: it is taken there.
const PATIENCE: float = 25.0
const RUMBLE: float = 0.08

enum Phase { GOING, CLIMBING, RIDING, HOPPING, DOCKING, ENDING }

var _phase: Phase = Phase.GOING
var _phase_time: float = 0.0
var _load: Node3D
var _floating: FloatingLoad
var _ways: Array[Vector3] = []
var _index: int = 0
var _from: Vector3 = Vector3.ZERO
var _land: Vector3 = Vector3.ZERO
var _dock_from: Transform3D
var _push: float = 0.0
var _way_time: float = 0.0
var _has_told_half: bool = false


func _begin() -> void:
	_phase = Phase.GOING
	_phase_time = 0.0
	_index = 0
	_push = 0.0
	_has_told_half = false
	var level: Level = session.arena as Level
	_load = level.tow_load(_step["load"]) if level != null else null
	if _load == null:
		push_warning("%s: nobody knows what %s is" % [_step["id"], _step["load"]])
		_load = Node3D.new()
		_load.position = _flat(player.global_position)
		session.arena.add_child(_load)
	_ways.clear()
	for place: Variant in _step.get("via", []) as Array:
		_ways.append(_at(place))
	_ways.append(_at(_step["to"]))
	_land = _at(_step["to"])
	hud.objective.present(_step["text"], _step["hint"])
	_show_goal(_flat(_load.global_position), 3.0)
	_tell(&"start")


func _act(delta: float) -> void:
	_phase_time += delta
	match _phase:
		Phase.GOING:
			if _goal.covers(player.global_position):
				_climb()
		Phase.CLIMBING:
			_floating.move(Vector3.ZERO, HEIGHT, NAN, delta)
			var part: float = minf(_phase_time / (CLIMB_SECONDS * _calm()), 1.0)
			_carry(_arc(_from, _seat(), CLIMB_HEIGHT, part), delta)
			if part >= 1.0:
				_ride()
		Phase.RIDING:
			_fly(delta)
		Phase.HOPPING:
			var part: float = minf(_phase_time / (HOP_SECONDS * _calm()), 1.0)
			_dock()
			_carry(_arc(_from, _land, HOP_HEIGHT, part), delta)
			if part >= 1.0:
				_come_down()
		Phase.DOCKING:
			if _dock():
				_finish()
		Phase.ENDING:
			if _phase_time >= REST_SECONDS and not hud.barks.is_busy():
				_end()


func _leave() -> void:
	if player.is_carried:
		# Nobody stays in the air.
		player.is_carried = false
		player.teleport(_land)
	if _floating != null:
		_floating.free_body()
		_floating = null
	_load = null


## Where it is, while there is something to fly.
func load_place() -> Vector3:
	return _load.global_position


## How much it hums, from 0 to 1.
func hum() -> float:
	return clampf(0.25 + _floating.velocity.length() / 14.0, 0.0, 1.0) if _floating != null else 0.0


## If they are on it now.
func is_riding() -> bool:
	return is_active() and _phase == Phase.RIDING


## On top of it, a little behind its middle.
func _seat() -> Vector3:
	var top: Vector3 = Vector3(_floating.box.get_center().x, _floating.box.end.y, _floating.box.get_center().z)
	return _floating.body.global_transform * top


func _climb() -> void:
	_phase = Phase.CLIMBING
	_phase_time = 0.0
	_close_glove()
	_from = player.global_position
	_floating = FloatingLoad.new(_load, FloatingLoad.box_of(_load), session.arena)
	player.is_carried = true
	hud.goal = Vector3.INF
	session.sounded.emit(&"let_go", -10.0, 1.0)
	session.dusted.emit(_flat(_from), Vector3.UP * 3.0, 0.8)
	_tell(&"hook")


func _ride() -> void:
	_phase = Phase.RIDING
	_phase_time = 0.0
	session.sounded.emit(&"landing", -14.0, 1.3)
	_show_way()


func _show_way() -> void:
	_way_time = 0.0
	_show_goal(_ways[_index], _step["radius"])
	hud.objective.set_progress(float(_index) / _ways.size())


func _fly(delta: float) -> void:
	_way_time += delta
	_push = maxf(_push - delta / PUSH_SECONDS, 0.0)
	var at: Vector3 = _floating.body.global_position
	var way: Vector3 = _ways[_index]
	var wanted: Vector3 = player.wish() * SPEED * lerpf(1.0, PUSH, _push)
	if _way_time > PATIENCE:
		wanted = _flat(way - at).normalized() * SPEED
	wanted = _within(at, wanted)
	var faces: float = atan2(_floating.velocity.x, _floating.velocity.z) if _floating.velocity.length() > 1.5 else NAN
	_floating.move(wanted, HEIGHT, faces, delta)
	_carry(_seat(), delta)
	# They stand on it.
	player.velocity = Vector3.ZERO
	session.rumble = RUMBLE * clampf(_floating.velocity.length() / SPEED, 0.0, 1.0)
	if _apart(at, way) <= (_step["radius"] as float):
		_pass()


## Not over the edge of the part of the place where the step happens.
func _within(at: Vector3, wanted: Vector3) -> Vector3:
	# What it still goes before it stops.
	var stop: Vector3 = _floating.velocity * _floating.velocity.length() / (2.0 * FloatingLoad.ACCELERATION)
	var level: Level = session.arena as Level
	if level == null or not _step.has("area"):
		return wanted
	var area: PackedVector2Array = level.area(_step["area"])
	var is_in: Callable = func(way: Vector3) -> bool:
		var to: Vector3 = at + stop + way * 0.1
		return Geometry2D.is_point_in_polygon(Vector2(to.x, to.z), area)
	for way: Vector3 in [wanted, wanted * Vector3(1, 0, 0), wanted * Vector3(0, 0, 1)] as Array[Vector3]:
		if is_in.call(way):
			return way
	return Vector3.ZERO


func _pass() -> void:
	_index += 1
	_push = 1.0
	session.sounded.emit(&"goal", -9.0, 1.0 + 0.12 * _index)
	if not _has_told_half and _index * 2 >= _ways.size():
		_has_told_half = true
		_tell(&"half")
	if _index < _ways.size():
		_show_way()
		return
	_phase = Phase.HOPPING
	_phase_time = 0.0
	_from = player.global_position
	_dock_from = _floating.body.global_transform.orthonormalized()
	session.rumble = 0.0
	hud.goal = Vector3.INF
	_goal.stop()
	hud.objective.complete()
	session.sounded.emit(&"let_go", -14.0, 1.2)


## By itself, to where it stays. True once it is there.
func _dock() -> bool:
	var seconds: float = _phase_time if _phase == Phase.HOPPING else HOP_SECONDS * _calm() + _phase_time
	var part: float = clampf(seconds / DOCK_SECONDS, 0.0, 1.0)
	var to: Transform3D = (session.arena as Level).load_rest(_step["load"], _step["to"]) if session.arena is Level else Transform3D.IDENTITY
	if to == Transform3D.IDENTITY:
		to = Transform3D(_dock_from.basis, _land)
	_floating.put(_dock_from.interpolate_with(to, smoothstep(0.0, 1.0, part)))
	return part >= 1.0


func _come_down() -> void:
	player.is_carried = false
	player.global_position = _land
	player.velocity = Vector3.ZERO
	_phase = Phase.DOCKING
	_phase_time = 0.0
	session.sounded.emit(&"landing", -9.0, 1.1)
	session.thudded.emit(_land, 0.4)


func _finish() -> void:
	_phase = Phase.ENDING
	_phase_time = 0.0
	_hide_goal()
	_open_glove(player.has_glove)
	session.thudded.emit(_flat(_load.global_position), 0.5)
	session.sounded.emit(&"set_down", -4.0, 1.0)
	_tell(&"done")


func _carry(to: Vector3, delta: float) -> void:
	player.velocity = (to - player.global_position) / delta
	player.global_position = to


static func _calm() -> float:
	return CALM if Settings.data.comfort else 1.0


static func _arc(from: Vector3, to: Vector3, height: float, part: float) -> Vector3:
	# Slow at both ends: whoever watches from behind does not feel a blow.
	part = smoothstep(0.0, 1.0, part)
	var at: Vector3 = from.lerp(to, part)
	at.y += 4.0 * height * part * (1.0 - part)
	return at

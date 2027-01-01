class_name Hover
extends Errand
## Something heavy that no longer weighs: the glove lifts it off the floor and holds it ahead, where they look, and they
## take it through the air from one column of antigravity to the next. Between two of them it loses height, and near the
## floor it goes slowly. The last one keeps it, up in the air. Nothing can be lost: whoever goes without it finds it behind.

const HOOK_REACH: float = 3.0
const HOOK_ROOM: float = 1.8
## How far ahead of them it goes, how high, and how low it gets after so many seconds without a column, in m and in s.
const AHEAD: float = 6.8
const HIGH: float = 4.0
const LOW: float = 1.2
const LASTS: float = 9.0
## With all its height, and with none: how fast it goes at most.
const SPEED: float = 10.5
const LOW_SPEED: float = 6.0
const GAIN: float = 2.4
const LIFT_SECONDS: float = 0.9
const SETTLE_SECONDS: float = 1.1
## Whoever gets to a column has brought it, wherever it is, after so long.
const PATIENCE: float = 1.6
const RUMBLE: float = 0.08

enum Phase { GOING, HOLDING, SETTLING, ENDING }

var _phase: Phase = Phase.GOING
var _phase_time: float = 0.0
var _load: Node3D
var _floating: FloatingLoad
var _ways: Array[Vector3] = []
var _index: int = 0
var _power: float = 1.0
var _waited: float = 0.0
var _has_told_half: bool = false
var _from: Transform3D
var _thread: LightThread = LightThread.new()
var _reach: float = HOOK_REACH


func _ready() -> void:
	super()
	add_child(_thread)
	set_process(false)


func _process(_delta: float) -> void:
	var from: Vector3 = player.glove_position()
	var to: Vector3 = _load.get_global_transform_interpolated() * Vector3(0.0, _floating.box.get_center().y, 0.0)
	_thread.stretch(from, to.move_toward(from, 0.9), 0.4 + 0.4 * _power)


func _begin() -> void:
	_phase = Phase.GOING
	_phase_time = 0.0
	_index = 0
	_power = 1.0
	_waited = 0.0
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
	var box: AABB = FloatingLoad.box_of(_load)
	_reach = maxf(HOOK_REACH, maxf(box.size.x, box.size.z) / 2.0 + HOOK_ROOM)
	hud.objective.present(_step["text"], _step["hint"])
	_show_goal(_flat(_load.global_position), _reach)
	_tell(&"start")


func _act(delta: float) -> void:
	_phase_time += delta
	match _phase:
		Phase.GOING:
			if _apart(player.global_position, _load.global_position) <= _reach:
				_hook()
		Phase.HOLDING:
			_hold(delta)
		Phase.SETTLING:
			_settle()
		Phase.ENDING:
			if _phase_time >= REST_SECONDS and not hud.barks.is_busy():
				_end()


func _leave() -> void:
	set_process(false)
	_thread.hide()
	if _floating != null:
		_floating.free_body()
		_floating = null
	_load = null


## How much it hums, from 0 to 1.
func hum() -> float:
	return clampf(0.25 + _floating.velocity.length() / 14.0, 0.0, 1.0) if _floating != null else 0.0


## Where it is, while there is something to carry.
func load_place() -> Vector3:
	return _load.global_position


func _hook() -> void:
	_phase = Phase.HOLDING
	_phase_time = 0.0
	_close_glove()
	player.show_pointing(0.8)
	_floating = FloatingLoad.new(_load, FloatingLoad.box_of(_load), session.arena)
	set_process(true)
	session.sounded.emit(&"absorb", -8.0, 0.6)
	session.sounded.emit(&"let_go", -10.0, 0.8)
	session.dusted.emit(_flat(_load.global_position), Vector3.UP * 2.0, 0.8)
	_show_next()
	_tell(&"hook")


func _show_next() -> void:
	_waited = 0.0
	_show_goal(_ways[_index], _step["radius"])
	hud.objective.set_progress(float(_index) / _ways.size())


func _hold(delta: float) -> void:
	_power = maxf(_power - delta / LASTS, 0.0)
	var at: Vector3 = _floating.body.global_position
	var ahead: Vector3 = _flat(player.aim_direction()).normalized()
	var to: Vector3 = _flat(player.global_position) + ahead * AHEAD
	# Near the column it goes to it by itself: they do not have to be exact.
	var way: Vector3 = _ways[_index]
	if _apart(to, way) < (_step["radius"] as float) + 1.0:
		to = way
	var most: float = lerpf(LOW_SPEED, SPEED, minf(_power * 2.0, 1.0))
	var wanted: Vector3 = _flat(to - at) * GAIN
	if _phase_time < LIFT_SECONDS:
		wanted = Vector3.ZERO
	var course: float = atan2(ahead.x, ahead.z)
	_floating.move(wanted.limit_length(most), lerpf(LOW, HIGH, _power), course, delta)
	player.speed_limit = lerpf(LOW_SPEED, INF if _power > 0.3 else player.base_speed, clampf(_power / 0.3, 0.0, 1.0)) if _power < 0.3 else INF
	session.rumble = RUMBLE
	_waited = _waited + delta if _goal.covers(player.global_position) else 0.0
	if _apart(at, way) <= (_step["radius"] as float) or _waited >= PATIENCE:
		_arrive()


## Up again, with all its strength.
func _arrive() -> void:
	_index += 1
	_power = 1.0
	session.sounded.emit(&"goal", -10.0, 1.0 + 0.12 * _index)
	session.sounded.emit(&"let_go", -12.0, 1.1)
	session.dusted.emit(_ways[_index - 1], Vector3.UP * 3.0, 0.7)
	if not _has_told_half and _index * 2 >= _ways.size():
		_has_told_half = true
		_tell(&"half")
	if _index < _ways.size():
		_show_next()
		return
	_phase = Phase.SETTLING
	_phase_time = 0.0
	_from = _floating.body.global_transform
	player.speed_limit = INF
	session.rumble = 0.0
	hud.goal = Vector3.INF
	hud.objective.complete()


## The last column keeps it, as the act of the place will show it.
func _settle() -> void:
	var part: float = clampf(_phase_time / SETTLE_SECONDS, 0.0, 1.0)
	var to: Transform3D = (session.arena as Level).load_rest(_step["load"], _step["to"]) if session.arena is Level else Transform3D.IDENTITY
	if to == Transform3D.IDENTITY:
		to = Transform3D(_from.basis.orthonormalized(), _ways[_ways.size() - 1])
	_floating.put(_from.orthonormalized().interpolate_with(to, smoothstep(0.0, 1.0, part)))
	if part < 1.0:
		return
	_phase = Phase.ENDING
	_phase_time = 0.0
	set_process(false)
	_thread.hide()
	_hide_goal()
	_open_glove(player.has_glove)
	session.sounded.emit(&"set_down", -8.0, 1.2)
	_tell(&"done")

class_name Stroll
extends Errand
## A walk from one circle to another, or among several of them in any order. Each one is only
## stepped on: it starts to talk, and they can go on walking meanwhile. The circle is done when
## everything of it has been heard. It is what a step with `marks` and without `strikes` is.

## One of the circles of that step has been stepped on.
signal stepped_on(step: StringName, index: int)

## One that is stepped on takes at least this long.
const LEAST_SECONDS: float = 0.6
## A sentinel steps aside after a circle that has it this close.
const ASIDE_REACH: float = 12.0
## Metres between two drops that are heard to fall, when water falls from them.
const DROP_WAY: float = 1.4

enum Phase { GOING, HEARING, RESTING, ENDING }

var _phase: Phase = Phase.GOING
var _marks: Array = []
var _is_any: bool = false
## Of each one, if they can be done in any order.
var _goals: Array[GoalMark] = []
var _is_done: Array[bool] = []
## The one that goes on, or -1 among several of them.
var _index: int = -1
var _heard_time: float = 0.0
var _to_hear: float = 1.0
var _watchers: Array[Walker] = []
var _asides: Array[Vector3] = []
var _is_dripping: bool = false
var _last_drop: Vector3 = Vector3.ZERO


func _begin() -> void:
	_phase = Phase.GOING
	_index = -1
	_marks = _step["marks"]
	_is_any = _step.get("order", &"") == &"any"
	_is_done.clear()
	for mark: Dictionary in _marks:
		_is_done.append(false)
	for watcher: Dictionary in shown.call(_step.get("watchers", [])) as Array:
		_watchers.append(session.create_calm(_at(watcher["place"]), false))
		_asides.append(_at(watcher["aside"]) if watcher.has("aside") else Vector3.INF)
	_tell(&"start")
	if _is_any:
		hud.objective.present(_step["text"], _step["hint"])
		for mark: Dictionary in _marks:
			var goal: GoalMark = GoalMark.new()
			add_child(goal)
			goal.present(_at(mark["place"]), mark["radius"])
			_goals.append(goal)
			_tell(&"go", mark)
		_wander()
	else:
		_index = 0
		_go()


func _act(delta: float) -> void:
	if _is_dripping and not session.arena.has_signal(&"dripped"):
		_hear_drop(player.global_position)
	match _phase:
		Phase.GOING:
			if _is_any:
				_wander()
			elif _goal.covers(player.global_position):
				_step_on(_index)
		Phase.HEARING:
			_hear(delta)
		Phase.RESTING:
			_heard_time += delta
			if _heard_time >= REST_SECONDS:
				_go_on()
		Phase.ENDING:
			_heard_time += delta
			if _heard_time >= REST_SECONDS and not hud.barks.is_busy():
				_end()


func _leave() -> void:
	_drip(null)
	for goal: GoalMark in _goals:
		goal.queue_free()
	_goals.clear()
	for watcher: Walker in _watchers:
		if is_instance_valid(watcher):
			watcher.queue_free()
	_watchers.clear()
	_asides.clear()


## The circle that comes now.
func _go() -> void:
	_phase = Phase.GOING
	var mark: Dictionary = _marks[_index]
	hud.objective.present(mark["text"], _step["hint"])
	_show_goal(_at(mark["place"]), mark["radius"])
	_tell(&"go", mark)


## Among several: the arrow goes to the nearest one, and the first that is stepped on talks.
func _wander() -> void:
	var nearest: int = -1
	for i: int in _marks.size():
		if _is_done[i]:
			continue
		if nearest < 0 or _apart(_goals[i].position, player.global_position) < _apart(_goals[nearest].position, player.global_position):
			nearest = i
	if _goals[nearest].covers(player.global_position):
		_step_on(nearest)
	else:
		_aim(_flat(_goals[nearest].position))


func _step_on(index: int) -> void:
	_phase = Phase.HEARING
	_index = index
	_heard_time = 0.0
	var mark: Dictionary = _marks[index]
	stepped_on.emit(_step["id"], index)
	_tell(&"stay", mark)
	_to_hear = maxf(hud.barks.seconds_left(), LEAST_SECONDS)
	hud.goal = Vector3.INF
	session.point_of_interest = _at(mark["look"]) + Vector3.UP * EYE_HEIGHT if mark.has("look") else Vector3.INF
	for i: int in _goals.size():
		if i != index and not _is_done[i]:
			_goals[i].is_held = true


func _hear(delta: float) -> void:
	_heard_time += delta
	var is_over: bool = _heard_time >= LEAST_SECONDS and not hud.barks.is_busy()
	var goal: GoalMark = _goals[_index] if _is_any else _goal
	var part: float = 1.0 if is_over else clampf(1.0 - maxf(hud.barks.seconds_left(), LEAST_SECONDS - _heard_time) / _to_hear, 0.0, 1.0)
	goal.progress = maxf(goal.progress, part)
	hud.objective.set_progress((_is_done.count(true) + goal.progress) / _marks.size() if _is_any else goal.progress)
	if is_over:
		_complete(goal)


func _complete(goal: GoalMark) -> void:
	_is_done[_index] = true
	_heard_time = 0.0
	goal.stop()
	session.sounded.emit(&"goal", -14.0, 1.0)
	session.point_of_interest = Vector3.INF
	_send_aside(_flat(goal.position))
	_tell(&"done", _marks[_index])
	if _marks[_index].get("drips", false):
		_drip(player)
	var is_last: bool = _is_done.all(func(done: bool) -> bool: return done)
	if is_last or not _is_any:
		hud.objective.complete()
	_phase = Phase.ENDING if is_last else Phase.RESTING


func _go_on() -> void:
	if _is_any:
		# Whatever this one leaves to say goes first.
		if hud.barks.is_busy():
			return
		_phase = Phase.GOING
		for i: int in _goals.size():
			if not _is_done[i]:
				_goals[i].is_held = false
		_wander()
	else:
		_index += 1
		_go()


## From that circle on, and until the walk is over or left, water falls from them, where the place
## knows how to show it. There, what is heard is one of the drops that are seen.
func _drip(who: Node3D) -> void:
	_is_dripping = who != null
	_last_drop = player.global_position
	if session.arena.has_method(&"set_dripping"):
		session.arena.call(&"set_dripping", who)
	if session.arena.has_signal(&"dripped"):
		var dripped: Signal = Signal(session.arena, &"dripped")
		if dripped.is_connected(_hear_drop):
			dripped.disconnect(_hear_drop)
		if _is_dripping:
			dripped.connect(_hear_drop)


## Not all of them are.
func _hear_drop(at: Vector3) -> void:
	if _apart(_last_drop, at) > DROP_WAY:
		_last_drop = at
		session.sounded.emit(&"drip", randf_range(-21.0, -16.0), randf_range(0.8, 1.35))


## Whoever watches lets them pass, once they have been close.
func _send_aside(from: Vector3) -> void:
	for i: int in _watchers.size():
		if _asides[i].is_finite() and _apart(_watchers[i].global_position, from) <= ASIDE_REACH:
			_watchers[i].walk_away([_asides[i]] as Array[Vector3])
			_asides[i] = Vector3.INF

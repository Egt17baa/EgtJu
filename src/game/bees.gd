class_name Bees
extends Errand
## To lead the bees home: they follow the light of the glove, and each group that waits in the
## flowers comes along when they pass by. Halfway, some sentinels come and walk behind. They are not
## there to stop anybody.

## Of a group of flowers.
const REACH: float = 3.0
## Where they go in, over the circle, unless the place knows it better.
const HIVE_HEIGHT: float = 1.0
const SWARM_SPEED: float = 12.0
## The swarm goes by the glove, and to its side.
const SIDE: Vector3 = Vector3(0.5, 0.5, -0.3)
## The sentinels: how far behind they stay, how far of the hive they stop, and their light.
const BEHIND: float = 6.0
const HIVE_DISTANCE: float = 8.0
const GUARD_LIGHT: float = 0.45
## Enough to keep up with who leads the bees.
const GUARD_SPEED: float = 5.0
const GUARD_SECONDS: float = 0.8
const GUARD_GAP: float = 3.0
## With more lines than this waiting, the oldest one of ECO is not said.
const MOST_WAITING: int = 3

enum Phase { GATHERING, GOING_HOME, ENTERING, ENDING }

var _phase: Phase = Phase.GATHERING
var _cloud: BeeCloud
var _flowers: Array[Vector3] = []
var _is_taken: Array[bool] = []
var _home: Vector3 = Vector3.ZERO
var _door: Vector3 = Vector3.ZERO
var _guards: Array[Walker] = []
var _guard_time: float = 0.0
var _phase_time: float = 0.0


func _begin() -> void:
	_phase = Phase.GATHERING
	_phase_time = 0.0
	_close_glove()
	_home = _at(_step["home"])
	_door = (session.arena.get_script() as Script).get_script_constant_map().get("HIVE_DOOR", _home + Vector3.UP * HIVE_HEIGHT)
	for flower: StringName in _step["flowers"]:
		_flowers.append(_at(flower))
		_is_taken.append(false)
	# The bees are of the place: the first group is the one that comes out of the house, and then the ones of each bed.
	_cloud = session.arena.get(&"bees")
	_cloud.speed = SWARM_SPEED
	_cloud.join(0)
	_shine()
	hud.objective.present(_step["text"], _step["hint"])
	_look_for_flowers()
	_tell(&"start")


func _act(delta: float) -> void:
	_phase_time += delta
	if _phase < Phase.ENTERING:
		_cloud.target = _swarm_place()
	_lead_guards(delta)
	match _phase:
		Phase.GATHERING:
			_look_for_flowers()
		Phase.GOING_HOME:
			if _goal.covers(player.global_position):
				_send_home()
		Phase.ENTERING:
			if _cloud.is_inside():
				_phase = Phase.ENDING
				_phase_time = 0.0
				_open_glove(player.has_glove)
				player.speed_limit = INF
				_tell(&"done")
		Phase.ENDING:
			if _phase_time >= REST_SECONDS and not hud.barks.is_busy():
				_end()


func _leave() -> void:
	_cloud = null
	_is_taken.fill(true)
	_shine()
	for guard: Walker in _guards:
		if is_instance_valid(guard):
			guard.queue_free()
	_guards.clear()
	_flowers.clear()
	_is_taken.clear()


## The ones that fly now; null if there are none.
func swarm() -> BeeCloud:
	return _cloud if is_active() else null


## Of the beds where some still wait, the nearest one. Vector3.INF if there is none.
func nearest_bed() -> Vector3:
	var nearest: Vector3 = Vector3.INF
	for i: int in _flowers.size():
		if not _is_taken[i] and (not nearest.is_finite()
				or _apart(_flowers[i], player.global_position) < _apart(nearest, player.global_position)):
			nearest = _flowers[i]
	return nearest


func _swarm_place() -> Vector3:
	return player.glove_position() + Basis(Vector3.UP, player.look_yaw) * SIDE


## The beds where there are still bees to take.
func _shine() -> void:
	var left: Array[StringName] = []
	for i: int in _flowers.size():
		if not _is_taken[i]:
			left.append(_step["flowers"][i])
	session.arena.call(&"mark_flowers", left)


## Any that they pass by; the arrow goes to the nearest one.
func _look_for_flowers() -> void:
	var nearest: int = -1
	for i: int in _flowers.size():
		if _is_taken[i]:
			continue
		if _apart(_flowers[i], player.global_position) <= REACH:
			_take(i)
			return
		if nearest < 0 or _apart(_flowers[i], player.global_position) < _apart(_flowers[nearest], player.global_position):
			nearest = i
	if nearest >= 0:
		_aim(_flowers[nearest])


func _take(index: int) -> void:
	_is_taken[index] = true
	_shine()
	_cloud.join(index + 1)
	var taken: int = _is_taken.count(true)
	hud.objective.set_progress(float(taken) / _flowers.size())
	session.sounded.emit(&"goal", -15.0, 0.9 + 0.09 * taken)
	var guards: Dictionary = _step.get("guards", {})
	var brings_guards: bool = taken == guards.get("after", 0)
	_do(StringName("group_%d" % taken))
	_talk(StringName("group_%d" % taken), brings_guards)
	if brings_guards:
		_call_guards(guards["places"])
	if taken == _flowers.size():
		_phase = Phase.GOING_HOME
		hud.objective.present(_step["home_text"], _step["home_hint"])
		_show_goal(_home, _step["radius"])


## They can go from one to the next faster than anybody talks.
func _talk(moment: StringName, comes_first: bool) -> void:
	var lines: Array[Dictionary] = []
	lines.assign(_of(_step.get("barks", []), moment))
	if comes_first:
		hud.barks.say_next(lines)
	else:
		for line: Dictionary in lines:
			hud.barks.say(line["speaker"], line["text"])
	for i: int in hud.barks.waiting() - MOST_WAITING:
		hud.barks.drop_oldest(&"eco")


func _send_home() -> void:
	_phase = Phase.ENTERING
	_phase_time = 0.0
	hud.objective.complete()
	_hide_goal()
	session.point_of_interest = _door
	_cloud.target = _door
	_cloud.enter(_door)


func _call_guards(places: Array) -> void:
	_guard_time = 0.0
	for place: StringName in places:
		var guard: Walker = session.create_calm(_at(place), false)
		guard.calm_light.power = GUARD_LIGHT
		guard.calm_speed = GUARD_SPEED
		_guards.append(guard)


## Behind the player, each one at its place, and never close to the hive.
func _lead_guards(delta: float) -> void:
	_guard_time -= delta
	if _guard_time > 0.0 or _guards.is_empty():
		return
	_guard_time = GUARD_SECONDS
	var grid: WalkGrid = session.ground()
	for i: int in _guards.size():
		var guard: Walker = _guards[i]
		var at: Vector3 = guard.global_position
		var gap: Vector3 = _flat(at - player.global_position)
		var room: float = BEHIND + GUARD_GAP * 0.5 * i
		if gap.length() <= room + 0.8 or grid.is_empty():
			guard.walk_away([] as Array[Vector3])
			continue
		var way: Array[Vector3] = []
		for corner: Vector3 in grid.path(at, player.global_position):
			if _apart(corner, _home) < HIVE_DISTANCE:
				break
			way.append(corner)
			if _apart(corner, player.global_position) < room:
				break
		# The last stretch only up to there.
		if not way.is_empty():
			var last: Vector3 = way.back()
			var before: Vector3 = way[way.size() - 2] if way.size() > 1 else at
			while _apart(last, player.global_position) < room and _apart(last, before) > 0.5:
				last = last.move_toward(before, 0.5)
			way[way.size() - 1] = last
		# Of two that are close, the one that is further waits.
		for other: Walker in _guards:
			if other != guard and _apart(other.global_position, at) < GUARD_GAP \
					and _apart(other.global_position, player.global_position) < gap.length():
				way.clear()
		guard.walk_away(way)

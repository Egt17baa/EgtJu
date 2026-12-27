class_name Errand
extends Node
## A step of the story that is done by walking, with nobody to fight: nothing hurts, nothing is
## pressed, and it can be neither lost nor failed. Each kind of them says what happens; what all
## of them share is here: the names of the place, what is said and done at each moment, the
## circle to go to, and leaving everything as it was, whenever it is stopped.

signal ended

const EYE_HEIGHT: float = 1.4
## Between two texts of the panel, once a part is done.
const REST_SECONDS: float = 0.5

var session: GameSession
var player: Player
var vortex: Vortex
var hud: Hud
var story: DialogueScript
## Of an Array of barks, acts or watchers, the ones for this game.
var shown: Callable = func(items: Array) -> Array: return items

var _step: Dictionary = {}
var _goal: GoalMark = GoalMark.new()
## Since it began.
var _time: float = 0.0


func _ready() -> void:
	add_child(_goal)
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	_time += delta
	_act(delta)


## looks: the player has just appeared there, and turns to where they have to go.
func play(step: Dictionary, looks: bool = false) -> void:
	stop()
	_step = step
	_time = 0.0
	session.is_harmless = true
	player.speed_limit = step.get("speed", INF)
	_open_glove(player.has_glove)
	if step.has("start"):
		player.teleport(_at(step["start"]))
		looks = true
	set_physics_process(true)
	_begin()
	if looks and hud.goal.is_finite():
		player.look_yaw = Assist.angles_to(player.global_position, hud.goal).x
		player.look_pitch = Player.START_PITCH
		player.teleport(player.global_position)


## At any moment. What has already changed in the place stays.
func stop() -> void:
	if not is_active():
		return
	set_physics_process(false)
	_leave()
	_goal.stop()
	hud.goal = Vector3.INF
	hud.objective.hide()
	hud.barks.clear()
	player.speed_limit = INF
	player.drag = Vector3.ZERO
	player.is_carried = false
	_open_glove(true)
	session.point_of_interest = Vector3.INF
	session.rumble = 0.0


func is_active() -> bool:
	return is_physics_processing()


# ---- For each kind

func _begin() -> void:
	pass


## On each tick.
func _act(_delta: float) -> void:
	pass


## What only this kind has to put back.
func _leave() -> void:
	pass


# ---- What they share

func _end() -> void:
	stop()
	ended.emit()


## A point of the place, by its name or by its numbers. Whatever the place does not know is where
## the player is, so that the story goes on.
func _at(place: Variant) -> Vector3:
	if place is Array:
		return Vector3(place[0], 0.0, place[1])
	var level: Level = session.arena as Level
	var known: Vector3 = level.point(place) if level != null else Vector3.INF
	if known.is_finite():
		return known
	push_warning("%s: nobody knows where %s is" % [_step["id"], place])
	return player.global_position


## What belongs to that moment: things happen, and somebody talks about them.
func _tell(moment: StringName, from: Dictionary = _step) -> void:
	_do(moment, from)
	for bark: Dictionary in _of(from.get("barks", []), moment):
		hud.barks.say(bark["speaker"], bark["text"])


func _do(moment: StringName, from: Dictionary = _step) -> void:
	for act: Dictionary in _of(from.get("acts", []), moment):
		session.begin_act(act["act"])


func _of(items: Array, moment: StringName) -> Array:
	return (shown.call(items) as Array).filter(func(item: Dictionary) -> bool: return item["at"] == moment)


## Where to go now, for the arrow, for the camera of one hand and for whoever plays by itself.
func _aim(at: Vector3) -> void:
	hud.goal = at + Vector3.UP * EYE_HEIGHT if at.is_finite() else Vector3.INF
	session.point_of_interest = hud.goal


func _show_goal(at: Vector3, radius: float) -> void:
	_goal.present(at, radius)
	_aim(at)


func _hide_goal() -> void:
	_goal.stop()
	_aim(Vector3.INF)


func _open_glove(is_open: bool) -> void:
	vortex.can_take = is_open
	vortex.can_launch = is_open


## What it was carrying falls there, and it takes nothing else.
func _close_glove() -> void:
	var carried: Array[Debris] = Debris.active.filter(func(piece: Debris) -> bool:
		return piece.state == Debris.State.ORBITING)
	vortex.release_all()
	for piece: Debris in carried:
		piece.linear_velocity *= CampaignDirector.LET_GO
	_open_glove(false)


static func _flat(from: Vector3) -> Vector3:
	return from * Vector3(1.0, 0.0, 1.0)


static func _apart(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Something loose slides along the floor that way: the slowest one of those that will pass by the
## player.
func _drag_piece(way: Vector3, speed: float, lift: float) -> void:
	const REACH: float = 16.0
	const SIDE: float = 7.0
	const LEAST: float = 1.5
	var best: Debris = null
	for piece: Debris in Debris.active:
		if piece.state != Debris.State.LOOSE:
			continue
		var offset: Vector3 = _flat(piece.global_position - player.global_position)
		var ahead: float = offset.dot(way)
		if offset.length() < LEAST or ahead < -REACH or ahead > REACH / 2.0 or (offset - way * ahead).length() > SIDE:
			continue
		if best == null or piece.linear_velocity.length() < best.linear_velocity.length():
			best = piece
	if best == null:
		return
	best.sleeping = false
	best.linear_velocity = way * speed + Vector3.UP * lift
	session.scraped.emit(best.global_position, way)

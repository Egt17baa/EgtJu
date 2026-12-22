class_name Tutorial
extends Node
## The training: one goal after another, which ends when the player does it, however
## they do. Nothing here can hurt.

signal ended

## Between a goal done and the next.
const REST_SECONDS: float = 1.4
## Of the test shot: time between shots, and from how far it comes.
const SHOT_SECONDS: float = 2.4
const FIRST_SHOT_SECONDS: float = 3.0
const SHOT_DISTANCE: float = 13.0
const SHOT_HEIGHT: float = 1.6
## In a small room they come from closer, but not from closer than this if there is another side.
const SHOT_ROOM: float = 7.0
const WALL_DISTANCE: float = 0.5
## Directions in which to look for a clear way, starting in front of the player.
const SHOT_ANGLES: Array[float] = [0.0, 0.35, -0.35, 0.8, -0.8, 1.4, -1.4, 2.2, -2.2, PI]

var session: GameSession
var player: Player
var vortex: Vortex
var hud: Hud
## If there are touch controls: they are the only ones then, even with a gamepad.
var is_touch: bool = false

var _goals: Array = []
var _index: int = 0
var _progress: float = 0.0
var _is_done: bool = false
var _wait: float = 0.0


func _ready() -> void:
	set_physics_process(false)
	vortex.absorbed.connect(func(_piece: Debris) -> void: _count(&"absorb"))
	vortex.launched.connect(func(_piece: Debris) -> void: _count(&"launch"))
	vortex.shielded.connect(func(_at: Vector3) -> void: _count(&"shield"))
	Settings.changed.connect(_on_settings_changed)


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _is_done:
		if _wait <= 0.0 and not hud.barks.is_busy():
			_index += 1
			_start_goal()
		return
	match goal():
		&"move":
			_add(Vector2(player.velocity.x, player.velocity.z).length() * delta)
		&"look":
			# With one hand the view turns by itself, as they walk.
			_add(rad_to_deg(player.intent.look.length()))
		&"absorb":
			if Settings.data.is_one_handed() and Assist.is_full(vortex.model):
				# A few heavy pieces are all that it takes by itself.
				_add(_goals[_index]["amount"])
		&"shield":
			if _wait <= 0.0 and vortex.model.load_mass() > 0.0:
				_wait = SHOT_SECONDS
				_fire()


func play(goals: Array) -> void:
	_goals = goals
	_index = 0
	set_physics_process(true)
	_start_goal()


func stop() -> void:
	set_physics_process(false)
	hud.objective.hide()
	hud.barks.clear()
	session.clear_enemies()


func is_active() -> bool:
	return is_physics_processing()


## Leaves the rest for another day.
func skip() -> void:
	if is_active():
		_end()


## What has to be done now; empty between two goals, and when there is no training.
func goal() -> StringName:
	return _goals[_index]["id"] if is_active() and not _is_done else &""


## With one hand the glove absorbs by itself, but not before its turn to be learned.
func keeps_glove_closed() -> bool:
	return is_active() and _index < _goals.find_custom(func(one: Dictionary) -> bool: return one["id"] == &"absorb")


## How to do it with the controls that there are.
func _hint() -> String:
	var data: SettingsData = Settings.data
	var controls: String = "touch" if is_touch else "desktop"
	if data.is_one_handed():
		controls = "one_finger" if is_touch else "keys_left" if data.hands == SettingsData.Hands.LEFT else "keys_right"
	elif is_touch and data.swap_sides:
		controls = "touch_swapped"
	return DialogueScript.hint(_goals[_index], controls)


func _on_settings_changed() -> void:
	if is_active() and _index < _goals.size():
		hud.objective.set_hint(_hint())


func _start_goal() -> void:
	if _index >= _goals.size():
		_end()
		return
	var next: Dictionary = _goals[_index]
	_is_done = false
	_progress = 0.0
	_wait = FIRST_SHOT_SECONDS
	hud.barks.interrupt(&"eco", next["intro"])
	hud.objective.present(next["text"], _hint())


func _count(id: StringName) -> void:
	if goal() == id:
		_add(1.0)


func _add(amount: float) -> void:
	var next: Dictionary = _goals[_index]
	_progress += amount
	hud.objective.set_progress(_progress / float(next["amount"]))
	# The sum of many small steps.
	if _progress >= float(next["amount"]) - 0.0001:
		_is_done = true
		_wait = REST_SECONDS
		hud.objective.complete()
		hud.barks.interrupt(&"eco", next["done"])


## At the player, from the first side with enough room, or from the one that has the most.
func _fire() -> void:
	var target: Vector3 = player.vortex_center()
	var from: Vector3 = target
	var longest: float = 0.0
	for angle: float in SHOT_ANGLES:
		var way: Vector3 = Basis(Vector3.UP, player.look_yaw + angle) * Vector3.FORWARD * SHOT_DISTANCE \
				+ Vector3.UP * SHOT_HEIGHT
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				target, target + way, Level.LAYER_WORLD | Level.LAYER_BARRIER)
		var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(query)
		var room: float = SHOT_DISTANCE if hit.is_empty() \
				else target.distance_to(hit["position"] as Vector3) - WALL_DISTANCE
		if room > longest:
			longest = room
			from = target + way.normalized() * room
		if room >= SHOT_ROOM:
			break
	# Where they will be if they keep running.
	var seconds: float = from.distance_to(target) / Projectile.SPEED
	target += Vector3(player.velocity.x, 0.0, player.velocity.z) * seconds
	session.fire(from, from.direction_to(target))


func _end() -> void:
	stop()
	ended.emit()

class_name Marks
extends Node
## A stretch of the story that is walked: one circle after another, each one of which fills up
## while the player stands in it. It cannot be lost, and leaving a circle only pauses it. In the
## ending that closes the cage, ECO loses something with each one; in the other, the station
## falls apart around the player.

## The last one is done.
signal ended
## They have to go to another of the circles of that step.
signal mark_started(step: StringName, index: int)

## IDLE between two stretches; LISTENING to what a circle leaves behind, before the next one.
enum Phase { IDLE, GOING, LISTENING, ENDING }

const EYE_HEIGHT: float = 1.4
## Until it ends, once the last one is done: for the glove to leave the hand, and for the
## capsule to start.
const GLOVE_SECONDS: float = 0.4
const LAUNCH_SECONDS: float = 0.9
const LAUNCH_RUMBLE: float = 0.7

## The core drags the player and everything around them. The loose pieces go first, so that it
## is understood before it is felt.
const CORE: Vector3 = Vector3(0.0, 0.0, -19.0)
const PULL_DELAY: float = 0.5
const PULL_RISE: float = 0.5
const DRAG_SECONDS: float = 0.3
const DRAG_SPEED: float = 9.0
const DRAG_LIFT: float = 1.5
## Where the pieces that will pass by the player are: beyond them, and not far to a side.
const DRAG_REACH: float = 14.0
const DRAG_SIDE: float = 5.0
const DRAG_LEAST: float = 1.5
const PULL_SOUND_SECONDS: float = 1.2

## The core goes out for an instant when it loses something: when it is dark, when it starts
## to come back and when it is back.
const BLINK: Vector3 = Vector3(0.08, 0.38, 0.9)

const STRIKE_RADIUS: float = 2.4
const STRIKE_WARNING: float = 1.2
const STRIKE_REACH: float = 9.0
const STRIKE_DAMAGE: float = 5.0
const LEAST_HEALTH: float = 20.0
const HELD_SECONDS: float = 1.5
const RUMBLE: float = 0.32

## ECO, already free, on the other side of the window of VEGA-7.
const WINDOW_MARK: int = 2
const WINDOW_PLACE: Vector3 = Vector3(30.0, 6.0, 2.0)
const WINDOW_REACH: float = 9.0
## In front of the glass, where the sky is painted.
const WINDOW_GAP: float = 0.03
const LIGHT_OUTSIDE: Shader = preload("res://src/levels/light_outside.gdshader")
const WINDOW_STRENGTH: float = 0.6
const WINDOW_TALKING: float = 1.5
const WINDOW_SECONDS: float = 2.0
## Of a sentinel that is not talking, while another one, or this one, does.
const QUIET_LIGHT: float = 0.5

var session: GameSession
var player: Player
var vortex: Vortex
var hud: Hud
var story: DialogueScript
## Of an Array of barks or watchers, the ones for this game.
var shown: Callable = func(items: Array) -> Array: return items

var _phase: Phase = Phase.IDLE
var _step: Dictionary = {}
var _marks: Array = []
var _index: int = 0
var _goal: GoalMark = GoalMark.new()
## From 0 to 1.
var _filled: float = 0.0
var _has_entered: bool = false
var _held_time: float = 0.0
var _was_launching: bool = false
var _hint: Array = []
## Since this circle appeared, or since the last one was done.
var _time: float = 0.0
var _drag_time: float = 0.0
var _pull_sound_time: float = 0.0
var _strike_time: float = 0.0
var _dim_from: float = 0.0
var _dim_to: float = 0.0
var _blink_time: float = BLINK.z
var _watchers: Array[Walker] = []
var _speaker: Walker
var _window: MeshInstance3D
var _window_material: ShaderMaterial
var _window_time: float = 0.0
var _window_strength: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = randi()
	add_child(_goal)
	session.struck.connect(_on_struck)
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	_time += delta
	_blink(delta)
	_shine_outside(delta)
	_light_the_speaker(delta)
	match _phase:
		Phase.GOING:
			_drag_everything(delta)
			_strike(delta)
			_fill(delta)
		Phase.LISTENING:
			if not hud.barks.is_busy():
				_index += 1
				_start_mark()
		Phase.ENDING:
			if _time >= (GLOVE_SECONDS if _is_calm() else LAUNCH_SECONDS):
				stop()
				ended.emit()


func play(step: Dictionary) -> void:
	stop()
	_step = step
	_marks = step["marks"]
	_index = 0
	session.is_harmless = true
	_empty_the_glove()
	vortex.can_take = false
	vortex.can_launch = false
	_set_dim(0.0)
	_strike_time = 0.0
	session.rumble = 0.0 if _is_calm() else RUMBLE
	_place_player()
	for watcher: Dictionary in shown.call(step["watchers"]) as Array:
		_watchers.append(session.create_calm(_point(watcher["place"]), false))
	set_physics_process(true)
	_start_mark()


## At any moment. What the core has lost stays: the scene that follows starts from there.
func stop() -> void:
	if not is_active():
		return
	set_physics_process(false)
	_phase = Phase.IDLE
	_goal.stop()
	hud.goal = Vector3.INF
	hud.objective.hide()
	hud.barks.clear()
	player.pull = Vector3.ZERO
	vortex.can_take = true
	vortex.can_launch = true
	session.point_of_interest = Vector3.INF
	session.rumble = 0.0
	session.clear_enemies()
	if _blink_time < BLINK.z:
		_set_dim(_dim_to)
	for watcher: Walker in _watchers:
		if is_instance_valid(watcher):
			watcher.queue_free()
	_watchers.clear()
	_speaker = null
	if _window != null:
		_window.queue_free()
		_window = null


func is_active() -> bool:
	return is_physics_processing()


## If something falls around the player.
func is_striking() -> bool:
	return is_active() and _step["strikes"] > 0.0


## The one that nothing disturbs, and that waits for each word.
func _is_calm() -> bool:
	return _step["ending"] == &"close"


func _is_last() -> bool:
	return _index == _marks.size() - 1


func _place_player() -> void:
	var from: Vector3 = _point(_step["start"])
	player.look_yaw = Assist.angles_to(from, _point(_marks[0]["place"])).x
	player.look_pitch = Player.START_PITCH
	player.teleport(from)


## What it was carrying falls there.
func _empty_the_glove() -> void:
	var carried: Array[Debris] = Debris.active.filter(func(piece: Debris) -> bool:
		return piece.state == Debris.State.ORBITING)
	vortex.release_all()
	for piece: Debris in carried:
		piece.linear_velocity *= CampaignDirector.LET_GO


# ---- The circles

func _start_mark() -> void:
	var mark: Dictionary = _marks[_index]
	_phase = Phase.GOING
	_time = 0.0
	_filled = 0.0
	_has_entered = false
	_held_time = 0.0
	_was_launching = true
	_drag_time = 0.0
	_pull_sound_time = 0.0
	_goal.present(_point(mark["place"]), mark["radius"])
	hud.goal = _eye(mark["place"])
	session.point_of_interest = hud.goal
	_hint = []
	hud.objective.present(mark["text"], _step["hint"])
	if not _is_calm() and _index == WINDOW_MARK:
		_open_window()
	_say(&"go")
	mark_started.emit(_step["id"], _index)


func _fill(delta: float) -> void:
	var mark: Dictionary = _marks[_index]
	var is_in: bool = _goal.covers(player.global_position)
	var is_launch: bool = mark.has("ends")
	session.point_of_interest = _eye(mark["look"] if is_in else mark["place"])
	hud.goal = Vector3.INF if is_in else _eye(mark["place"])
	if is_in and not _has_entered:
		_has_entered = true
		player.pull = Vector3.ZERO
		_say(&"stay")
	_held_time = maxf(_held_time - delta, 0.0)
	_goal.is_held = is_in and _held_time > 0.0
	if is_in and _held_time <= 0.0 and _filled < 1.0:
		# It gets there with the last word, and never looks stuck. In a hurry, that word can be said on the way.
		var left: float = maxf((1.0 - _filled) * (mark["seconds"] as float),
				hud.barks.seconds_left() if _is_calm() or _is_last() else hud.barks.seconds_to_last())
		_filled = 1.0 if left <= delta else _filled + (1.0 - _filled) * delta / left
		_goal.progress = _filled
		hud.objective.set_progress(_filled)
	# Only a press that starts now, not a button that was already down.
	var is_launched: bool = player.intent.launch and not _was_launching
	_was_launching = player.intent.launch
	if is_launch:
		_show_gesture(is_in, _filled >= 1.0)
	if is_in and _filled >= 1.0 and (is_launched or not is_launch):
		_complete(mark)


## How to let go of the glove: dimmed while it does not count yet.
func _show_gesture(is_in: bool, counts: bool) -> void:
	var text: String = DialogueScript.hint(_marks[_index], hud.controls()) if is_in else _step["hint"] as String
	var color: Color = NeonTheme.DIM_TEXT
	if is_in:
		color = NeonTheme.CYAN if counts else Color(NeonTheme.DIM_TEXT, 0.45)
	if _hint != [text, color]:
		_hint = [text, color]
		hud.objective.set_hint(text, color)


func _complete(mark: Dictionary) -> void:
	_time = 0.0
	player.pull = Vector3.ZERO
	_goal.stop()
	hud.goal = Vector3.INF
	hud.objective.complete()
	if _is_last():
		_phase = Phase.ENDING
		session.clear_enemies()
		if _is_calm():
			# The next scene has its sound.
			player.show_launch()
		else:
			session.sounded.emit(&"launch", -10.0, 0.45)
			session.rumble = LAUNCH_RUMBLE
		return
	if _is_calm():
		session.sounded.emit(&"cage_close", -12.0, 0.8)
		_dim_from = _dim_to
		_dim_to = mark["dims"]
		_blink_time = 0.0
	else:
		session.sounded.emit(&"door", -9.0, 0.9)
	_say(&"done")
	if _is_calm():
		# They hear what it has lost before they go on.
		_phase = Phase.LISTENING
	else:
		_index += 1
		_start_mark()


func _say(moment: StringName) -> void:
	for bark: Dictionary in shown.call(_marks[_index]["barks"]) as Array:
		if bark["at"] == moment:
			hud.barks.say(bark["speaker"], bark["text"])


static func _point(at: Array) -> Vector3:
	return Vector3(at[0], 0.0, at[1])


static func _eye(at: Array) -> Vector3:
	return _point(at) + Vector3.UP * EYE_HEIGHT


# ---- To close it

func _blink(delta: float) -> void:
	if _blink_time >= BLINK.z:
		return
	_blink_time += delta
	var dim: float = lerpf(_dim_from, 1.0, minf(_blink_time / BLINK.x, 1.0))
	if _blink_time > BLINK.y:
		dim = lerpf(1.0, _dim_to, minf((_blink_time - BLINK.y) / (BLINK.z - BLINK.y), 1.0))
	(session.arena as Reactor).dim = dim


## At once, and for good.
func _set_dim(value: float) -> void:
	_dim_from = value
	_dim_to = value
	_blink_time = BLINK.z
	if session.arena is Reactor:
		(session.arena as Reactor).dim = value


## Until they get to the circle.
func _drag_everything(delta: float) -> void:
	var strength: float = _marks[_index]["pull"]
	if strength <= 0.0 or _has_entered:
		return
	var way: Vector3 = _to_core(player.global_position)
	player.pull = way * strength * clampf((_time - PULL_DELAY) / PULL_RISE, 0.0, 1.0)
	_drag_time -= delta
	if _drag_time <= 0.0:
		_drag_time = DRAG_SECONDS
		_drag_piece(way)
	_pull_sound_time -= delta
	if _pull_sound_time <= 0.0:
		_pull_sound_time = PULL_SOUND_SECONDS
		session.sounded.emit(&"absorb", -14.0, 0.5)


## One of the pieces that will pass by the player, the slowest one.
func _drag_piece(way: Vector3) -> void:
	var best: Debris = null
	for piece: Debris in Debris.active:
		if piece.state != Debris.State.LOOSE:
			continue
		var offset: Vector3 = (piece.global_position - player.global_position) * Vector3(1, 0, 1)
		var ahead: float = offset.dot(way)
		if offset.length() < DRAG_LEAST or ahead < -DRAG_REACH or ahead > DRAG_REACH / 2.0 \
				or (offset - way * ahead).length() > DRAG_SIDE:
			continue
		if best == null or piece.linear_velocity.length() < best.linear_velocity.length():
			best = piece
	if best == null:
		return
	var towards: Vector3 = _to_core(best.global_position)
	best.sleeping = false
	best.linear_velocity = towards * DRAG_SPEED + Vector3.UP * DRAG_LIFT
	session.scraped.emit(best.global_position, towards)


static func _to_core(from: Vector3) -> Vector3:
	return ((CORE - from) * Vector3(1, 0, 1)).normalized()


# ---- To open it

## Anywhere around, never where the player is on purpose.
func _strike(delta: float) -> void:
	var every: float = _step["strikes"]
	if every <= 0.0:
		return
	_strike_time += delta
	if _strike_time < every:
		return
	_strike_time -= every
	var place: Vector3 = session.ground().sample(_rng, player.global_position, 0.0, STRIKE_REACH)
	if place.is_finite():
		session.aim_strike(place, STRIKE_RADIUS, STRIKE_WARNING, 0.0)


func _on_struck(at: Vector3, radius: float) -> void:
	if _phase != Phase.GOING or _step["strikes"] <= 0.0:
		return
	if Vector2(at.x - player.global_position.x, at.z - player.global_position.z).length() <= radius:
		_held_time = HELD_SECONDS
		session.graze(STRIKE_DAMAGE, LEAST_HEALTH, at)


## Whoever speaks for the sentinels, the closest one, nods and shines more.
func _light_the_speaker(delta: float) -> void:
	var speaker: Walker = null
	if hud.barks.speaker() == &"sentinel":
		for watcher: Walker in _watchers:
			if speaker == null or watcher.global_position.distance_to(player.global_position) \
					< speaker.global_position.distance_to(player.global_position):
				speaker = watcher
	if speaker != null and _speaker == null:
		speaker.nod()
	_speaker = speaker
	for watcher: Walker in _watchers:
		var wanted: float = QUIET_LIGHT if speaker != null and watcher != speaker else 1.0
		watcher.calm_light.power = move_toward(watcher.calm_light.power, wanted, 2.0 * delta)


func _open_window() -> void:
	_window_time = 0.0
	_window_strength = 0.0
	_window_material = ShaderMaterial.new()
	_window_material.shader = LIGHT_OUTSIDE
	_window_material.set_shader_parameter(&"center", WINDOW_PLACE)
	_window_material.set_shader_parameter(&"reach", WINDOW_REACH)
	_window_material.set_shader_parameter(&"color", Reactor.AMBER)
	_window_material.set_shader_parameter(&"strength", 0.0)
	_window = CargoDeck.create_glass(WINDOW_GAP, _window_material)
	add_child(_window)


## It breathes, and grows while ECO speaks. Once its circle is done, it goes.
func _shine_outside(delta: float) -> void:
	if _window == null:
		return
	_window_time += delta
	var wanted: float = 0.0
	if _index == WINDOW_MARK and _phase == Phase.GOING:
		wanted = WINDOW_TALKING if hud.barks.speaker() == &"eco" else WINDOW_STRENGTH
	_window_strength = move_toward(_window_strength, wanted, delta)
	_window_material.set_shader_parameter(&"strength",
			_window_strength * (0.7 - 0.3 * cos(_window_time * TAU / WINDOW_SECONDS)))
	if _window_strength <= 0.0 and wanted <= 0.0:
		_window.queue_free()
		_window = null

class_name Truce
extends Node
## A sentinel that asks for a minute. Nobody has to press anything to answer: whoever lets it
## speak has listened, and whoever hits it twice has fired. The first blow may be a mistake,
## so it answers it, and goes on from where it was cut. Nobody can die here, and there is no
## hurry.

## With one of CampaignModel.TRUCE_OPTIONS.
signal ended(answer: StringName)
## It leaves, and the picture should go to black in these seconds.
signal leaving(seconds: float)

enum Phase { IDLE, TALKING, FALLING, LEAVING }

## At first nothing can be launched: the finger may still be on the last screen.
const CLOSED_SECONDS: float = 1.5
## Once it has said all that it says to the first blow: what is launched before this has passed
## is still part of it. Whoever was tapping has to read it, and to stop.
const PATIENCE: float = 1.0
## Its light goes out in this part of its last words.
const LAST_LIGHT: float = 0.8
## Since it began to fall, until the story goes on.
const FALL_SECONDS: float = 2.2
## It walks for so long, and the last part of it goes to black.
const LEAVE_SECONDS: float = 2.6
const DARK_SECONDS: float = 1.1
const LEAVE_LIGHT: float = 0.35
## Where it goes: to the door of the reactor, around the crates behind it.
const WAY_OUT: Array[Vector3] = [Vector3(-4.5, 0.0, -15.2), Vector3(-5.5, 0.0, -21.0)]

var session: GameSession
var player: Player
var vortex: Vortex
var hud: Hud
## Of an Array of barks, the ones for the answers of this game.
var shown: Callable = func(items: Array) -> Array: return items

var sentinel: Walker

var _phase: Phase = Phase.IDLE
var _barks: Array = []
## What it has to say, and how many of these it has finished. The last ones are its goodbye.
var _talk: Array = []
var _said: int = 0
var _goodbye: int = 0
## The one of _talk that is being said.
var _is_saying: bool = false
var _line_time: float = 0.0
var _heard: float = 0.0
## In seconds since it began.
var _time: float = 0.0
## A second blow only counts from then on. INF until the first one.
var _counts_from: float = INF
## The pieces that were launched before, by their instance: they may hit later.
var _early: Dictionary[int, bool] = {}
var _phase_time: float = 0.0


func _ready() -> void:
	vortex.launched.connect(_on_launched)
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	_time += delta
	_phase_time += delta
	vortex.can_launch = _time >= CLOSED_SECONDS
	match _phase:
		Phase.TALKING:
			_go_on_talking(delta)
		Phase.FALLING:
			_fall()
		Phase.LEAVING:
			_leave(delta)


func play(step: Dictionary) -> void:
	stop()
	_barks = shown.call(step["barks"])
	var goodbye: Array = _barks_of(&"listen")
	_talk = _barks_of(&"start") + goodbye
	_goodbye = _talk.size() - goodbye.size()
	_said = 0
	_is_saying = false
	_heard = 0.0
	_time = 0.0
	_counts_from = INF
	_early.clear()
	session.is_harmless = true
	vortex.can_launch = false
	var from: Vector3 = _point(step["start"])
	var place: Vector3 = _point(step["place"])
	session.arena.clear_floor(from, 1.0)
	player.intent = PlayerIntent.new()
	player.look_yaw = Assist.angles_to(from, place).x
	player.look_pitch = Player.START_PITCH
	player.teleport(from)
	sentinel = session.create_calm(place, true)
	sentinel.provoked.connect(_on_provoked)
	session.point_of_interest = sentinel.global_position
	hud.objective.present(step["text"], step["hint"])
	set_physics_process(true)
	_enter(Phase.TALKING)


## At any moment, and leaves nobody behind.
func stop() -> void:
	if not is_active():
		return
	set_physics_process(false)
	_phase = Phase.IDLE
	sentinel = null
	session.clear_enemies()
	session.point_of_interest = Vector3.INF
	vortex.can_launch = true
	hud.objective.hide()
	hud.barks.clear()


func is_active() -> bool:
	return is_physics_processing()


func _enter(phase: Phase) -> void:
	_phase = phase
	_phase_time = 0.0


## One line after another. What answers a blow is not one of them, and they wait for it.
func _go_on_talking(delta: float) -> void:
	if _is_saying:
		_line_time += delta
		_show_heard()
	if hud.barks.is_busy():
		return
	if _is_saying:
		_is_saying = false
		_said += 1
	if _said == _talk.size():
		hud.objective.hide()
		sentinel.walk_away(WAY_OUT)
		_enter(Phase.LEAVING)
		return
	_is_saying = true
	_line_time = 0.0
	_say(_talk[_said])


## The bar is what it has said so far. It never goes back.
func _show_heard() -> void:
	var all: float = 0.0
	var past: float = 0.0
	for i: int in _talk.size():
		var seconds: float = BarkBox.seconds_for(_talk[i]["speaker"], _talk[i]["text"])
		all += seconds
		past += seconds if i < _said else minf(_line_time, seconds) if i == _said else 0.0
	_heard = maxf(_heard, past / all)
	hud.objective.set_progress(_heard)


func _on_provoked(at: Vector3) -> void:
	if _phase != Phase.TALKING or (_is_saying and _said >= _goodbye):
		# It has already been answered.
		sentinel.shrug_off(at)
	elif _counts_from == INF:
		sentinel.take_blow(at)
		_interrupt(&"hit")
		_counts_from = _time + hud.barks.seconds_left() + PATIENCE
	elif _time < _counts_from or _is_early():
		sentinel.shrug_off(at)
	else:
		sentinel.take_blow(at)
		hud.objective.hide()
		_interrupt(&"fire")
		_enter(Phase.FALLING)


func _on_launched(piece: Debris) -> void:
	if is_active() and _time < _counts_from:
		_early[piece.get_instance_id()] = true
	else:
		_early.erase(piece.get_instance_id())


## If the piece that is hitting it now was launched too soon.
func _is_early() -> bool:
	return Debris.active.any(func(piece: Debris) -> bool:
		return piece.state == Debris.State.LOOSE and piece.damage > 0.0 and _early.has(piece.get_instance_id()))


## It keeps standing until it has said it all.
func _fall() -> void:
	if not sentinel.has_fallen():
		var words: float = hud.barks.seconds_left()
		var left: float = clampf(words / (LAST_LIGHT * (_phase_time + words)), 0.0, 1.0)
		sentinel.calm_light.power = left
		sentinel.power = left
		if not hud.barks.is_busy():
			sentinel.fall_down()
			_phase_time = 0.0
	elif _phase_time >= FALL_SECONDS:
		_end(&"fire")


func _leave(delta: float) -> void:
	sentinel.calm_light.power = move_toward(sentinel.calm_light.power, LEAVE_LIGHT, delta)
	if _phase_time >= LEAVE_SECONDS - DARK_SECONDS and _phase_time - delta < LEAVE_SECONDS - DARK_SECONDS:
		leaving.emit(DARK_SECONDS)
	if _phase_time >= LEAVE_SECONDS:
		_end(&"listen")


func _end(answer: StringName) -> void:
	stop()
	ended.emit(answer)


## Whatever was being said is left for later, whole.
func _interrupt(moment: StringName) -> void:
	_is_saying = false
	hud.barks.clear()
	for bark: Dictionary in _barks_of(moment):
		_say(bark)


func _say(bark: Dictionary) -> void:
	hud.barks.say(bark["speaker"], bark["text"])


func _barks_of(moment: StringName) -> Array:
	return _barks.filter(func(bark: Dictionary) -> bool: return bark["at"] == moment)


static func _point(at: Array) -> Vector3:
	return Vector3(at[0], 0.0, at[1])

class_name Tether
extends Errand
## The line that nobody crosses. Beyond it something pulls back, more with each metre, until it
## gives way and takes the player all the way back. Nobody gets to what is on the other side.

## In m/s: against the last one they do not walk, whatever they do.
const PULL: float = 5.0
const WALK_AGAINST: float = 4.0
## For whoever stands still, of the pull: they have to have time to look at it.
const STANDING: float = 0.3
## Since they crossed the line, for who goes slowly or stays there.
const MOST_SECONDS: float = 12.0
## The words that are cut, if they were still to come: how long the player is held there for them.
const MOST_HOLDING: float = 4.0
const RUMBLE: float = 0.22
const RUMBLE_BACK: float = 0.42
## They see what comes off before the view turns to where they go.
const LOOK_SECONDS: float = 1.6
const SILENCE_SECONDS: float = 1.0
## Whatever happens, it ends.
const MOST_BACK: float = 20.0
const PIECE_SECONDS: Vector2 = Vector2(0.5, 0.1)
const CREAK_SECONDS: Vector2 = Vector2(1.5, 0.35)
const GOAL_RADIUS: float = 3.0

enum Phase { GOING, HOLDING, BACK, SILENCE, ENDING }

var _phase: Phase = Phase.GOING
var _line: Vector3 = Vector3.ZERO
var _lever: Vector3 = Vector3.ZERO
var _home: Vector3 = Vector3.ZERO
## From the line to the other side.
var _way: Vector3 = Vector3.FORWARD
var _depth: float = 1.0
var _is_over: bool = false
var _over_time: float = 0.0
var _phase_time: float = 0.0
var _last_words: String = ""
var _has_said: bool = false
var _piece_time: float = 0.0
var _creak_time: float = 0.0
var _path: PackedVector3Array = []
var _path_time: float = 0.0


func _ready() -> void:
	super()
	hud.barks.line_shown.connect(func(_who: StringName, text: String) -> void:
		if text == _last_words:
			_has_said = true)


func _begin() -> void:
	_phase = Phase.GOING
	_phase_time = 0.0
	_is_over = false
	_over_time = 0.0
	_piece_time = 0.0
	_creak_time = 0.0
	_has_said = false
	_line = _at(_step["line"])
	_lever = _at(_step["goal"])
	_home = _at(_step["home"])
	_way = _flat(_lever - _line).normalized()
	if _way == Vector3.ZERO:
		_way = Vector3.FORWARD
	_depth = maxf(_flat(_at(_step["limit"]) - _line).dot(_way), 1.0)
	var words: Array = _of(_step.get("barks", []), &"line")
	_last_words = words.back()["text"] if not words.is_empty() else ""
	hud.objective.present(_step["text"], _step["hint"])
	_show_goal(_lever, GOAL_RADIUS)
	_tell(&"start")


func _act(delta: float) -> void:
	_phase_time += delta
	match _phase:
		Phase.GOING:
			_go(delta)
		Phase.HOLDING:
			_hold(delta)
		Phase.BACK:
			_take_back(delta)
		Phase.SILENCE:
			if _phase_time >= SILENCE_SECONDS:
				_enter(Phase.ENDING)
				_tell(&"done")
		Phase.ENDING:
			if _phase_time >= REST_SECONDS and not hud.barks.is_busy():
				_end()


func _enter(phase: Phase) -> void:
	_phase = phase
	_phase_time = 0.0


## How hard it pulls now, from 0 to 1.
func strain() -> float:
	if not is_active() or not _is_over:
		return 0.0
	match _phase:
		Phase.GOING:
			return _part()
		Phase.HOLDING, Phase.BACK:
			return 1.0
	return 0.0


## How far beyond the line, as a part of what it holds.
func _part() -> float:
	return clampf(_flat(player.global_position - _line).dot(_way) / _depth, 0.0, 1.0)


func _go(delta: float) -> void:
	var part: float = _part()
	if part > 0.0 and not _is_over:
		_is_over = true
		session.sounded.emit(&"creak", -13.0, 0.6)
		_tell(&"line")
	if not _is_over:
		return
	_over_time += delta
	_strain(part, delta)
	if part >= 1.0 or _over_time >= MOST_SECONDS:
		_break()


## Everything creaks and slides, and it takes the player too.
func _strain(part: float, delta: float) -> void:
	var is_walking: bool = player.intent.move.length() > 0.1
	player.drag = -_way * PULL * part * (1.0 if is_walking else STANDING)
	session.rumble = RUMBLE * part * part
	hud.objective.set_progress(part * 0.85)
	_shed(part, delta)


func _shed(part: float, delta: float) -> void:
	_piece_time -= delta
	if _piece_time <= 0.0 and part > 0.1:
		_piece_time = lerpf(PIECE_SECONDS.x, PIECE_SECONDS.y, part)
		_drag_piece(-_way, 4.0 + 8.0 * part, 1.0 + part)
		session.dusted.emit(_flat(player.global_position) + _way.cross(Vector3.UP) * randf_range(-5.0, 5.0) + _way * randf_range(1.0, 5.0),
				-_way * (3.0 + 7.0 * part), part)
	_creak_time -= delta
	if _creak_time <= 0.0 and part > 0.05:
		_creak_time = lerpf(CREAK_SECONDS.x, CREAK_SECONDS.y, part) * randf_range(0.8, 1.2)
		session.sounded.emit(&"creak", lerpf(-25.0, -15.0, part), randf_range(0.65, 1.1))


## It gives way in the middle of a word. If that word had not come yet, they are held there until it does.
func _break() -> void:
	if not _last_words.is_empty() and (not _has_said or hud.barks.is_typing()):
		if not hud.barks.is_showing(_last_words):
			hud.barks.clear()
			var words: Dictionary = _of(_step["barks"], &"line").back()
			hud.barks.say(words["speaker"], words["text"])
		_enter(Phase.HOLDING)
	else:
		_give_way()


func _hold(delta: float) -> void:
	_strain(1.0, delta)
	# Neither forwards nor back.
	player.speed_limit = PULL if _part() > 0.9 else INF
	if not hud.barks.is_typing() or _phase_time >= MOST_HOLDING:
		_give_way()


func _give_way() -> void:
	hud.barks.clear()
	_enter(Phase.BACK)
	_path.clear()
	_path_time = 0.0
	player.speed_limit = WALK_AGAINST
	_do(&"limit")
	session.sounded.emit(&"engine_torn", -5.0, 1.0)
	session.thudded.emit(player.global_position + _way * 4.0, 1.0)
	hud.objective.present(_step["back_text"], _step["back_hint"])
	_show_goal(_home, _step["radius"])
	session.point_of_interest = _lever + Vector3.UP * EYE_HEIGHT


## Whatever they do, they end at home: against it they walk slower than it pulls.
func _take_back(delta: float) -> void:
	if _phase_time >= LOOK_SECONDS:
		session.point_of_interest = hud.goal
	if _goal.covers(player.global_position) or _phase_time >= MOST_BACK:
		_calm_down()
		return
	_path_time -= delta
	if _path_time <= 0.0:
		_path_time = 0.2
		_path = session.ground().path(player.global_position, _home)
	while _path.size() > 1 and _apart(_path[0], player.global_position) < 0.7:
		_path.remove_at(0)
	var next: Vector3 = _path[0] if not _path.is_empty() else _home
	var strength: float = minf(_phase_time / 0.35, 1.0)
	player.drag = _flat(next - player.global_position).normalized() * PULL * strength
	session.rumble = RUMBLE_BACK
	_shed(1.0, delta)


func _calm_down() -> void:
	player.drag = Vector3.ZERO
	player.speed_limit = INF
	session.rumble = 0.0
	_hide_goal()
	hud.objective.complete()
	session.thudded.emit(player.global_position, 0.3)
	_enter(Phase.SILENCE)

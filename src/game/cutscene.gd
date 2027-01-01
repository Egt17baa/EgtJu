class_name Cutscene
extends Node3D
## The camera of the story. It shows the shots of a cutscene one after another, with
## their texts, or stays on the player while something else is shown on top. The place
## knows where to look from; what it does not know is framed here around the player or
## around the center. The camera of the game is back as soon as this stops.
##
## The black bars and the fades are in `screen`, which goes under the rest of the
## interface and never takes a touch.

signal ended
## Before it is seen. index counts from 0.
signal shot_started(index: int)
## What stay_on() shows has been seen alone for as long as it was asked.
signal settled

const FOV: float = 48.0
## Slow drift during a shot, in metres.
const DRIFT: Vector3 = Vector3(0.28, 0.06, 0.5)
## Height of each black bar, as a part of the screen.
const BAR: float = 0.095
const BAR_RATE: float = 5.0
## From black, in seconds: at the beginning, between shots and back in the game.
const FADE_START: float = 0.7
const FADE_SHOT: float = 0.22
const FADE_GAME: float = 0.3
## Of the turn around the player while they talk or in the menu, in radians and seconds.
const SWAY: float = 0.11
const SWAY_SECONDS: float = 14.0
## Of the way to the other side of them and back, when it is asked for.
const TURN_SECONDS: float = 48.0
## Where the camera points in a conversation: low, to leave them above the texts.
const HOLD_HEIGHT: float = 0.8
## From where, when nobody asks for anything else: the angle, the height and what it looks at.
const HOLD_FROM: Vector3 = Vector3(0.62, 1.2, 1.05)
const PROBE_GAP: float = 0.35
## A text that nobody says is there at least this long after its last letter.
const TEXT_REST: float = 1.2
## Drift of a shot that stays while something is asked over it.
const STAY_SECONDS: float = 12.0
## A silent shot does not listen to a tap this long: it may be the second one of a double tap.
const TAP_WAIT: float = 0.8
## Of a shot in which the player points at the camera: how long, and how fast they look up.
const POINT_SECONDS: float = 2.0
const POINT_RATE: float = 2.5

var session: GameSession
var player: Player
var rig: CameraRig
var box: DialogueBox
## Of the chapter: some shots are filmed somewhere else.
var level: StringName = &""
## How the story ended, if it has: some shots depend on it.
var ending: StringName = &""
## Of an Array of shots, the ones for this game. It can change while they are seen.
var shown: Callable = func(items: Array) -> Array: return items
var screen: Control = Control.new()
var camera: Camera3D = Camera3D.new()

var _shots: Array = []
var _index: int = 0
var _time: float = 0.0
## Shots in a row with the same id are one for the camera: since it began, and its length.
var _view_time: float = 0.0
var _view_seconds: float = 1.0
var _base: Transform3D = Transform3D.IDENTITY
## Looks at the player, moving slowly around them.
var _is_holding: bool = false
var _is_playing: bool = false
## On the first shot, until something else comes.
var _is_staying: bool = false
var _has_settled: bool = false
var _is_pointing: bool = false
var _hold_side: float = 0.0
var _hold_distance: float = 0.0
var _hold_from: Vector3 = HOLD_FROM
var _hold_turn: float = 0.0
var _bars: float = 0.0
var _has_bars: bool = false
var _black: float = 0.0
var _fade_seconds: float = 1.0
## The picture is going to black, and not coming from it.
var _is_darkening: bool = false


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# After everything has moved.
	process_priority = 105
	camera.fov = FOV
	camera.near = 0.05
	camera.far = 600.0
	add_child(camera)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.draw.connect(_draw_screen)
	box.tapped.connect(_on_tapped)
	box.skipped.connect(_on_skipped)


func _process(delta: float) -> void:
	# In real time: a slow motion may still be ending.
	var real: float = RealTime.of(delta)
	_time += real
	_view_time += real
	_bars = move_toward(_bars, 1.0 if _has_bars else 0.0, BAR_RATE * real)
	_black = move_toward(_black, 1.0 if _is_darkening else 0.0, real / _fade_seconds)
	if _is_pointing:
		player.look_pitch = move_toward(player.look_pitch, Player.MAX_PITCH, POINT_RATE * real)
	screen.visible = _bars > 0.0 or _black > 0.0
	screen.queue_redraw()
	if _is_holding:
		_show_hold()
	elif _is_playing:
		var seconds: float = _shots[_index]["seconds"]
		_show_shot(_view_time / _view_seconds)
		if _is_staying:
			if _time >= seconds and not _has_settled:
				_has_settled = true
				settled.emit()
		elif not _is_shown(_index) or (_time >= seconds and (not _shots[_index].has("text") or box.is_over(TEXT_REST))):
			_go_on()


## Each shot has an id, its seconds and maybe a line to say. If the first one is already
## being shown, it goes on without a cut. Without any shot, it ends at once.
func play(shots: Array) -> void:
	if shots.is_empty():
		stop()
		ended.emit()
		return
	var goes_on: bool = is_showing(shots[0]["id"])
	_shots = shots
	_index = 0
	_begin_playing()
	_start_shot(FADE_START, goes_on)


## Shows one shot until something else comes. After these seconds, settled.
func stay_on(id: StringName, seconds: float) -> void:
	_shots = [{"id": id, "seconds": seconds}]
	_index = 0
	_begin_playing()
	_is_staying = true
	_has_settled = false
	_time = 0.0
	box.stop()
	shot_started.emit(_index)
	_show_view(FADE_START)
	_view_seconds = STAY_SECONDS
	camera.make_current()


## If this is the shot on the screen.
func is_showing(id: StringName) -> bool:
	return _is_playing and shot_id(_index) == id


## Takes the picture of the game to black. Whatever comes next, or stop(), brings it back.
func darken(seconds: float) -> void:
	_is_darkening = true
	_fade_seconds = seconds


## Stays on the player until it stops. side is where they are on the screen: from
## -1, on the left, to 1. from: as HOLD_FROM.
## turn: how far around them it goes, slowly, before it comes back, in radians. Not with reduced flashes: that
## setting is for whoever wants a quiet picture.
func hold(side: float, distance: float, has_bars: bool, from: Vector3 = HOLD_FROM, turn: float = 0.0) -> void:
	_is_playing = false
	_has_bars = has_bars
	if not _is_holding:
		_time = 0.0
		_cover(FADE_GAME)
	_is_holding = true
	_hold_side = side
	_hold_distance = distance
	_hold_from = from
	_hold_turn = turn
	camera.make_current()
	_show_hold()


## Gives the camera back at once. The bars leave and the picture comes from black, but
## that is only for show.
func stop() -> void:
	if _is_darkening:
		_cover(FADE_GAME)
	if not is_active():
		return
	if _is_playing:
		session.arena.end_shots()
	_is_playing = false
	_is_staying = false
	_is_pointing = false
	_is_holding = false
	_has_bars = false
	_cover(FADE_GAME)
	box.stop()
	rig.camera.make_current()


func is_active() -> bool:
	return _is_playing or _is_holding


## Of the ones that are playing.
func shot_id(index: int) -> StringName:
	return _shots[index]["id"]


## What it points at, by its name in the place; empty if nothing.
func thing_of(index: int) -> StringName:
	return _shots[index].get("point", &"")


func is_last_shot(index: int) -> bool:
	return index == _shots.size() - 1


func _is_shown(index: int) -> bool:
	return not (shown.call([_shots[index]]) as Array).is_empty()


func _on_tapped() -> void:
	if _is_playing and not _is_staying and (_shots[_index].has("text") or _time >= TAP_WAIT):
		_go_on()


func _on_skipped() -> void:
	if _is_playing and not _is_staying:
		_end()


func _go_on() -> void:
	_index += 1
	while _index < _shots.size() and not _is_shown(_index):
		_index += 1
	if _index < _shots.size():
		_start_shot(FADE_SHOT)
	else:
		_end()


## The game goes on from the last shot, also if the rest have been skipped: whatever they were going
## to change in a place is changed there all the same.
func _end() -> void:
	for shot: Dictionary in _shots.slice(_index + 1):
		var act: StringName = shot.get("act", &"")
		if act.is_empty() or act == &"point":
			continue
		session.go_to(Place.level_of_shot(shot["id"], ending, level))
		session.begin_act(act)
	_index = _shots.size() - 1
	_prepare(_shots[_index]["id"])
	stop()
	ended.emit()


func _begin_playing() -> void:
	_is_playing = true
	_is_staying = false
	_is_pointing = false
	_is_holding = false
	_has_bars = true


## goes_on: the camera is already there.
func _start_shot(fade: float, goes_on: bool = false) -> void:
	var shot: Dictionary = _shots[_index]
	shot_started.emit(_index)
	_time = 0.0
	_is_pointing = false
	if not goes_on and (_index == 0 or _shots[_index - 1]["id"] != shot["id"]):
		_show_view(fade)
		_view_seconds = 0.0
		for same: Dictionary in _shots.slice(_index):
			if same["id"] != shot["id"]:
				break
			_view_seconds += maxf(same["seconds"], VoiceBank.stay(same["speaker"], same["text"]) if same.has("text") else 0.0)
	camera.make_current()
	_act(shot.get("act", &""))
	box.show_line(shot, true)


## Goes to where the shot that comes now happens.
func _show_view(fade: float) -> void:
	_cover(fade)
	_prepare(shot_id(_index))
	_base = _framing(shot_id(_index))
	_view_time = 0.0
	_show_shot(0.0)


func _act(act: StringName) -> void:
	if act == &"point":
		_is_pointing = true
		player.show_pointing(POINT_SECONDS)
	elif not act.is_empty():
		session.begin_act(act)


## Takes everybody to where a shot happens.
func _prepare(id: StringName) -> void:
	var before: Place = session.arena
	session.go_to(Place.level_of_shot(id, ending, level))
	var place: Place = session.arena
	place.begin_shot(id, ending)
	_prepare_next()
	var stand: Transform3D = place.stand(id)
	if stand == Transform3D.IDENTITY:
		if place != before:
			session.place_player()
		return
	player.look_yaw = stand.basis.get_euler().y
	player.look_pitch = Player.START_PITCH
	player.teleport(stand.origin)


## The next place, if the shots go somewhere else, is loaded while this one is seen.
func _prepare_next() -> void:
	var here: StringName = Place.resolve(Place.level_of_shot(_shots[_index]["id"], ending, level))
	for shot: Dictionary in _shots.slice(_index + 1):
		var next: StringName = Place.resolve(Place.level_of_shot(shot["id"], ending, level))
		if next != here:
			Place.prepare(next)
			return


func _cover(seconds: float) -> void:
	_black = 1.0
	_is_darkening = false
	_fade_seconds = seconds


## From one side of the framing to the other, going in.
func _show_shot(progress: float) -> void:
	var eased: float = smoothstep(-0.25, 1.25, progress) - 0.5
	camera.global_transform = _base.translated_local(
			Vector3(DRIFT.x * eased, DRIFT.y * eased, -DRIFT.z * eased))


func _show_hold() -> void:
	var angle: float = _hold_from.x + (0.0 if Settings.data.comfort else SWAY * sin(_time * TAU / SWAY_SECONDS))
	if not (Settings.data.reduce_flashes or Settings.data.comfort):
		angle += _hold_turn * (0.5 - 0.5 * cos(_time * TAU / TURN_SECONDS))
	camera.global_transform = _in_front(angle, _hold_distance, _hold_from.y,
			HOLD_HEIGHT if _has_bars else _hold_from.z, _hold_side)


## The view that the place has for this shot, or one made up from its name.
func _framing(id: StringName) -> Transform3D:
	var given: Transform3D = session.arena.shot(id)
	if given != Transform3D.IDENTITY:
		return given
	var text: String = id
	# Always the same for the same name.
	var turn: float = float(text.hash() % 1000) / 1000.0
	if text.contains("glove") and player.has_glove:
		return _in_front(-0.5, 1.6, 1.0, 0.8, 0.0)
	if text.contains("face"):
		return _in_front(0.2, 1.4, 1.38, 1.3, 0.0)
	if text.contains("back"):
		return _in_front(PI - 0.45, 2.4, 1.65, 1.1, 0.0)
	if text.contains("vega") or text.begins_with("capsule"):
		return _in_front(lerpf(-0.9, 0.9, turn), 3.0, lerpf(0.5, 1.45, turn), 1.0, 0.0)
	for outside: String in ["window", "black_hole", "station", "ship", "exit"] as Array[String]:
		if text.contains(outside):
			return _outwards(turn * TAU)
	return _around(turn * TAU)


## In front of the player, at an angle from where they look and at their level.
func _in_front(angle: float, distance: float, height: float, look_height: float, side: float) -> Transform3D:
	var feet: Vector3 = player.get_global_transform_interpolated().origin
	var ahead: Vector3 = Basis(Vector3.UP, player.look_yaw + angle) * Vector3.FORWARD
	var target: Vector3 = feet + Vector3.UP * look_height
	var from: Vector3 = _in_sight(target, feet + ahead * distance + Vector3.UP * height)
	var view: Transform3D = Transform3D(Basis.IDENTITY, from).looking_at(target)
	# The camera turns away from them to leave them aside.
	return view.rotated_local(Vector3.UP, side * deg_to_rad(FOV) * 0.38)


## Beyond the edge of the place, over the player.
func _outwards(yaw: float) -> Transform3D:
	var from: Vector3 = player.global_position + Vector3.UP * 3.2
	var way: Vector3 = Basis.from_euler(Vector3(deg_to_rad(5.0), yaw, 0.0)) * Vector3.FORWARD
	return Transform3D(Basis.IDENTITY, from).looking_at(from + way)


## The whole place, from one side.
func _around(yaw: float) -> Transform3D:
	var target: Vector3 = Vector3.UP * 1.5
	var from: Vector3 = _in_sight(target, target + Basis(Vector3.UP, yaw) * Vector3(0, 4.5, 15.0))
	return Transform3D(Basis.IDENTITY, from).looking_at(target)


## As far as nothing solid gets in the way.
func _in_sight(target: Vector3, wanted: Vector3) -> Vector3:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			target, wanted, Level.LAYER_WORLD | Level.LAYER_CAMERA)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return wanted
	var reach: float = maxf(target.distance_to(hit["position"]) - PROBE_GAP, 0.8)
	return target + target.direction_to(wanted) * reach


func _draw_screen() -> void:
	var height: float = screen.size.y * BAR * smoothstep(0.0, 1.0, _bars)
	screen.draw_rect(Rect2(0, 0, screen.size.x, height), Color.BLACK)
	screen.draw_rect(Rect2(0, screen.size.y - height, screen.size.x, height), Color.BLACK)
	if _black > 0.0:
		screen.draw_rect(Rect2(Vector2.ZERO, screen.size), Color(0, 0, 0, _black))

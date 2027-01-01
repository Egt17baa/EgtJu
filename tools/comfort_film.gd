extends "res://tools/play_step.gd"
## Development aid: films what is seen while something is played, small and frame by frame, with where the camera is, for
## tools/comfort_report.py, which counts the flashes and the movement that nobody asked for.
## godot --path . --fixed-fps 60 --resolution 640x360 res://tools/comfort_film.tscn -- --film=FILE --seconds=N ...
##   --step=ID (as in play_step)  or  --scene=endless|fight|kills|hurt|overload|still, in --level=reactor|hangar|...
##   endless and fight need --bot: it plays; in the others the player stands still, and so does the view
##   --blind  only where the camera is, without pictures: it can be run with --headless, and with --fixed-fps 120
##   --walk  in endless or still: somebody goes in circles, turning the view at a steady pace
##   --replay=FILE.csv  the player goes where they went in another film: to compare two cameras
##   --shot-to=FILE.png  the last frame, as large as the window
##   --reduced  --comfort  --quality=0|1|2  --hands=0|1|2

const WIDE: int = 160
const HIGH: int = 90
const FIGHT_WAVE: int = 9

var _film: FileAccess
var _moves: FileAccess
var _source: InputSource
## In a fight with one hand.
var _hand: HandPlayer
var _tick: int = -1
var _is_drawing: bool = false
var _next: float = 0.0
var _count: int = 0
## Of another film: position, yaw and pitch in each tick.
var _steps: Array[PackedFloat64Array] = []
var _step: int = 0
## Of a frame, which may be shorter than a tick.
var _frame: float = TICK


func _play(id: StringName) -> bool:
	seed(7)
	Settings.data.quality = int(_args.get("--quality", "2"))
	if _args.has("--comfort"):
		Settings.data.call(&"set_comfort", true)
	Settings.apply()
	_film = FileAccess.open(_args["--film"] + ".rgb", FileAccess.WRITE)
	_moves = FileAccess.open(_args["--film"] + ".csv", FileAccess.WRITE)
	_moves.store_line("dt,yaw,pitch,roll,x,y,z,fov,scale,look_x,look_y,carried,px,py,pz,at_yaw,at_pitch")
	var scene: String = _args.get("--scene", "")
	if not scene.is_empty():
		await _start(scene)
	var until: float = float(_args.get("--seconds", "10"))
	var from: float = float(_args.get("--from", "0"))
	var is_over: bool = false
	var is_blind: bool = _args.has("--blind")
	if is_blind:
		# Without a screen it has no size, and the view depends on it.
		get_tree().root.size = Vector2i(1280, 585)
	print("jitter fix %s" % Engine.physics_jitter_fix)
	if from > 0.0 or is_blind:
		_draw_frames(false)
	while _seconds < until + from and not is_over:
		if scene.is_empty():
			is_over = _campaign.model.current().get("id", &"") != id
			if Engine.get_physics_frames() != _tick:
				_tick = Engine.get_physics_frames()
				_bot.play(TICK, _campaign.has_control())
				_turn_to_the_goal()
		else:
			_go_on(scene)
		if not is_blind and not _is_drawing and _seconds >= from:
			_is_drawing = true
			_draw_frames(true)
		await get_tree().process_frame
		if _seconds >= from:
			if not is_blind:
				await RenderingServer.frame_post_draw
			_note(is_blind)
		_frame = get_process_delta_time() / Engine.time_scale
		_seconds += _frame
	if _args.has("--shot-to"):
		get_viewport().get_texture().get_image().save_png(_args["--shot-to"])
	_film.close()
	_moves.close()
	return true


func _physics_process(delta: float) -> void:
	if _step >= _steps.size():
		return
	var row: PackedFloat64Array = _steps[_step]
	var at: Vector3 = Vector3(row[0], row[1], row[2])
	if _step == 0 or at.distance_to(_player.global_position) > 1.0:
		_player.velocity = Vector3.ZERO
		_player.look_yaw = row[3]
		_player.look_pitch = row[4]
		_player.teleport(at)
	else:
		_player.velocity = (at - _player.global_position) / delta
		_player.global_position = at
	_player.look_yaw = row[3]
	_player.look_pitch = row[4]
	_step += 1


## The scenery stays, and nothing else moves the player.
func _read_steps(path: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	file.get_line()
	while not file.eof_reached():
		var row: PackedFloat64Array = file.get_line().split_floats(",")
		if row.size() >= 17:
			_steps.append(row.slice(12))
	_session.get_node("../..").set_physics_process(false)
	for one: Node in [_session, _session.vortex] as Array[Node]:
		one.process_mode = Node.PROCESS_MODE_DISABLED
	_player.set_physics_process(false)


func _turn_to_the_goal() -> void:
	if Settings.data.hands == SettingsData.Hands.BOTH and _hud.goal.is_finite():
		var error: float = angle_difference(_player.look_yaw, Assist.angles_to(_player.global_position, _hud.goal).x)
		_player.look_yaw += clampf(error * 0.1, -TURN_SPEED * TICK, TURN_SPEED * TICK)


func _start(scene: String) -> void:
	EndlessDirector.starts_anywhere = false
	var main: Node = _session.get_node("../..")
	var endless: EndlessDirector = main.get("endless")
	for place: Dictionary in EndlessDirector.PLACES:
		if place["id"] not in endless.data.visited:
			endless.data.visited.append(place["id"])
	endless.first = maxi(endless.open_places().find_custom(func(one: Dictionary) -> bool: return one["id"] == StringName(_args.get("--level", "reactor"))), 0)
	main.call("start_endless")
	endless.answers_alone = true
	_source = main.get("_input_source")
	if Settings.data.hands != SettingsData.Hands.BOTH:
		_hand = HandPlayer.new()
		_hand.player = _player
		_hand.vortex = _session.vortex
		_hand.session = _session
		_hand.is_touch = main.get("uses_touch")
		_hand.is_left = Settings.data.hands != SettingsData.Hands.RIGHT
		add_child(_hand)
	if scene == "fight":
		_session.director.wave = FIGHT_WAVE
	while not main.get("_is_playing"):
		await get_tree().process_frame
	if _args.has("--replay"):
		_read_steps(_args["--replay"])
	if _args.has("--no-shake"):
		main.find_children("*", "VfxDirector", true, false).map(func(one: VfxDirector) -> void: one.shake.process_mode = Node.PROCESS_MODE_DISABLED)
	if scene not in ["fight", "endless"]:
		_session.is_endless = false


## One frame of what is acted out.
func _go_on(scene: String) -> void:
	_session.health.current = HealthModel.MAX
	if _args.has("--walk"):
		# As a steady finger: the view answers on every frame, whatever the ticks are.
		_source.call(&"_add_look", Vector2(deg_to_rad(40.0) * _frame, 0.0))
		_press(KEY_W)
		_press(KEY_D)
	if _hand != null and Engine.get_physics_frames() != _tick:
		_tick = Engine.get_physics_frames()
		_hand.play(TICK, not get_tree().paused and _hud.visible)
	if _seconds < _next:
		return
	var ahead: Vector3 = _player.global_position + _player.aim_direction() * Vector3(1, 0, 1) * 9.0
	_count += 1
	match scene:
		"kills":
			# As fast as somebody very good could, and every fourth time two at once.
			_next = _seconds + 0.45
			# Only one in six is the last of its wave, which shines the most. Somebody else always waits behind the others.
			_session.reserves = 0 if _count % 6 == 0 else 1
			for i: int in (2 if _count % 4 == 0 else 1):
				var one: Enemy = _session.spawn_enemy(&"drone", ahead + Vector3(sin(_count * 2.4 + i * 3.0) * 4.0, 2.6, 0.0))
				one.hit(1000.0, _player.vortex_center(), one.global_position)
		"hurt":
			_next = _seconds + 0.12
			_session.call("_hurt", 1.0, GameSession.HurtCause.SHOT, ahead)
		"overload":
			_next = _seconds + 1.6
			(_session.vortex as Vortex).overloaded.emit(_player.vortex_center())
		_:
			_next = INF


func _press(key: Key) -> void:
	if not Input.is_physical_key_pressed(key):
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.pressed = true
		Input.parse_input_event(event)


func _note(is_blind: bool) -> void:
	if not is_blind:
		_shoot()
	var camera: Camera3D = get_viewport().get_camera_3d()
	var turn: Vector3 = camera.global_basis.get_euler()
	var at: Vector3 = camera.global_position
	var feet: Vector3 = _player.get_global_transform_interpolated().origin
	_moves.store_line(",".join(PackedStringArray([_frame, turn.y, turn.x, turn.z, at.x, at.y, at.z, camera.fov, Engine.time_scale,
			_player.intent.look.x, _player.intent.look.y, int(_player.is_carried), feet.x, feet.y, feet.z, _player.look_yaw, _player.look_pitch].map(func(one: Variant) -> String: return str(one)))))


func _shoot() -> void:
	var image: Image = get_viewport().get_texture().get_image()
	image.resize(WIDE, HIGH, Image.INTERPOLATE_TRILINEAR)
	image.convert(Image.FORMAT_RGB8)
	_film.store_buffer(image.get_data())

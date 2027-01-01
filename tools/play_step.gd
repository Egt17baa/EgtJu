extends Node
## Development aid: a bot plays one step of the story inside the story itself, as if the game had
## been saved there, and saves what is seen every so often. Only the frames that are saved are drawn.
## godot --path . --fixed-fps 60 res://tools/play_step.tscn -- --step=ID
##   --plain (the places of the tests)  --ending=close|release  --last (its last option in each question)
##   --hands=0|1|2 (both, left, right)  --touch  --low  --reduced
##   --bond=0..1 (how well Nexo knows them; without it, it has never seen them)  --no-nexo
##   --nexo (says where it is, every so often)
##   --shots=DIR  --every=SECONDS  --from=SECONDS  --until=SECONDS

const TICK: float = 1.0 / 60.0
const MOST_SECONDS: float = 150.0
const TURN_SPEED: float = 1.6
const BURST: int = 2
const WIDE: float = 16.0 / 9.0

var _args: Dictionary[String, String] = {}
var _bot: GoalPlayer = GoalPlayer.new()
var _campaign: CampaignDirector
var _session: GameSession
var _player: Player
var _hud: Hud
var _seconds: float = 0.0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_args[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	if _args.has("--plain"):
		(load("res://tests/places/test_level.gd") as GDScript).call("enter")
	var id: int = OS.get_process_id()
	Settings.path = "user://play_step_%d.cfg" % id
	Settings.data = SettingsData.new()
	Settings.data.hands = int(_args.get("--hands", "0")) as SettingsData.Hands
	Settings.data.hands_asked = true
	Settings.data.notice_read = true
	Settings.data.quality = SettingsData.Quality.LOW if _args.has("--low") else SettingsData.Quality.MEDIUM
	Settings.data.companion = not _args.has("--no-nexo")
	Settings.data.reduce_flashes = _args.has("--reduced")
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.set("campaign_path", "user://play_step_story_%d.cfg" % id)
	main.set("companion_path", "user://play_step_nexo_%d.cfg" % id)
	add_child(main)
	while not main.get("is_loaded"):
		await get_tree().process_frame
	_campaign = main.get("campaign")
	if _args.has("--bond"):
		_campaign.companion.memory.bond = float(_args["--bond"])
		_campaign.companion.memory.runs = 5
	_session = main.get_node("World/GameSession")
	_player = main.get_node("World/Player")
	_hud = main.get_node("UI/Hud")
	_campaign.data.record(_model_at(StringName(_args.get("--step", "wake"))), UpgradeModel.new())
	main.call("continue_campaign")
	while _campaign.title.is_blocking():
		_campaign.title.skip()
		await get_tree().process_frame
	if _campaign.model.current()["id"] != StringName(_args.get("--step", "wake")):
		# Not every step is a checkpoint.
		_campaign.model = _model_at(StringName(_args["--step"]))
		_campaign.call("_begin", false)
	_add_bot(main)
	if _args.has("--shots"):
		DirAccess.make_dir_recursive_absolute(_args["--shots"])
		_draw_frames(false)
	var is_over: bool = await _play(StringName(_args.get("--step", "wake")))
	print("%s after %.1f s" % ["FINISHED" if is_over else "NOT FINISHED", _seconds])
	_bot.let_go()
	_draw_frames(true)
	for path: String in DirAccess.get_files_at("user://"):
		if path.begins_with("play_step_"):
			DirAccess.remove_absolute("user://" + path)
	AppExit.quit(get_tree(), 0 if is_over else 1)


func _model_at(id: StringName) -> CampaignModel:
	var model: CampaignModel = CampaignModel.new()
	while not model.is_finished and model.current()["id"] != id:
		var step: Dictionary = model.current()
		if step["type"] == &"choice":
			model.choose(StringName(_args.get("--ending", "close")))
		elif step["type"] in CampaignModel.QUESTION_TYPES:
			model.answer(model.questions()[step["id"]][-1 if _args.has("--last") else 0])
		else:
			model.advance()
	return model


func _add_bot(main: Node) -> void:
	_bot.player = _player
	_bot.vortex = main.get_node("World/Vortex")
	_bot.session = _session
	_bot.hud = _hud
	_bot.marks = _campaign.marks
	_bot.is_touch = main.get("uses_touch")
	_bot.is_left = Settings.data.hands != SettingsData.Hands.RIGHT
	add_child(_bot)
	_hud.barks.line_shown.connect(func(speaker: StringName, text: String) -> void:
		print("  %5.1f  %s: %s" % [_seconds, speaker, text]))


func _play(id: StringName) -> bool:
	var every: float = float(_args.get("--every", "1.0"))
	var next: float = float(_args.get("--from", "0.3"))
	var until: float = float(_args.get("--until", str(MOST_SECONDS)))
	while _seconds < until:
		if _campaign.model.current().get("id", &"") != id:
			return true
		if _seconds >= next and (_args.has("--shots") or _args.has("--nexo")):
			next += every
			if _args.has("--nexo"):
				_tell_nexo()
			if _args.has("--shots"):
				await _save("%s/%05.1f.png" % [_args["--shots"], _seconds])
		_bot.play(TICK, _campaign.has_control())
		if Settings.data.hands == SettingsData.Hands.BOTH and _hud.goal.is_finite():
			# As a thumb on the other half of the screen.
			var error: float = angle_difference(_player.look_yaw, Assist.angles_to(_player.global_position, _hud.goal).x)
			_player.look_yaw += clampf(error, -TURN_SPEED * TICK, TURN_SPEED * TICK)
		await get_tree().physics_frame
		_seconds += TICK
	return false


## Where it is, and where on the screen: from 0, left and top, to 1.
func _tell_nexo() -> void:
	var nexo: Companion = _campaign.companion
	if not nexo.is_here() or not nexo.body.visible:
		print("  %5.1f  NEXO: not seen" % _seconds)
		return
	var at: Vector3 = nexo.global_position
	var camera: Camera3D = get_viewport().get_camera_3d()
	var size: Vector2 = get_viewport().get_visible_rect().size
	var spot: Vector2 = camera.unproject_position(at) / size
	# Without a window the picture is not as wide as a real one.
	spot.x = 0.5 + (spot.x - 0.5) * size.aspect() / WIDE
	print("  %5.1f  NEXO: %s %s, %.1f m from them, %s" % [_seconds, nexo.mood, at.snappedf(0.1), at.distance_to(_player.vortex_center()),
			"behind the camera" if camera.is_position_behind(at) else "on the screen %s, %.1f m away" % [spot.snappedf(0.01), at.distance_to(camera.global_position)]])


func _draw_frames(draws: bool) -> void:
	RenderingServer.render_loop_enabled = draws
	RenderingServer.viewport_set_update_mode(get_tree().root.get_viewport_rid(),
			RenderingServer.VIEWPORT_UPDATE_ALWAYS if draws else RenderingServer.VIEWPORT_UPDATE_DISABLED)


func _save(path: String) -> void:
	_draw_frames(true)
	for i: int in BURST:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	_draw_frames(false)

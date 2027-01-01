extends Node
## Development aid: a bot plays one of the stretches of Marks, tells how long each circle
## takes and, if asked, saves what is seen every so often. Only the frames that are saved are
## drawn, so it does not take long without a graphics card.
## godot --path . --fixed-fps 60 res://tools/play_marks.tscn -- --step=close_shift|release_run
##   --hands=0|1|2 (both, left, right)  --touch  --low  --reduced
##   --shots=DIR  --every=SECONDS  --from=SECONDS  --until=SECONDS
##   --answers=farewell/go,suspicion/tell,truce/fire
## With both hands, and touch, the camera turns as slowly as a thumb does it.

const TICK: float = 1.0 / 60.0
const MOST_SECONDS: float = 120.0
const TURN_SPEED: float = 1.6
const TURN_DELAY: float = 0.5
const BURST: int = 2

var _args: Dictionary[String, String] = {}
var _marks: Marks = Marks.new()
var _bot: GoalPlayer = GoalPlayer.new()
var _session: GameSession
var _player: Player
var _hud: Hud
var _seconds: float = 0.0
var _seen: float = 0.0
var _is_over: bool = false


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_args[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	Settings.path = "user://play_marks_%d.cfg" % OS.get_process_id()
	Settings.data = SettingsData.new()
	Settings.data.hands = int(_args.get("--hands", "0")) as SettingsData.Hands
	Settings.data.hands_asked = true
	Settings.data.notice_read = true
	Settings.data.quality = SettingsData.Quality.LOW if _args.has("--low") else SettingsData.Quality.MEDIUM
	Settings.data.reduce_flashes = _args.has("--reduced")
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.set("campaign_path", "user://play_marks_none_%d.cfg" % OS.get_process_id())
	add_child(main)
	while not main.get("is_loaded"):
		await get_tree().process_frame
	_session = main.get_node("World/GameSession")
	_player = main.get_node("World/Player")
	_hud = main.get_node("UI/Hud")
	var campaign: CampaignDirector = main.get("campaign")
	main.call("start_endless")
	_session.is_endless = false
	var step: Dictionary = campaign.model.story.steps[campaign.model.story.steps.find_custom(
			func(one: Dictionary) -> bool: return one["id"] == StringName(_args.get("--step", "close_shift")))]
	_session.go_to(step["level"])
	_session.restart()
	for i: int in 5:
		await get_tree().physics_frame
	_add_marks(main, campaign.model.story)
	_marks.play(step)
	if _args.has("--shots"):
		DirAccess.make_dir_recursive_absolute(_args["--shots"])
		_draw_frames(false)
	await _play(step)
	print("FINISHED %s in %.1f s, health %d" % [step["id"], _seconds, roundi(_session.health.current)] if _is_over
			else "NOT FINISHED after %.1f s" % _seconds)
	_bot.let_go()
	_draw_frames(true)
	for path: String in DirAccess.get_files_at("user://"):
		if path.begins_with("play_marks_"):
			DirAccess.remove_absolute("user://" + path)
	AppExit.quit(get_tree(), 0 if _is_over else 1)


func _add_marks(main: Node, story: DialogueScript) -> void:
	var answers: PackedStringArray = (_args.get("--answers", "farewell/stay,suspicion/hide,truce/listen")).split(",")
	_marks.session = _session
	_marks.player = _player
	_marks.vortex = main.get_node("World/Vortex")
	_marks.hud = _hud
	_marks.story = story
	_marks.shown = func(items: Array) -> Array:
		return items.filter(func(item: Dictionary) -> bool: return not item.has("if") or String(item["if"]) in answers)
	(main.get("campaign") as Node).add_child(_marks)
	_marks.ended.connect(func() -> void: _is_over = true)
	_hud.barks.line_shown.connect(func(speaker: StringName, text: String) -> void:
		print("  %5.1f  %s: %s" % [_seconds, speaker, text]))
	_bot.player = _player
	_bot.vortex = _marks.vortex
	_bot.session = _session
	_bot.hud = _hud
	_bot.marks = _marks
	_bot.is_touch = main.get("uses_touch")
	_bot.is_left = Settings.data.hands != SettingsData.Hands.RIGHT
	add_child(_bot)


func _play(step: Dictionary) -> void:
	var index: int = -1
	var every: float = float(_args.get("--every", "1.0"))
	var next: float = float(_args.get("--from", "0.3"))
	var until: float = float(_args.get("--until", str(MOST_SECONDS)))
	while not _is_over and _seconds < until:
		if _marks.get("_index") != index:
			index = _marks.get("_index")
			print("%5.1f  (%d s) %s" % [_seconds, Time.get_ticks_msec() / 1000, step["marks"][index]["text"]])
		if _args.has("--shots") and _seconds >= next:
			next += every
			await _save("%s/%04.1f.png" % [_args["--shots"], _seconds])
		_bot.play(TICK, _marks.is_active())
		if Settings.data.hands == SettingsData.Hands.BOTH:
			_turn()
			if _bot.is_told_to_launch():
				# The button is far from the finger that walks.
				_press_launch()
		await get_tree().physics_frame
		_seconds += TICK


## As a thumb on the other half of the screen.
func _turn() -> void:
	_seen = _seen + TICK if _hud.goal.is_finite() else 0.0
	if _seen > TURN_DELAY:
		var error: float = angle_difference(_player.look_yaw, Assist.angles_to(_player.global_position, _hud.goal).x)
		_player.look_yaw += clampf(error, -TURN_SPEED * TICK, TURN_SPEED * TICK)


func _press_launch() -> void:
	if not _bot.is_touch:
		return
	var touch: TouchInput = _hud.get("_touch")
	for pressed: bool in [true, false] as Array[bool]:
		var event: InputEventScreenTouch = InputEventScreenTouch.new()
		event.index = 1
		event.position = get_tree().root.get_final_transform() * touch.launch_center
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func _draw_frames(draws: bool) -> void:
	RenderingServer.render_loop_enabled = draws
	RenderingServer.viewport_set_update_mode(get_tree().root.get_viewport_rid(),
			RenderingServer.VIEWPORT_UPDATE_ALWAYS if draws else RenderingServer.VIEWPORT_UPDATE_DISABLED)


func _save(path: String) -> void:
	_draw_frames(true)
	for i: int in BURST:
		await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	image.save_png(path)
	print("  %5.1f  saved at %d s, %d draws, %dk triangles, %d MB" % [_seconds, Time.get_ticks_msec() / 1000,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])
	_draw_frames(false)

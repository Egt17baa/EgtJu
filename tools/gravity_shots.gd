extends Node
## Development aid: pictures of the zones of gravity and of what hangs, in the whole game and from the camera of the player.
## godot --path . --rendering-method mobile --fixed-fps 60 --resolution 1280x720 res://tools/gravity_shots.tscn --
##   --out=DIR  --level=hangar|cargo_deck  the endless mode there, or  --step=ID  that step of the story
##   --stand=x,z,yaw,pitch  where they are and look, in degrees  --at=60,120  the ticks of the pictures
##   --quality=low|medium|high  --touch  as on a phone  --tag=NAME  goes in the names  --bot  a hand plays meanwhile
##   --every=N  one each N ticks, from the first to the last of --at: for a video

var _args: Dictionary[String, String] = {}
var _main: Node
var _session: GameSession
var _player: Player


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_args[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	seed(11)
	Settings.path = "user://gravity_shots_%d.cfg" % OS.get_process_id()
	Settings.data = SettingsData.new()
	Settings.data.hands_asked = true
	Settings.data.quality = SettingsData.Quality[(_args.get("--quality", "high") as String).to_upper()]
	Settings.apply()
	EndlessDirector.starts_anywhere = false
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	for path: String in ["campaign_path", "station_path"]:
		_main.set(path, "user://gravity_shots_%d_%s.cfg" % [OS.get_process_id(), path])
	_session = _main.get_node("World/GameSession")
	_session.record_path = "user://gravity_shots_%d_record.cfg" % OS.get_process_id()
	_player = _main.get_node("World/Player")
	add_child(_main)
	while not _main.get("is_loaded"):
		await get_tree().process_frame
	# Many times faster than turning off the loop of the RenderingServer, which goes on drawing.
	get_viewport().disable_3d = true
	if _args.has("--step"):
		await _enter_step()
	else:
		await _enter_endless()
	if _args.has("--stand"):
		var stand: PackedStringArray = _args["--stand"].split(",")
		_player.look_yaw = deg_to_rad(stand[2].to_float())
		_player.look_pitch = deg_to_rad(stand[3].to_float())
		_player.teleport(Vector3(stand[0].to_float(), 0.0, stand[1].to_float()))
	await _take_all()
	AppExit.quit(get_tree(), 0)


func _enter_step() -> void:
	var campaign: CampaignDirector = _main.get("campaign")
	_main.call("start_campaign")
	var model: CampaignModel = CampaignModel.new()
	if not model.restore({"step": StringName(_args["--step"])}, &"close"):
		push_error("no such step")
	campaign.model = model
	campaign.data.record(model, campaign.upgrades)
	campaign.retry()
	await _ticks(20)


func _enter_endless() -> void:
	var endless: EndlessDirector = _main.get("endless")
	var level: StringName = StringName(_args.get("--level", "hangar"))
	var its_own: Array[Dictionary] = endless.places.filter(func(one: Dictionary) -> bool: return one["id"] == level)
	endless.places = its_own + endless.places.filter(func(one: Dictionary) -> bool: return one["id"] != level)
	_main.call("start_endless")
	while endless.station.place.is_empty() or endless.crossing != EndlessDirector.Crossing.NONE:
		await get_tree().physics_frame
	if not _args.has("--bot"):
		_session.is_harmless = true


func _take_all() -> void:
	var bot: GoalPlayer
	if _args.has("--bot"):
		bot = GoalPlayer.new()
		bot.player = _player
		bot.vortex = _main.get_node("World/Vortex")
		bot.session = _session
		bot.hud = _main.get_node("UI/Hud")
		bot.is_touch = _args.has("--touch")
		add_child(bot)
	var times: Array[int] = []
	for at: String in (_args.get("--at", "60") as String).split(","):
		times.append(at.to_int())
	var every: int = (_args.get("--every", "0") as String).to_int()
	if every > 0:
		times.assign(range(times[0], times[times.size() - 1] + 1, every))
	var tick: int = 0
	for at: int in times:
		while tick < at:
			if bot != null:
				bot.play(1.0 / 60.0, true)
			await get_tree().physics_frame
			tick += 1
		await _save("%s_%05d" % [_args.get("--tag", _args.get("--step", _args.get("--level", "hangar"))), at])


func _save(title: String) -> void:
	# Nothing moves while it is drawn.
	var world: Node = _main.get_node("World")
	world.process_mode = Node.PROCESS_MODE_DISABLED
	get_viewport().disable_3d = false
	for i: int in 2:
		await RenderingServer.frame_post_draw
	var path: String = "%s/%s.png" % [_args.get("--out", "user://"), title]
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	get_viewport().get_texture().get_image().save_png(path)
	print("%s: %d draws" % [path.get_file(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	get_viewport().disable_3d = true
	world.process_mode = Node.PROCESS_MODE_INHERIT


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame

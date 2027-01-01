extends Node
## Development aid: pictures of the zones of gravity and of what hangs, in the whole game and from the camera of the player.
## godot --path . --rendering-method mobile --fixed-fps 60 --resolution 1280x720 res://tools/gravity_shots.tscn --
##   --out=DIR  --level=hangar|cargo_deck|yard  the endless mode there, or  --step=ID  that step of the story
##   --stand=x,z,yaw,pitch[,y]  where they are and look, in degrees  --at=60,120  the ticks of the pictures
##   --quality=low|medium|high  --touch  as on a phone  --tag=NAME  goes in the names  --bot  a hand plays meanwhile
##   --line  four columns in a row ahead of them, instead of the ones of the place  --time  how long the view takes to draw
##   --layers  how many times the columns and their floors paint each pixel, on average and at most
##   --tide  that of the yard begins to warn with the first tick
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
	Settings.data.notice_read = true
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
		_player.teleport(Vector3(stand[0].to_float(), stand[4].to_float() if stand.size() > 4 else 0.0, stand[1].to_float()))
	if _args.has("--line"):
		_put_in_line()
	if _args.has("--tide"):
		await _ticks(5)
		var tide: Tide = (_main.find_children("*", "GravityKeeper", true, false)[0] as GravityKeeper).tide
		tide.phase = Tide.Phase.LOW
		tide.time = 1000.0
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


func _put_in_line() -> void:
	var keeper: GravityKeeper = _main.find_children("*", "GravityKeeper", true, false)[0]
	keeper.set_physics_process(false)
	keeper.call("_drop_all")
	var ahead: Vector3 = Basis(Vector3.UP, _player.look_yaw) * Vector3.FORWARD
	var places: Array[Dictionary] = []
	for i: int in 4:
		var at: Vector3 = _player.global_position + ahead * (4.0 + 5.5 * i)
		places.append({"kind": GravityField.Kind.HEAVY if i == 2 else GravityField.Kind.LIFT, "at": at, "radius": 2.4, "height": 6.4})
	keeper.open(places)


## Alone in the picture, each layer adds a bit of light.
func _count_layers(title: String) -> void:
	const EACH: float = 0.05
	const ALONE: int = 1 << 19
	var camera: Camera3D = get_viewport().get_camera_3d()
	var before: int = camera.cull_mask
	var air: Environment = Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color.BLACK
	camera.environment = air
	camera.cull_mask = ALONE
	var shaders: Dictionary[ShaderMaterial, Shader] = {}
	for node: Node in _main.find_children("*", "MultiMeshInstance3D", true, false):
		if not node.get_parent() is GravityView:
			continue
		(node as MultiMeshInstance3D).layers = ALONE
		var material: ShaderMaterial = (node as MultiMeshInstance3D).multimesh.mesh.surface_get_material(0)
		shaders[material] = material.shader
		var plain: Shader = Shader.new()
		var code: String = material.shader.code.replace("blend_mix", "blend_add")
		var last: int = code.rfind("ALPHA = ") if not code.contains("#define PAD") else code.find("ALPHA = ", code.find("void fragment"))
		var end: int = code.find(";", last)
		plain.code = code.substr(0, last) + "ALPHA = 1.0; ALBEDO = vec3(%f)" % EACH + code.substr(end)
		material.shader = plain
	var over: Array[Node] = _main.find_children("*", "CanvasLayer", true, false).filter(func(one: Node) -> bool: return (one as CanvasLayer).visible)
	for one: CanvasLayer in over:
		one.hide()
	for i: int in 3:
		await RenderingServer.frame_post_draw
	var picture: Image = get_viewport().get_texture().get_image()
	picture.convert(Image.FORMAT_RGBF)
	var all: float = 0.0
	var most: float = 0.0
	var count: int = 0
	for x: int in range(0, picture.get_width(), 4):
		for y: int in range(0, picture.get_height(), 4):
			var layers: float = picture.get_pixel(x, y).srgb_to_linear().g / EACH
			all += layers
			most = maxf(most, layers)
			count += 1
	print("%s: %.2f layers for each pixel, %.1f at most" % [title, all / count, most])
	for material: ShaderMaterial in shaders:
		material.shader = shaders[material]
	for node: Node in _main.find_children("*", "MultiMeshInstance3D", true, false):
		if node.get_parent() is GravityView:
			(node as MultiMeshInstance3D).layers = 1
	for one: CanvasLayer in over:
		one.show()
	camera.environment = null
	camera.cull_mask = before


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
	if _args.has("--time"):
		var from: int = Time.get_ticks_usec()
		for i: int in 20:
			await RenderingServer.frame_post_draw
		print("%s: %.1f ms for each picture" % [path.get_file(), (Time.get_ticks_usec() - from) / 20000.0])
	print("%s: %d draws" % [path.get_file(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	if _args.has("--layers"):
		await _count_layers(path.get_file())
	get_viewport().disable_3d = true
	world.process_mode = Node.PROCESS_MODE_INHERIT


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame

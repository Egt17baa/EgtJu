extends Node3D
## Development aid: the generator of a place in its states, in a real room and always from the same cameras, to compare how
## it looks before and after a change.
## godot --path . --rendering-method mobile --resolution 1280x720 res://tools/generator_shots.tscn --
##   --out=DIR  --level=reactor|cargo_deck|...  --only=empty,running  --from=near,mid  --quality=low|medium|high
##   --reduced  with fewer flashes
##   --bench=FRAMES  times each picture, with and without it, instead of saving it

## Where it stands in each room, and where who looks at it is.
const SPOTS: Dictionary[StringName, Array] = {
	&"reactor": [Vector3(-4.0, 0.0, 4.0), Vector3(8.5, 0.0, 25.7)],
	&"cargo_deck": [Vector3(2.0, 0.0, -3.0), Vector3(3.4, 0.0, 21.5)],
	&"hangar": [Vector3(2.0, 0.0, -12.0), Vector3(-1.3, 0.0, 12.8)],
	&"yard": [Vector3(12.0, 0.0, 13.6), Vector3(1.0, 0.0, 16.0)],
	&"plaza": [Vector3(6.0, 0.0, 24.0), Vector3(-19.0, 0.0, 24.0)],
	&"beach": [Vector3(0.0, 0.0, -14.0), Vector3(0.0, 0.0, 11.0)],
}
## Charge, if it runs, and how many times it has been powered.
const STATES: Dictionary[StringName, Array] = {
	&"empty": [0.0, false, 0], &"restored1": [0.0, false, 1], &"restored2": [0.0, false, 2], &"restored3": [0.0, false, 3],
	&"filling": [0.55, false, 1], &"feeding": [0.8, false, 1], &"running": [1.0, true, 2], &"ending": [0.3, true, 2],
}
## How far, how high, how high it looks and how many degrees around it.
const VIEWS: Dictionary[StringName, Array] = {
	&"near": [3.5, 2.0, 1.2, 28.0], &"mid": [12.0, 2.85, 1.6, 12.0], &"far": [25.0, 2.85, 1.6, 0.0],
	&"side": [4.4, 2.0, 1.15, 95.0], &"back": [4.4, 2.3, 1.15, 158.0], &"play": [7.4, 2.85, 1.9, 0.0], &"cover": [3.8, 2.85, 1.7, 180.0],
}
const READY_TICKS: int = 90
## When what goes in is thrown, before the picture.
const FEED_TICKS: int = 11
const FED: int = 6

var _args: Dictionary[String, String] = {}
var _generator: Generator = Generator.new()
var _player: Player = Player.new()
var _camera: Camera3D = Camera3D.new()


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_args[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	seed(7)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_generator.process_mode = Node.PROCESS_MODE_PAUSABLE
	Settings.path = "user://generator_shots_%d.cfg" % OS.get_process_id()
	Settings.data = SettingsData.new()
	Settings.data.reduce_flashes = _args.has("--reduced")
	Settings.data.quality = SettingsData.Quality[(_args.get("--quality", "high") as String).to_upper()]
	Settings.apply()
	var title: StringName = StringName(_args.get("--level", "reactor") as String)
	var level: Level = Place.create(title) as Level
	add_child(level)
	level.apply_quality(Settings.data.quality)
	level.end_shots()
	add_child(DebrisView.new())
	add_child(_generator)
	add_child(_player)
	_camera.fov = CameraRig.FOV
	add_child(_camera)
	_camera.make_current()
	var at: Vector3 = SPOTS[title][0]
	var way: Vector3 = at.direction_to(SPOTS[title][1] as Vector3)
	for state: String in (_args.get("--only", "empty,filling,feeding,running") as String).split(","):
		for view: String in (_args.get("--from", "near,mid,far") as String).split(","):
			await _take("%s_%s_%s" % [title, state, view], at, way, StringName(state), StringName(view))
	_draw_frames(true)
	AppExit.quit(get_tree(), 0)


func _take(title: String, at: Vector3, way: Vector3, state: StringName, view: StringName) -> void:
	_draw_frames(false)
	_generator.present(at, at + way)
	_generator.show_state(STATES[state][0] as float, STATES[state][1] as bool, STATES[state][2] as int)
	var measures: Array = VIEWS[view]
	var turned: Vector3 = way.rotated(Vector3.UP, deg_to_rad(measures[3] as float))
	var aside: Vector3 = turned.cross(Vector3.UP)
	# In play, the player is in the circle and the camera behind them, over their shoulder.
	var is_near: bool = view == &"play" or view == &"cover"
	_player.visible = is_near or view == &"mid"
	_player.look_yaw = atan2(turned.x, turned.z)
	_player.teleport(at + turned * 2.0 if view == &"play" else at + way * 1.6 if view == &"cover" else at + turned * 3.0 + aside * 2.2)
	if view == &"cover":
		_player.look_yaw += PI
	_camera.look_at_from_position(at + turned * (measures[0] as float) + Vector3.UP * (measures[1] as float) - aside * (1.1 if is_near else 0.0),
			at + Vector3.UP * (measures[2] as float) - aside * (1.1 if is_near else 0.0))
	RenderingServer.global_shader_parameter_set(&"veil_depth", CameraRig.DISTANCE - CameraRig.VEIL_MARGIN if is_near else 0.0)
	for tick: int in READY_TICKS:
		await get_tree().physics_frame
		if state == &"feeding" and tick == READY_TICKS - FEED_TICKS:
			_feed(at + turned * 2.6 + Vector3.UP * 1.4, aside)
	# Drawing takes long here, and the game would go on meanwhile.
	get_tree().paused = not _args.has("--bench")
	_draw_frames(true)
	for i: int in 3:
		await RenderingServer.frame_post_draw
	if _args.has("--bench"):
		await _time(title)
	else:
		DirAccess.make_dir_recursive_absolute(_args["--out"])
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_args["--out"], title])
	get_tree().paused = false
	print("%s: %d draws, at %d s" % [title, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), Time.get_ticks_msec() / 1000.0])


## Several at once, each somewhat ahead of the next one.
func _feed(from: Vector3, aside: Vector3) -> void:
	for i: int in FED:
		var piece: Debris = Debris.create([Debris.Kind.CRATE, Debris.Kind.BARREL, Debris.Kind.SCRAP][i % 3] as Debris.Kind)
		add_child(piece)
		piece.global_position = from + aside * (i - 2.5) * 0.7
		piece.visual_scale = Debris.ORBIT_SCALES[piece.kind]
		_generator.swallow(piece)
		await get_tree().physics_frame


## The same picture without it and with it.
func _time(title: String) -> void:
	for is_there: bool in [false, true, false, true] as Array[bool]:
		_generator.visible = is_there
		var times: PackedFloat64Array = []
		for i: int in int(_args["--bench"]):
			var from: int = Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			times.append((Time.get_ticks_usec() - from) / 1000.0)
		times.sort()
		@warning_ignore("integer_division")
		print("%s, %s: median frame %.1f ms, least %.1f ms, %d draws, %d triangles" % [title, "with" if is_there else "without",
				times[times.size() / 2], times[0],
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), TriangleCount.in_frame(self)])


func _draw_frames(draws: bool) -> void:
	RenderingServer.render_loop_enabled = draws

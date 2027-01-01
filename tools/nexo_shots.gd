extends Node3D
## Development aid: the body of Nexo in all its moods, under the light of the reactor: each one from the front and, under it,
## from behind.
## godot --path . --rendering-method mobile --resolution 1800x1500 res://tools/nexo_shots.tscn -- --out=FILE.png [--quality=low|medium|high]
##   --cost=FRAMES  times the picture with them and without them, instead of saving it

const APART: Vector2 = Vector2(0.72, 0.60)
const COLUMNS: int = 4
const SETTLE_TICKS: int = 110
const HERE: Vector3 = Vector3(6.0, 2.4, 21.0)
const VIEW_HEIGHT: float = 2.45

var _args: Dictionary[String, String] = {}


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_args[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	Settings.path = "user://nexo_shots_%d.cfg" % OS.get_process_id()
	Settings.data = SettingsData.new()
	Settings.data.quality = SettingsData.Quality[(_args.get("--quality", "high") as String).to_upper()]
	Settings.apply()
	var room: Reactor = Reactor.new()
	add_child(room)
	room.apply_quality(Settings.data.quality)
	var moods: Array[StringName] = NexoModel.MOODS.keys()
	var all: Node3D = Node3D.new()
	add_child(all)
	for i: int in moods.size() * 2:
		@warning_ignore("integer_division")
		var place: Vector2 = Vector2(i % COLUMNS - (COLUMNS - 1) / 2.0, i / COLUMNS - 1.5) * APART
		@warning_ignore("integer_division")
		var turned: int = i / COLUMNS % 2
		@warning_ignore("integer_division")
		var mood: StringName = moods[i % COLUMNS + i / COLUMNS / 2 * COLUMNS]
		var nexo: NexoModel = NexoModel.new()
		# The camera looks to +Z.
		nexo.position = HERE + Vector3(-place.x, -place.y, 0.0)
		all.add_child(nexo)
		nexo.show_mood(mood)
		# From a bit to a side, as things are seen.
		nexo.look_at_point(nexo.position + Vector3(-0.45, 0.0, 1.0 if turned else -1.0) * 5.0)
		if turned and mood == &"alert":
			nexo.point_at(nexo.position + Vector3(-3.0, 0.6, 1.0))
	var camera: Camera3D = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = VIEW_HEIGHT
	add_child(camera)
	camera.look_at_from_position(HERE + Vector3(0.0, 0.9, -4.0), HERE)
	camera.make_current()
	RenderingServer.render_loop_enabled = false
	for i: int in SETTLE_TICKS:
		await get_tree().physics_frame
	# None of them blinks in the picture.
	for nexo: NexoModel in all.get_children() as Array[Node]:
		nexo.set(&"_blink_in", 1.0)
	RenderingServer.render_loop_enabled = true
	for i: int in 3:
		await RenderingServer.frame_post_draw
	if _args.has("--cost"):
		var with_them: float = await _time()
		all.hide()
		print("%s: %.1f ms with them, %.1f ms without" % [_args.get("--quality", "high"), with_them, await _time()])
	else:
		get_viewport().get_texture().get_image().save_png(_args["--out"])
	AppExit.quit(get_tree(), 0)


func _time() -> float:
	var times: PackedFloat64Array = []
	for i: int in int(_args["--cost"]):
		var from: int = Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		times.append((Time.get_ticks_usec() - from) / 1000.0)
	times.sort()
	return times[0]

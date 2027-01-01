extends Node3D
## Development aid: every kind of scrap over the floor of a real room, always from the same cameras, to compare how it looks
## before and after a change.
## godot --path . --rendering-method mobile --resolution 1280x576 res://tools/scrap_shots.tscn --
##   --out=DIR  --level=reactor|cargo_deck|hangar  --only=play,far,near0,near1,near2,near3  --quality=low|medium|high
## And other things: door and remains, and in the hangar container, engine, container_back, engine_back, hanging and speaker.

## Where the player would be, and which way they look.
const SPOTS: Dictionary[StringName, Vector3] = {
	&"reactor": Vector3(0.0, 0.0, 17.0), &"cargo_deck": Vector3(3.4, 0.0, 14.0), &"hangar": Vector3(-1.3, 0.0, 10.0),
}
## In the view of the game: how far ahead the first row is, how many in each one, and how far from each other.
const ROW: int = 7
const FIRST_ROW: float = 1.6
const APART: Vector2 = Vector2(1.55, 2.1)
## How many in each picture from near, and how far apart.
const NEAR: int = 4
const NEAR_APART: float = 1.5
const READY_TICKS: int = 100

var _args: Dictionary[String, String] = {}
var _camera: Camera3D = Camera3D.new()


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_args[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	Settings.path = "user://scrap_shots_%d.cfg" % OS.get_process_id()
	Settings.data = SettingsData.new()
	Settings.data.quality = SettingsData.Quality[(_args.get("--quality", "high") as String).to_upper()]
	Settings.apply()
	var title: StringName = StringName(_args.get("--level", "reactor") as String)
	var level: Level = Place.create(title) as Level
	add_child(level)
	if level is Hangar:
		(level as Hangar).set_story(true)
	level.apply_quality(Settings.data.quality)
	level.end_shots()
	add_child(DebrisView.new())
	_camera.fov = CameraRig.FOV
	add_child(_camera)
	_camera.make_current()
	for view: String in (_args.get("--only", "play,near0,near1,near2,near3") as String).split(","):
		await _take(view, SPOTS[title], level)
	AppExit.quit(get_tree(), 0)


func _take(view: String, from: Vector3, level: Level) -> void:
	seed(7)
	RenderingServer.render_loop_enabled = false
	for piece: Debris in Debris.active.duplicate() as Array[Debris]:
		piece.free()
	var extra: Node3D = null
	if view.begins_with("near"):
		var first: int = view.trim_prefix("near").to_int() * NEAR
		for i: int in NEAR:
			_lay((first + i) % Debris.VARIANTS.size(), from + Vector3((i - (NEAR - 1) / 2.0) * NEAR_APART, 0.0, 0.0), 0.6)
		_camera.look_at_from_position(from + Vector3(0.0, 1.9, 3.0), from + Vector3(0.0, 0.35, 0.0))
	elif view.trim_suffix("_back") in ["container", "engine"]:
		_look((level as Hangar).tow_load(StringName(view.trim_suffix("_back"))).global_position,
				Vector3(-4.2, 2.6, -4.2 if view.ends_with("_back") else 4.2), 1.0)
	elif view == "speaker":
		_look(Vector3(-27.0, 2.95, 11.0), Vector3(1.9, 0.1, 1.0), 0.0)
	elif view == "hanging":
		extra = level.hanging_view()
		extra.position = from + Vector3(0.0, 2.6, -3.5)
		add_child(extra)
		_look(from + Vector3(0.0, 0.0, -3.5), Vector3(3.0, 2.0, 7.0), 2.6)
	elif view == "door":
		extra = GoalMark.new()
		add_child(extra)
		extra.add_child(EndlessDirector.create_ring())
		(extra as GoalMark).present(from, EndlessDirector.DOOR_RADIUS)
		_look(from, Vector3(0.0, 2.9, 5.6), 0.6)
	elif view == "remains":
		var left: Remains = Remains.new()
		extra = left
		add_child(left)
		for i: int in 3:
			left.throw_metal(from + Vector3(i - 1.0, 0.8, 0.0), Vector3.UP * 0.6, 4.0, 40, 12, 0.0)
		left.throw_cables(from + Vector3.UP * 0.8, Vector3.UP * 0.5, 3.0, 8)
		left.spill(from + Vector3(1.2, 0.5, 0.6), 0.8)
		left.burn(from + Vector3(-1.0, 0.01, 0.2), Vector3.UP, 1.2, 0.6)
		_look(from, Vector3(0.0, 2.2, 3.2), 0.0)
	else:
		# Two of each, as the player sees them.
		for i: int in Debris.VARIANTS.size() * 2:
			@warning_ignore("integer_division")
			var row: int = i / ROW
			_lay(i % Debris.VARIANTS.size(), from + Vector3((i % ROW - (ROW - 1) / 2.0) * APART.x + 1.35, 0.0, -FIRST_ROW - row * APART.y), randf_range(-PI, PI))
		var back: float = 6.42 if view == "play" else 14.0
		_camera.look_at_from_position(from + Vector3(1.35, 3.2, back), from + Vector3(1.35, 1.0, -4.0))
	for tick: int in READY_TICKS:
		await get_tree().physics_frame
	get_tree().paused = true
	RenderingServer.render_loop_enabled = true
	for i: int in 3:
		await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(_args["--out"])
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_args["--out"], view])
	get_tree().paused = false
	if extra != null:
		extra.free()
	print("%s: %d draws, %d triangles" % [view, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			TriangleCount.in_frame(self)])


## At something, from there, and that much over its foot.
func _look(at: Vector3, back: Vector3, height: float) -> void:
	_camera.look_at_from_position(at + back, at + Vector3.UP * height)


func _lay(variant: int, at: Vector3, turn: float) -> void:
	var piece: Debris = Debris.create(Debris.VARIANTS[variant]["kind"] as Debris.Kind, variant)
	piece.position = at + Vector3.UP * (piece.size.y / 2.0 + 0.03)
	piece.rotation.y = turn
	add_child(piece)

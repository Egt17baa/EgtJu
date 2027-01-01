extends Node3D
## Development aid: the characters as the game shows them, in the real room of the endless
## mode, always from the same cameras, to compare how they look before and after a change.
## godot --path . --rendering-method mobile --resolution 1600x900 res://tools/character_shots.tscn --
##   --out=DIR  --only=back,front  --quality=low|medium|high
##   --level=hangar --at=X,Z  in another room of the story, and where the player stands
##   --bench=FRAMES  times each picture instead of saving it

const READY_TICKS: int = 50
## When a robot breaks in the picture of its pieces.
const BREAK_TICK: int = 15
const FACE_FOV: float = 40.0
## Where the player stands, and which way they look, in degrees.
const HERE: Vector3 = Vector3(0.0, 0.0, 17.0)
const NEAR_WALKERS: Array[Vector3] = [Vector3(3.6, 0.0, 6.5), Vector3(-3.4, 0.0, 3.0), Vector3(-6.4, 0.0, 8.0), Vector3(8.4, 0.0, 3.5)]

## Of each picture: what the player does (load, overload, absorbs, moves), who is there and who breaks,
## and the camera, from the player. Without one, that of the game.
const PICTURES: Dictionary[StringName, Dictionary] = {
	&"back": {"load": 0.0},
	&"run": {"move": Vector2(0.0, 1.0), "load": 0.3},
	&"play": {"load": 0.55, "absorb": true, "walkers": 1},
	&"full": {"load": 1.0, "absorb": true},
	&"burst": {"load": 1.2, "overload": 0.95, "absorb": true},
	&"hurt": {"health": 0.2},
	&"front": {"at": Vector3(-1.9, 1.55, -2.5), "to": Vector3(0.0, 1.0, 0.0), "fov": FACE_FOV},
	&"face": {"at": Vector3(-0.75, 1.75, -1.7), "to": Vector3(0.05, 1.45, 0.0), "fov": FACE_FOV},
	&"behind": {"at": Vector3(1.5, 1.9, 2.4), "to": Vector3(0.0, 1.0, 0.0), "fov": FACE_FOV},
	&"glove": {"at": Vector3(1.75, 1.45, 0.5), "to": Vector3(0.3, 1.15, -0.35), "fov": FACE_FOV, "load": 0.7, "absorb": true},
	&"walker": {"walkers": 1, "at": Vector3(1.6, 1.7, -4.6), "to": Vector3(3.6, 1.35, -10.5), "fov": 45.0},
	&"walker_back": {"walkers": 1, "turned": true, "at": Vector3(1.6, 2.1, -4.6), "to": Vector3(3.6, 1.35, -10.5), "fov": 45.0},
	&"walker_charging": {"walkers": 1, "charge": true, "at": Vector3(1.6, 1.7, -4.6), "to": Vector3(3.6, 1.35, -10.5), "fov": 45.0},
	&"walker_broken": {"walkers": 1, "breaks": true, "ticks": 150, "at": Vector3(1.6, 1.7, -4.6), "to": Vector3(3.6, 1.0, -10.5), "fov": 45.0},
	&"four": {"load": 0.7, "absorb": true, "walkers": 4, "charge": true},
	&"walker_far": {"walkers": 2, "at": Vector3(0.0, 2.2, 3.2), "to": Vector3(0.0, 1.5, -9.0)},
	&"fight": {"walkers": 2, "charge": true, "load": 0.8, "absorb": true, "yaw": -6.0},
}

## Where the player stands in these pictures.
var _here: Vector3 = HERE
var _args: Dictionary[String, String] = {}
var _main: Node
var _player: Player
var _session: GameSession
var _camera: Camera3D = Camera3D.new()
var _picture: Dictionary = {}
var _walkers: Array[Walker] = []
var _tick: int = 0


func _ready() -> void:
	# After the vortex, that tells the player what it really carries.
	process_physics_priority = 1000
	for arg: String in OS.get_cmdline_user_args():
		_args[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	seed(7)
	Settings.path = "user://character_shots_%d.cfg" % OS.get_process_id()
	Settings.data = SettingsData.new()
	Settings.data.hands_asked = true
	Settings.data.notice_read = true
	Settings.data.reduce_flashes = _args.has("--reduced")
	Settings.data.quality = SettingsData.Quality[(_args.get("--quality", "high") as String).to_upper()]
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("campaign_path", "user://character_shots_none.cfg")
	add_child(_main)
	while not _main.get("is_loaded"):
		await get_tree().process_frame
	_session = _main.get_node("World/GameSession")
	_player = _main.get_node("World/Player")
	_main.call("start_endless")
	(_main.get_node("UI") as CanvasLayer).hide()
	_main.set_physics_process(false)
	_session.is_endless = false
	_session.is_harmless = true
	if _args.has("--level"):
		_session.go_to(StringName(_args["--level"]))
	if _args.has("--at"):
		_here = Vector3(float(_args["--at"].get_slice(",", 0)), 0.0, float(_args["--at"].get_slice(",", 1)))
	add_child(_camera)
	_draw_frames(false)
	var only: PackedStringArray = (_args.get("--only", ",".join(PICTURES.keys())) as String).split(",")
	for title: String in only:
		await _take(title, PICTURES[StringName(title)])
	_draw_frames(true)
	AppExit.quit(get_tree(), 0)


func _take(title: String, picture: Dictionary) -> void:
	_walkers.clear()
	_session.clear_enemies()
	for debris: Debris in Debris.active:
		var near_camera: float = debris.global_position.distance_to(_here + (picture.get("at", Vector3.INF) as Vector3))
		if debris.global_position.distance_to(_here) < 5.0 or near_camera < 4.5:
			debris.global_position += Vector3(9.0, 0.0, 4.0)
	_player.look_yaw = deg_to_rad(picture.get("yaw", 0.0) as float)
	_player.look_pitch = Player.START_PITCH
	_player.teleport(_here)
	var walkers: Array[Walker] = []
	for i: int in picture.get("walkers", 0) as int:
		var walker: Walker = _session.spawn_enemy(&"walker", NEAR_WALKERS[i] + Vector3.UP * Walker.CENTER)
		walker.can_fire = false
		walkers.append(walker)
	_picture = picture
	_walkers = walkers
	_tick = 0
	while _tick < (picture.get("ticks", READY_TICKS) as int):
		await get_tree().physics_frame
	if picture.has("at"):
		_camera.fov = picture["fov"] if picture.has("fov") else CameraRig.FOV
		_camera.look_at_from_position(_player.global_position + (picture["at"] as Vector3), _player.global_position + (picture["to"] as Vector3))
		_camera.make_current()
	else:
		(_main.get_node("World/CameraRig") as CameraRig).camera.make_current()
	_draw_frames(true)
	for i: int in 3:
		await RenderingServer.frame_post_draw
	if _args.has("--bench"):
		await _time(title)
	else:
		DirAccess.make_dir_recursive_absolute(_args["--out"])
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_args["--out"], title])
	print("%s: %d draws, %dk triangles, %d MB, at %d s" % [title,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			TriangleCount.in_frame(_main) / 1000.0,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0,
			Time.get_ticks_msec() / 1000.0])
	_draw_frames(false)


## What the game would undo by itself.
func _physics_process(_delta: float) -> void:
	if _picture.is_empty():
		return
	var intent: PlayerIntent = PlayerIntent.new()
	intent.absorb = _picture.get("absorb", false)
	intent.move = _picture.get("move", Vector2.ZERO)
	_player.intent = intent
	_player.show_load(_picture.get("load", 0.0) as float, _picture.get("overload", 0.0) as float)
	_session.health.current = HealthModel.MAX * (_picture.get("health", 1.0) as float)
	if _tick == BREAK_TICK and _picture.has("breaks"):
		for walker: Walker in _walkers:
			walker.hit(1000.0, _player.global_position)
		_walkers.clear()
	for i: int in _walkers.size():
		var walker: Walker = _walkers[i]
		walker.global_position = NEAR_WALKERS[i] + Vector3.UP * Walker.CENTER
		walker.velocity = Vector3.ZERO
		var turned: bool = _picture.get("turned", false)
		var way: Vector3 = _player.global_position - walker.global_position
		walker.rotation.y = atan2(-way.x, -way.z) + (PI * 0.8 if turned else 0.35 * (1 - 2 * i))
		if _tick == 5 and _picture.has("charge") and i == 0:
			walker.can_fire = true
			walker.warning = 3.0
			walker.call(&"_enter", Walker.State.AIMING)
		elif i > 0 or not _picture.has("charge"):
			walker.state = Walker.State.LANDING
			walker.set(&"_state_time", 0.0)
			if _tick == 0:
				walker.call(&"_play", &"Idle-cycle")
	_tick += 1


func _time(title: String) -> void:
	var viewport: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	var times: PackedFloat64Array = []
	for i: int in int(_args["--bench"]):
		var from: int = Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		times.append((Time.get_ticks_usec() - from) / 1000.0)
	times.sort()
	@warning_ignore("integer_division")
	print("%s: median frame %.1f ms, least %.1f ms" % [title, times[times.size() / 2], times[0]])


func _draw_frames(draws: bool) -> void:
	RenderingServer.render_loop_enabled = draws
	RenderingServer.viewport_set_update_mode(get_tree().root.get_viewport_rid(),
			RenderingServer.VIEWPORT_UPDATE_ALWAYS if draws else RenderingServer.VIEWPORT_UPDATE_DISABLED)

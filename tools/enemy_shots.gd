extends Node3D
## Development aid: the enemies that are not bosses as the game shows them, in the real room of the endless
## mode and always from the same cameras, to compare how they look before and after a change.
## godot --path . --rendering-method mobile --resolution 1600x900 res://tools/enemy_shots.tscn --
##   --out=DIR  --only=drone,fight  --quality=low|medium|high
##   --bench=FRAMES  times each picture instead of saving it, and counts what it draws
##   --bare  without debris, that is never twice the same, to compare what two of them cost

const READY_TICKS: int = 60
const HERE: Vector3 = Vector3(0.0, 0.0, 17.0)
## How high the middle of each one is over the floor.
const HEIGHTS: Dictionary[StringName, float] = {&"drone": 1.9, &"hunter": Hunter.CENTER, &"sniper": 3.4, &"escort": Walker.CENTER, &"walker": Walker.CENTER}
## A fight with eight at once, as many as there can be.
const EIGHT: Array[Array] = [
	[&"walker", Vector3(5.6, 0.0, 4.5)], [&"walker", Vector3(-6.2, 0.0, 3.0)], [&"escort", Vector3(0.6, 0.0, 2.5)], [&"hunter", Vector3(2.6, 0.0, 9.0)],
	[&"hunter", Vector3(-3.4, 0.0, 8.0)], [&"drone", Vector3(-2.6, 1.6, 6.5)], [&"drone", Vector3(3.6, 1.9, 5.5)], [&"sniper", Vector3(-8.6, 1.4, 5.0)],
]
## More than there can be, for what they cost.
const TEN: Array[Array] = [
	[&"walker", Vector3(5.6, 0.0, 4.5)], [&"walker", Vector3(-6.2, 0.0, 3.0)], [&"escort", Vector3(0.6, 0.0, 2.5)], [&"hunter", Vector3(2.6, 0.0, 9.0)],
	[&"hunter", Vector3(-3.4, 0.0, 8.0)], [&"drone", Vector3(-2.6, 1.6, 6.5)], [&"drone", Vector3(3.6, 1.9, 5.5)], [&"sniper", Vector3(-8.6, 1.4, 5.0)],
	[&"walker", Vector3(-2.8, 0.0, 0.5)], [&"drone", Vector3(0.4, 2.6, 7.0)],
]
## In a row, 15 m from the camera.
const ROW: Array[Array] = [
	[&"drone", Vector3(-7.6, 0.4, 2.0)], [&"hunter", Vector3(-3.9, 0.0, 2.0)], [&"escort", Vector3(0.0, 0.0, 2.0)], [&"walker", Vector3(4.9, 0.0, 2.0)], [&"sniper", Vector3(8.6, 0.0, 2.0)],
]

## Of each picture: who is there and where, how far into its warning each one is, who breaks, the degrees that they are turned,
## and the camera, from the player. Without one, that of the game.
const PICTURES: Dictionary[StringName, Dictionary] = {
	&"drone": {"who": [[&"drone", Vector3(2.0, 0.0, 11.0)]], "at": Vector3(0.6, 1.75, -2.9), "to": Vector3(2.0, 1.95, -6.0), "fov": 45.0},
	&"hunter": {"who": [[&"hunter", Vector3(2.0, 0.0, 11.0)]], "at": Vector3(0.5, 1.5, -2.6), "to": Vector3(2.0, 0.65, -6.0), "fov": 45.0},
	&"sniper": {"who": [[&"sniper", Vector3(2.0, 0.0, 9.0)]], "at": Vector3(-0.6, 2.3, -2.4), "to": Vector3(1.9, 3.3, -8.0), "fov": 45.0},
	&"escort": {"who": [[&"escort", Vector3(3.6, 0.0, 6.5)]], "at": Vector3(1.4, 1.9, -4.0), "to": Vector3(3.6, 1.75, -10.5), "fov": 45.0},
	&"drone_back": {"who": [[&"drone", Vector3(2.0, 0.0, 11.0)]], "turn": 150.0, "at": Vector3(0.6, 2.5, -2.9), "to": Vector3(2.0, 1.95, -6.0), "fov": 45.0},
	&"hunter_back": {"who": [[&"hunter", Vector3(2.0, 0.0, 11.0)]], "turn": 150.0, "at": Vector3(0.5, 1.7, -2.6), "to": Vector3(2.0, 0.65, -6.0), "fov": 45.0},
	&"sniper_back": {"who": [[&"sniper", Vector3(2.0, 0.0, 9.0)]], "turn": 130.0, "at": Vector3(-0.6, 2.3, -2.4), "to": Vector3(1.9, 3.3, -8.0), "fov": 45.0},
	&"escort_back": {"who": [[&"escort", Vector3(3.6, 0.0, 6.5)]], "turn": 145.0, "at": Vector3(1.4, 2.5, -4.0), "to": Vector3(3.6, 1.75, -10.5), "fov": 45.0},
	&"drone_charging": {"who": [[&"drone", Vector3(2.0, 0.0, 11.0)]], "alert": 0.8, "at": Vector3(0.6, 1.75, -2.9), "to": Vector3(2.0, 1.95, -6.0), "fov": 45.0},
	&"hunter_charging": {"who": [[&"hunter", Vector3(2.0, 0.0, 11.0)]], "alert": 0.8, "at": Vector3(0.5, 1.5, -2.6), "to": Vector3(2.0, 0.65, -6.0), "fov": 45.0},
	&"sniper_charging": {"who": [[&"sniper", Vector3(2.0, 0.0, 9.0)]], "alert": 0.8, "at": Vector3(-0.6, 2.3, -2.4), "to": Vector3(1.9, 3.3, -8.0), "fov": 45.0},
	&"escort_charging": {"who": [[&"escort", Vector3(3.6, 0.0, 6.5)]], "alert": 0.8, "at": Vector3(1.4, 1.9, -4.0), "to": Vector3(3.6, 1.75, -10.5), "fov": 45.0},
	&"drone_broken": {"who": [[&"drone", Vector3(2.0, 0.0, 11.0)]], "breaks": true, "ticks": 420, "at": Vector3(0.6, 1.75, -2.9), "to": Vector3(2.0, 0.6, -7.0), "fov": 50.0},
	&"hunter_broken": {"who": [[&"hunter", Vector3(2.0, 0.0, 10.0)]], "breaks": true, "ticks": 420, "at": Vector3(0.5, 1.6, -2.6), "to": Vector3(2.0, 0.4, -8.0), "fov": 50.0},
	&"sniper_broken": {"who": [[&"sniper", Vector3(2.0, 0.0, 9.0)]], "breaks": true, "ticks": 420, "at": Vector3(-0.2, 1.9, -3.4), "to": Vector3(2.0, 0.5, -9.0), "fov": 50.0},
	&"escort_broken": {"who": [[&"escort", Vector3(3.6, 0.0, 6.5)]], "breaks": true, "ticks": 420, "at": Vector3(1.6, 1.8, -4.6), "to": Vector3(3.6, 0.8, -11.0), "fov": 50.0},
	&"escort_walks": {"who": [[&"escort", Vector3(3.6, 0.0, 6.5)]], "pose": &"Walk-cycle", "ticks": 113, "turn": 80.0, "at": Vector3(1.4, 1.9, -4.0), "to": Vector3(3.6, 1.55, -10.5), "fov": 50.0},
	&"walker_walks": {"who": [[&"walker", Vector3(3.6, 0.0, 6.5)]], "pose": &"Walk-cycle", "ticks": 113, "turn": 80.0, "at": Vector3(1.4, 1.9, -4.0), "to": Vector3(3.6, 1.55, -10.5), "fov": 50.0},
	&"walker": {"who": [[&"walker", Vector3(3.6, 0.0, 6.5)]], "at": Vector3(1.4, 1.9, -4.0), "to": Vector3(3.6, 1.55, -10.5), "fov": 42.0},
	&"walker_back": {"who": [[&"walker", Vector3(3.6, 0.0, 6.5)]], "turn": 145.0, "at": Vector3(1.4, 2.5, -4.0), "to": Vector3(3.6, 1.55, -10.5), "fov": 42.0},
	&"walker_charging": {"who": [[&"walker", Vector3(3.6, 0.0, 6.5)]], "alert": 0.8, "at": Vector3(1.4, 1.9, -4.0), "to": Vector3(3.6, 1.55, -10.5), "fov": 42.0},
	&"walker_broken": {"who": [[&"walker", Vector3(3.6, 0.0, 6.5)]], "breaks": true, "ticks": 420, "at": Vector3(1.6, 1.8, -4.6), "to": Vector3(3.6, 0.8, -11.0), "fov": 50.0},
	&"at_6": {"who": [[&"walker", Vector3(-1.9, 0.0, 11.0)], [&"drone", Vector3(2.0, 0.0, 11.0)]], "turn": 25.0, "at": Vector3(0.0, 2.0, 0.0), "to": Vector3(0.0, 1.6, -6.0), "fov": 70.0},
	&"at_9": {"who": [[&"walker", Vector3(-1.9, 0.0, 8.0)], [&"drone", Vector3(2.0, 0.0, 8.0)]], "turn": 25.0, "at": Vector3(0.0, 2.0, 0.0), "to": Vector3(0.0, 1.6, -9.0), "fov": 70.0},
	&"at_14": {"who": [[&"walker", Vector3(-1.9, 0.0, 3.0)], [&"drone", Vector3(2.0, 0.0, 3.0)]], "turn": 25.0, "at": Vector3(0.0, 2.0, 0.0), "to": Vector3(0.0, 1.6, -14.0), "fov": 70.0},
	&"row": {"who": ROW, "at": Vector3(0.0, 2.2, 0.0), "to": Vector3(0.0, 1.9, -15.0), "fov": 65.0},
	&"row_black": {"who": ROW, "black": true, "at": Vector3(0.0, 2.2, 0.0), "to": Vector3(0.0, 1.9, -15.0), "fov": 65.0},
	&"fight": {"who": EIGHT, "warn": [3, 5], "load": 0.7, "absorb": true},
	&"eight": {"who": EIGHT, "at": Vector3(-1.0, 3.0, 1.5), "to": Vector3(-0.5, 1.5, -11.0), "fov": 62.0},
	&"ten": {"who": TEN, "at": Vector3(-1.0, 3.0, 1.5), "to": Vector3(-0.5, 1.5, -11.0), "fov": 62.0},
}

var _args: Dictionary[String, String] = {}
var _main: Node
var _player: Player
var _session: GameSession
var _camera: Camera3D = Camera3D.new()
var _picture: Dictionary = {}
var _enemies: Array[Enemy] = []
var _places: Array[Transform3D] = []
var _tick: int = 0


func _ready() -> void:
	# After all that moves them.
	process_physics_priority = 1000
	for arg: String in OS.get_cmdline_user_args():
		_args[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	seed(7)
	Settings.path = "user://enemy_shots_%d.cfg" % OS.get_process_id()
	Settings.data = SettingsData.new()
	Settings.data.hands_asked = true
	Settings.data.notice_read = true
	Settings.data.reduce_flashes = _args.has("--reduced")
	Settings.data.quality = SettingsData.Quality[(_args.get("--quality", "high") as String).to_upper()]
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("campaign_path", "user://enemy_shots_none.cfg")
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
	add_child(_camera)
	if _args.has("--bare"):
		for node: Node in _session.spawner.get_children(true):
			if node is DebrisView:
				(node as DebrisView).hide()
	_draw_frames(false)
	for title: String in (_args.get("--only", ",".join(PICTURES.keys())) as String).split(","):
		await _take(title, PICTURES[StringName(title)])
	_draw_frames(true)
	AppExit.quit(get_tree(), 0)


func _take(title: String, picture: Dictionary) -> void:
	_picture = {}
	_enemies.clear()
	_places.clear()
	_session.clear_enemies()
	for node: Node in _main.find_children("*", "Node3D", true, false):
		if node is Wreckage:
			(node as Wreckage).clear()
	for debris: Debris in Debris.active:
		if debris.global_position.distance_to(HERE) < 5.0 or picture.has("at") and debris.global_position.z > 0.0:
			debris.global_position += Vector3(12.0, 0.0, 6.0)
	_player.look_yaw = 0.0
	_player.look_pitch = Player.START_PITCH
	_player.teleport(HERE)
	for one: Array in picture["who"] as Array:
		var kind: StringName = one[0]
		var at: Vector3 = (one[1] as Vector3) + Vector3.UP * HEIGHTS[kind]
		var enemy: Enemy = _session.spawn_enemy(kind, at)
		enemy.can_fire = false
		_enemies.append(enemy)
		var way: Vector3 = HERE - at
		_places.append(Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z) + deg_to_rad(picture.get("turn", 25.0 if picture.has("fov") and _enemies.size() == 1 and (picture["who"] as Array).size() == 1 else 0.0) as float)), at))
	_tick = 0
	_picture = picture
	while _tick < (picture.get("ticks", READY_TICKS) as int):
		await get_tree().physics_frame
	if picture.has("at"):
		_camera.fov = picture["fov"]
		_camera.look_at_from_position(HERE + (picture["at"] as Vector3), HERE + (picture["to"] as Vector3))
		_camera.make_current()
	else:
		(_main.get_node("World/CameraRig") as CameraRig).camera.make_current()
	_player.visible = not picture.has("fov")
	# All of them in a row are to see their shapes, without what covers them.
	if (picture["who"] as Array) == ROW:
		for enemy: Enemy in _enemies:
			if enemy is Escort:
				for dome: MeshInstance3D in enemy.get(&"_domes") as Array[MeshInstance3D]:
					dome.hide()
				(enemy as Escort).set_physics_process(false)
	if picture.has("black"):
		_blacken()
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
	for sheet: Node in _camera.get_children():
		sheet.free()


## What the game would undo by itself.
func _physics_process(_delta: float) -> void:
	if _picture.is_empty():
		return
	var intent: PlayerIntent = PlayerIntent.new()
	intent.absorb = _picture.get("absorb", false)
	_player.intent = intent
	_player.show_load(_picture.get("load", 0.0) as float, 0.0)
	if _tick == 15 and _picture.has("breaks"):
		for enemy: Enemy in _enemies:
			enemy.hit(1000.0, enemy.global_position + Vector3(-0.6, 0.3, 2.0))
		_enemies.clear()
	for i: int in _enemies.size():
		var enemy: Enemy = _enemies[i]
		enemy.global_transform = _places[i]
		enemy.velocity = Vector3.ZERO
		enemy.reset_physics_interpolation()
		var alert: float = _picture.get("alert", 0.8 if i in (_picture.get("warn", []) as Array) else 0.0)
		var skin: MeshInstance3D = enemy.get(&"_skin")
		skin.set_instance_shader_parameter(&"alert", alert)
		skin.set_instance_shader_parameter(&"charge", alert)
		if enemy is Walker:
			(enemy as Walker).state = Walker.State.LANDING
			enemy.set(&"_state_time", 0.0)
			if _tick == 0:
				enemy.call(&"_play", _picture.get("pose", &"Idle-cycle") as StringName)
	_tick += 1


## All of them in black before white, to see only their shapes.
func _blacken() -> void:
	var black: StandardMaterial3D = StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color.BLACK
	for enemy: Enemy in _enemies:
		for node: Node in enemy.find_children("*", "GeometryInstance3D", true, false):
			(node as GeometryInstance3D).visible = node == enemy.get(&"_skin")
		(enemy.get(&"_skin") as MeshInstance3D).material_override = black
	var sheet: MeshInstance3D = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(200.0, 200.0)
	sheet.mesh = quad
	var white: StandardMaterial3D = StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.albedo_color = Color(0.8, 0.82, 0.85)
	white.disable_fog = true
	black.disable_fog = true
	# Over all that is not one of them.
	white.no_depth_test = true
	white.render_priority = 126
	white.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	black.no_depth_test = true
	black.render_priority = 127
	black.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sheet.material_override = white
	_camera.add_child(sheet)
	sheet.position.z = -30.0


func _time(title: String) -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var times: PackedFloat64Array = []
	for i: int in int(_args["--bench"]):
		var from: int = Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		times.append((Time.get_ticks_usec() - from) / 1000.0)
	times.sort()
	@warning_ignore("integer_division")
	print("%s: median frame %.1f ms, least %.1f ms, %d draws, %d triangles" % [title, times[times.size() / 2], times[0],
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])


func _draw_frames(draws: bool) -> void:
	RenderingServer.render_loop_enabled = draws
	RenderingServer.viewport_set_update_mode(get_tree().root.get_viewport_rid(),
			RenderingServer.VIEWPORT_UPDATE_ALWAYS if draws else RenderingServer.VIEWPORT_UPDATE_DISABLED)

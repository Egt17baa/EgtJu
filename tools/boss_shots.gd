extends Node3D
## Development aid: the two large machines as the game shows them, in the room of the endless mode, always from the same
## cameras, to compare how they look before and after a change. As tools/character_shots.gd does with the small ones.
## godot --path . --rendering-method mobile --resolution 1600x900 res://tools/boss_shots.tscn --
##   --out=DIR  --only=front,back  --quality=low|medium|high
##   --level=cargo_deck  in another place, without what may be in the way there  --reduced  with fewer flashes
##   --at=X,Z  the machine there, where a place has something in the middle
##   --bench=FRAMES  times each picture instead of saving it
##   --flash=TICKS  how much of the picture shines from the moment that it does what it does, instead of saving it

## Where the player stands, looking to -Z, and where the machine does.
const HERE: Vector3 = Vector3(0.0, 0.0, 19.0)
const PLACES: Dictionary[StringName, Vector3] = {&"miniboss": Vector3(1.0, 0.0, 5.0), &"guardian": Vector3(0.5, 0.0, 3.0)}
## The view of both from near: from how far and how high, for each metre of its height, and where it looks.
const HEIGHTS: Dictionary[StringName, float] = {&"miniboss": 4.4, &"guardian": 7.0}
const FACE_FOV: float = 45.0

## Of each picture: which one, what it does, for how many ticks, how far the camera goes around it (degrees from its
## front; without it, the camera of the game), and how many plates it has lost or in which phase it is.
const PICTURES: Dictionary[StringName, Dictionary] = {
	&"front": {"who": &"miniboss", "around": 28.0},
	&"side": {"who": &"miniboss", "around": 82.0},
	&"back": {"who": &"miniboss", "around": 152.0},
	&"face": {"who": &"miniboss", "around": 8.0, "near": 0.62},
	&"slam": {"who": &"miniboss", "around": 28.0, "does": Miniboss.Attack.SLAM, "after": 23},
	&"slammed": {"who": &"miniboss", "around": 28.0, "does": Miniboss.Attack.SLAM, "after": 34},
	&"sweep": {"who": &"miniboss", "around": 28.0, "does": Miniboss.Attack.SWEEP, "after": 50},
	&"two_left": {"who": &"miniboss", "around": 28.0, "lost": 1},
	&"guarding": {"who": &"miniboss", "around": 28.0, "lost": 3},
	&"open": {"who": &"miniboss", "around": 28.0, "lost": 3, "state": &"open", "after": 40},
	&"breaking": {"who": &"miniboss", "around": 28.0, "dies": true, "after": 9},
	&"broken": {"who": &"miniboss", "around": 28.0, "dies": true, "after": 130},
	&"core_last": {"who": &"miniboss", "around": 28.0, "dies": true, "after": 48},
	&"core_bursts": {"who": &"miniboss", "around": 28.0, "dies": true, "after": 62},
	&"play": {"who": &"miniboss", "vortex": 0.8},
	&"play_dies": {"who": &"miniboss", "vortex": 0.8, "dies": true, "after": 9},
	&"play_slam": {"who": &"miniboss", "vortex": 0.8, "does": Miniboss.Attack.SLAM, "after": 23},
	&"far": {"who": &"miniboss", "z": -3.0},
	&"g_front": {"who": &"guardian", "around": 25.0},
	&"g_side": {"who": &"guardian", "around": 80.0},
	&"g_back": {"who": &"guardian", "around": 152.0},
	&"g_face": {"who": &"guardian", "around": 6.0, "near": 0.6},
	&"g_volley": {"who": &"guardian", "around": 25.0, "does": Guardian.Attack.VOLLEY, "after": 50},
	&"g_strikes": {"who": &"guardian", "around": 25.0, "does": Guardian.Attack.STRIKES, "after": 38},
	&"g_storm": {"who": &"guardian", "around": 25.0, "phase": 3, "does": Guardian.Attack.STORM, "after": 80},
	&"g_venting": {"who": &"guardian", "around": 25.0, "state": Guardian.State.VENTING, "after": 50},
	&"g_changing": {"who": &"guardian", "around": 25.0, "phase": 2, "state": Guardian.State.CHANGING, "after": 60},
	&"g_open": {"who": &"guardian", "around": 25.0, "phase": 2},
	&"g_staggered": {"who": &"guardian", "around": 25.0, "phase": 2, "state": Guardian.State.STAGGERED, "after": 60},
	&"g_third": {"who": &"guardian", "around": 25.0, "phase": 3},
	&"g_cooling": {"who": &"guardian", "around": 25.0, "phase": 3, "state": Guardian.State.COOLING, "after": 60},
	&"g_dying": {"who": &"guardian", "around": 25.0, "phase": 3, "dies": true, "after": 12},
	&"g_fallen": {"who": &"guardian", "around": 25.0, "phase": 3, "dies": true, "after": 160},
	&"g_play": {"who": &"guardian", "vortex": 0.8},
	&"g_play_open": {"who": &"guardian", "vortex": 0.8, "phase": 2},
	&"g_play_venting": {"who": &"guardian", "vortex": 0.8, "state": Guardian.State.VENTING, "after": 50},
	&"g_play_volley": {"who": &"guardian", "vortex": 0.8, "does": Guardian.Attack.VOLLEY, "after": 50},
	&"g_play_dies": {"who": &"guardian", "vortex": 0.8, "phase": 3, "dies": true, "after": 12},
	&"g_far": {"who": &"guardian", "z": -6.0},
}
const SETTLE_TICKS: int = 75

var _args: Dictionary[String, String] = {}
var _main: Node
var _player: Player
var _session: GameSession
var _camera: Camera3D = Camera3D.new()
var _picture: Dictionary = {}
var _boss: Enemy
var _place: Vector3 = Vector3.ZERO


func _ready() -> void:
	# After everything that would move them.
	process_physics_priority = 1000
	for arg: String in OS.get_cmdline_user_args():
		_args[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	Settings.path = "user://boss_shots_%d.cfg" % OS.get_process_id()
	Settings.data = SettingsData.new()
	Settings.data.hands_asked = true
	Settings.data.notice_read = true
	Settings.data.reduce_flashes = _args.has("--reduced")
	Settings.data.quality = SettingsData.Quality[(_args.get("--quality", "high") as String).to_upper()]
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("campaign_path", "user://boss_shots_none.cfg")
	add_child(_main)
	while not _main.get("is_loaded"):
		await get_tree().process_frame
	_session = _main.get_node("World/GameSession")
	_player = _main.get_node("World/Player")
	_main.call("start_endless")
	if _args.has("--level"):
		_session.go_to(StringName(_args["--level"]))
	(_main.get_node("UI") as CanvasLayer).hide()
	_main.set_physics_process(false)
	_session.is_endless = false
	_session.is_harmless = true
	add_child(_camera)
	_draw_frames(false)
	for title: String in (_args.get("--only", ",".join(PICTURES.keys())) as String).split(","):
		await _take(title, PICTURES[StringName(title)])
	_draw_frames(true)
	Settings.set_process(false)
	AppExit.quit(get_tree(), 0)


func _take(title: String, picture: Dictionary) -> void:
	_picture = {}
	seed(7)
	_session.clear_enemies()
	_session.dismiss_guardian()
	(_main.get_node("World/Vfx") as VfxDirector).wreckage.clear()
	for debris: Debris in Debris.active:
		# Out of the way of the cameras.
		if absf(debris.global_position.x) < 11.0 and debris.global_position.z > -6.0:
			debris.global_position.x += 13.0 * (1.0 if debris.global_position.x > 0.0 else -1.0)
	var who: StringName = picture["who"]
	_player.look_yaw = 0.0
	_player.look_pitch = Player.START_PITCH
	_player.teleport(HERE)
	_place = PLACES[who]
	_place.z = picture.get("z", _place.z)
	if _args.has("--at"):
		_place.x = float(_args["--at"].get_slice(",", 0))
		_place.z = float(_args["--at"].get_slice(",", 1))
	_boss = _session.spawn_enemy(who, _place + Vector3.UP * (Miniboss.CENTER * Miniboss.SIZE + 0.02) if who == &"miniboss" else Vector3.INF)
	_boss.can_fire = false
	_picture = picture
	await _ticks(5)
	if who == &"miniboss":
		_prepare_miniboss(_boss as Miniboss)
	else:
		_prepare_guardian(_boss as Guardian)
	await _ticks(SETTLE_TICKS)
	if _args.has("--flash"):
		await _measure_flash(title)
		return
	_act()
	await _ticks(picture.get("after", 0) as int)
	_aim_camera(who)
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


func _aim_camera(who: StringName) -> void:
	if not _picture.has("around"):
		(_main.get_node("World/CameraRig") as CameraRig).camera.make_current()
		return
	var high: float = HEIGHTS[who]
	var away: float = high * 2.2 * (_picture.get("near", 1.0) as float)
	var front: float = 0.0
	if is_instance_valid(_boss):
		front = _boss.global_rotation.y + PI
	var way: Vector3 = Vector3.BACK.rotated(Vector3.UP, front + deg_to_rad(-(_picture["around"] as float)))
	var place: Vector3 = _place
	if who == &"miniboss" and is_instance_valid(_boss):
		# Wherever it is: it may be falling still, or held up.
		place = _boss.global_position + Vector3.DOWN * Miniboss.CENTER * Miniboss.SIZE
	_camera.fov = FACE_FOV
	_camera.look_at_from_position(place + way * away + Vector3.UP * high * 0.42, place + Vector3.UP * high * 0.46)
	_camera.make_current()


func _prepare_miniboss(boss: Miniboss) -> void:
	for i: int in _picture.get("lost", 0) as int:
		boss.call(&"_tear_off")
	boss.call(&"_enter", Walker.State.WALKING)


func _prepare_guardian(boss: Guardian) -> void:
	var phase: int = _picture.get("phase", 1)
	while boss.phase < phase:
		boss.phase += 1
		boss.call(&"_change_phase")
	if _picture.get("state", -1) as int != Guardian.State.CHANGING:
		boss.call(&"_enter", Guardian.State.RESTING)


func _act() -> void:
	if _picture.has("dies"):
		_boss.health = 1.0
		_boss.is_heavy_blow = true
		if _boss is Miniboss:
			while (_boss as Miniboss).plates_left() > 0:
				_boss.call(&"_tear_off")
			_boss.call(&"_enter", Walker.State.STAGGERED)
		_boss.hit(4000.0, _player.vortex_center(), _boss.aim_node().global_position)
		return
	if _picture.has("does"):
		_boss.can_fire = true
		_boss.call(&"begin" if _boss is Miniboss else &"_begin", _picture["does"])
	elif _picture.has("state") and _boss is Guardian:
		var state: Guardian.State = _picture["state"]
		if state == Guardian.State.COOLING:
			_boss.call(&"_set_open", true)
		_boss.call(&"_enter", state)
	elif _picture.has("state"):
		_boss.call(&"_open")


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


## What the game would undo by itself.
func _physics_process(_delta: float) -> void:
	if _picture.is_empty():
		return
	var intent: PlayerIntent = PlayerIntent.new()
	intent.absorb = _picture.has("vortex")
	_player.intent = intent
	_player.show_load(_picture.get("vortex", 0.0) as float, 0.0)
	_session.health.current = HealthModel.MAX
	if not is_instance_valid(_boss) or _boss.is_queued_for_deletion():
		return
	_boss.global_position = Vector3(_place.x, _boss.global_position.y, _place.z)
	if _boss is Miniboss:
		_boss.set(&"_attack_time", 0.0)
	_boss.velocity.x = 0.0
	_boss.velocity.z = 0.0


func _time(title: String) -> void:
	var times: PackedFloat64Array = []
	for i: int in int(_args["--bench"]):
		var from: int = Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		times.append((Time.get_ticks_usec() - from) / 1000.0)
	times.sort()
	@warning_ignore("integer_division")
	print("%s: median frame %.1f ms, least %.1f ms" % [title, times[times.size() / 2], times[0]])


## Of the picture, what is brighter than white paint and was not before: the most at once, and when.
func _measure_flash(title: String) -> void:
	_aim_camera(_picture["who"] as StringName)
	_draw_frames(true)
	await RenderingServer.frame_post_draw
	var before: Image = await _small_picture()
	_act()
	var most: float = 0.0
	var at: int = 0
	for tick: int in range(0, int(_args["--flash"]), 2):
		await _ticks(2)
		var now: Image = await _small_picture()
		var count: int = 0
		for y: int in now.get_height():
			for x: int in now.get_width():
				var light: float = now.get_pixel(x, y).get_luminance()
				count += int(light > 0.75 and light - before.get_pixel(x, y).get_luminance() > 0.1)
		var part: float = count / float(now.get_width() * now.get_height())
		if part > most:
			most = part
			at = tick
	print("%s: %.1f %% of the picture shines at most, %.2f s after" % [title, most * 100.0, at / 60.0])
	_draw_frames(false)


func _small_picture() -> Image:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	image.resize(160, 90, Image.INTERPOLATE_TRILINEAR)
	return image


func _draw_frames(draws: bool) -> void:
	RenderingServer.render_loop_enabled = draws
	RenderingServer.viewport_set_update_mode(get_tree().root.get_viewport_rid(),
			RenderingServer.VIEWPORT_UPDATE_ALWAYS if draws else RenderingServer.VIEWPORT_UPDATE_DISABLED)

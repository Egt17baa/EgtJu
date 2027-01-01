extends TestCase
## What moves the view without anybody asking for it, in the usual mode and in the comfort one; and the reminder of a rest.

const CAMPAIGN_PATH: String = "user://test_comfort_story.cfg"
const RECORD_PATH: String = "user://test_comfort_record.cfg"
const SETTINGS_PATH: String = "user://test_comfort_settings.cfg"
const TICK: float = 1.0 / 60.0

var _settings: SettingsData
var _settings_path: String
var _main: Node
var _session: GameSession
var _player: Player
var _vortex: Vortex
var _hud: Hud
var _now: float = 1000.0


# ---- The view

## With more, the sides of a wide phone are stretched and rush by.
func test_a_wide_screen_does_not_see_too_wide() -> void:
	for screen: Vector2 in [Vector2(2800, 1280), Vector2(2340, 1080), Vector2(1920, 1080)] as Array[Vector2]:
		for degrees: int in SettingsData.VIEWS:
			var high: float = CameraRig.vertical_fov(screen, degrees)
			check_near(rad_to_deg(2.0 * atan(tan(deg_to_rad(high) / 2.0) * screen.x / screen.y)), degrees, 0.6, "from side to side on %s" % screen)
	check_eq(CameraRig.vertical_fov(Vector2(1024, 768), 105.0), CameraRig.FOV, "on a narrow one, no more from top to bottom")


func test_the_view_follows_the_window_and_the_setting() -> void:
	await _setup()
	var window: Vector2i = tree.root.size
	var rig: CameraRig = _main.get_node("World/CameraRig")
	tree.root.size = Vector2i(2800, 1280)
	await _frames(2)
	var size: Vector2 = tree.root.get_visible_rect().size
	check_near(rig.camera.fov, CameraRig.vertical_fov(size, 95.0), 0.01)
	Settings.data.view_degrees = 85
	Settings.apply()
	check_near(rig.camera.fov, CameraRig.vertical_fov(size, 85.0), 0.01, "at once")
	tree.root.size = window
	_teardown()


## Beside a row of things the camera comes closer once, and does not go in and out at each one.
func test_a_row_of_posts_does_not_pump_the_view() -> void:
	var room: Node3D = Node3D.new()
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = Level.LAYER_WORLD
	room.add_child(body)
	for i: int in 9:
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(0.6, 6.0, 0.6)
		var post: CollisionShape3D = CollisionShape3D.new()
		post.shape = box
		post.position = Vector3(-14.0 + i * 3.5, 3.0, 3.5)
		body.add_child(post)
	var ground: CollisionShape3D = CollisionShape3D.new()
	ground.shape = WorldBoundaryShape3D.new()
	body.add_child(ground)
	var player: Player = Player.new()
	room.add_child(player)
	var rig: CameraRig = CameraRig.new()
	rig.target = player
	room.add_child(rig)
	tree.root.add_child(room)
	player.look_pitch = 0.0
	player.teleport(Vector3(-16.0, 0, 0))
	player.intent.move = Vector2(1, 0)
	var turns: int = 0
	var way: float = 0.0
	var last: float = rig.camera.position.z
	for tick: int in 200:
		await tree.physics_frame
		await tree.process_frame
		var now: float = rig.camera.position.z
		if absf(now - last) > 0.3:
			turns += int(way != 0.0 and signf(now - last) != way)
			way = signf(now - last)
			last = now
		elif (now - last) * way > 0.0:
			last = now
	check(turns <= 3, "in and out %d times" % turns)
	room.free()


## A step, a column of antigravity or a floor: their feet stop at once, and the view does not.
func test_the_view_goes_up_and_down_softly() -> void:
	await _setup()
	_main.set_physics_process(false)
	_session.set_physics_process(false)
	for is_calm: bool in [false, true] as Array[bool]:
		Settings.data.set_comfort(is_calm)
		_player.teleport(Vector3(0, 6, 22))
		var speeds: Array[float] = []
		var last: float = CameraRig.aim_origin(_player).y
		check_near(last, 6.0 + CameraRig.HEIGHT, 0.001, "at once, there")
		for tick: int in 150:
			await tree.physics_frame
			var now: float = CameraRig.aim_origin(_player).y
			speeds.append((now - last) / TICK)
			last = now
		var most: float = 0.0
		for i: int in range(1, speeds.size()):
			most = maxf(most, absf(speeds[i] - speeds[i - 1]) / TICK)
		check(_player.is_on_floor(), "down")
		check_near(last, _player.global_position.y + CameraRig.HEIGHT, 0.01, "and there it stays")
		check(most < (60.0 if is_calm else 110.0), "the jolt: %.0f m/s2" % most)
	_teardown()


# ---- The comfort mode

func test_the_comfort_mode_calms_what_is_seen() -> void:
	await _setup()
	var vfx: VfxDirector = _main.get_node("Vfx") if _main.has_node("Vfx") else _main.find_child("Vfx", true, false)
	var environment: Environment = (_session.arena.get("look") as Look).environment
	var glow: float = environment.glow_intensity
	Settings.data.set_comfort(true)
	Settings.apply()
	vfx.shake.add(1.0)
	vfx.shake.kick(Vector3.RIGHT)
	await _frames(3)
	check_eq((_main.get_node("World/CameraRig") as CameraRig).camera.rotation, Vector3.ZERO, "it does not shake")
	vfx.warp.slow(0.3, 1.0)
	check(not vfx.warp.is_active() and Engine.time_scale == 1.0, "nor slows down")
	check(environment.glow_intensity < glow * 0.6, "with less glow")
	check(Explosion.few_particles and Wreckage.few_pieces, "and less in the air")
	check_eq(GravityField.bob, 0.0, "nobody goes up and down")
	# Without the flashes, it is still calm.
	Settings.data.reduce_flashes = false
	Settings.apply()
	check_eq(vfx.shake.strength, 0.0, "still")
	Settings.data.set_comfort(false)
	Settings.apply()
	check_near(environment.glow_intensity, glow, 0.001, "as before")
	check_eq(vfx.shake.strength, 1.0)
	check_eq(GravityField.bob, GravityField.BOB)
	vfx.warp.slow(0.3, 1.0)
	check(vfx.warp.is_active(), "and it slows down again")
	Settings.data.set_comfort(true)
	Settings.apply()
	check(not vfx.warp.is_active() and Engine.time_scale == 1.0, "even in the middle of it")
	Settings.data.set_comfort(false)
	Settings.apply()
	_teardown()


## The same game: what they do, how hard it is and what is saved.
func test_the_comfort_mode_changes_no_rule() -> void:
	var rules: Array[Array] = []
	await _setup()
	for is_calm: bool in [false, true] as Array[bool]:
		Settings.data.set_comfort(is_calm)
		Settings.apply()
		_player.teleport(Vector3(0, 0, 22))
		_player.look_yaw = 0.0
		var input: InputSource = _main.get("_input_source")
		input.call("_add_look", Vector2(0.3, 0.0))
		var intent: PlayerIntent = input.poll(TICK)
		rules.append([_player.base_speed, intent.look, _vortex.model.capacity, Settings.data.difficulty, _session.record_path,
				Settings.data.sensitivity, _session.health.current])
	check_eq(rules[1], rules[0])
	Settings.data.set_comfort(false)
	_teardown()


## With one hand the view turns by itself: slower, and with softer ends.
func test_the_view_that_turns_by_itself_is_calmer() -> void:
	await _setup()
	_session.process_mode = Node.PROCESS_MODE_DISABLED
	_session.enemies.clear()
	_session.point_of_interest = Vector3(0, 2, 60)
	var most: Array[Vector2] = []
	for is_calm: bool in [false, true] as Array[bool]:
		var assist: Assist = Assist.new()
		assist.player = _player
		assist.vortex = _vortex
		assist.session = _session
		assist.is_one_handed = true
		assist.is_calm = is_calm
		_player.teleport(Vector3(0, 0, 22))
		_player.look_yaw = 0.4
		var last: float = 0.0
		var seen: Vector2 = Vector2.ZERO
		for tick: int in 400:
			var intent: PlayerIntent = PlayerIntent.new()
			intent.look = assist.turn(TICK)
			assist.help(intent, TICK)
			_player.look_yaw = wrapf(_player.look_yaw - intent.look.x, -PI, PI)
			_player.look_pitch += intent.look.y
			var speed: float = intent.look.x / TICK
			seen = seen.max(Vector2(absf(speed), absf(speed - last) / TICK))
			last = speed
		most.append(seen)
		check(absf(angle_difference(_player.look_yaw, Assist.angles_to(CameraRig.aim_origin(_player), _session.point_of_interest).x)) < 0.06,
				"it gets there, %.2f" % _player.look_yaw)
	check(most[0].x <= 1.9 and most[0].y < 9.0, "in the usual mode: %s" % most[0])
	check(most[1].x < most[0].x * 0.8 and most[1].y < most[0].y * 0.7, "in the comfort one: %s" % most[1])
	_teardown()


# ---- The notice

func test_the_notice_can_turn_the_comfort_mode_on() -> void:
	await _setup()
	Settings.data.notice_read = false
	_main.call("go_to_menu")
	var menu: MainMenu = _main.get("menu")
	menu.call("_start", menu.endless_pressed)
	var notice: NoticeMenu = menu.get("_notice")
	check(notice.visible, "also for who had already answered the rest")
	notice.comfort_button.pressed.emit()
	check(Settings.data.comfort and Settings.data.notice_read, "calm")
	check(not notice.visible and (menu.get("_difficulty") as Menu).visible, "and on, without asking twice")
	_teardown()


func test_the_settings_change_each_thing_and_show_the_notice_again() -> void:
	await _setup()
	_main.call("go_to_menu")
	var settings: SettingsMenu = (_main.get("menu") as MainMenu).settings_menu
	(_main.get("menu") as MainMenu).open_submenu(settings)
	settings.comfort_button.pressed.emit()
	var comfort: ComfortMenu = settings.comfort_menu
	check(comfort.visible, "inside the settings")
	comfort.mode_button.pressed.emit()
	check(Settings.data.comfort and Settings.data.reduce_flashes and Settings.data.break_minutes == 15, "all of it")
	comfort.flashes_button.pressed.emit()
	check(Settings.data.comfort and not Settings.data.reduce_flashes, "but one")
	var minutes: Array[int] = []
	for i: int in SettingsData.BREAKS.size():
		comfort.breaks_button.pressed.emit()
		minutes.append(Settings.data.break_minutes)
	check_eq(minutes, [30, 60, 0, 15] as Array[int])
	comfort.view_button.pressed.emit()
	check_eq(Settings.data.view_degrees, 105)
	comfort.read_button.pressed.emit()
	check(comfort.notice.visible and comfort.notice.comfort_button == null, "to read it, and nothing else")
	_main.call("_go_back")
	check(not comfort.notice.visible and comfort.visible, "back")
	_teardown()


# ---- The reminder

func test_the_reminder_waits_for_a_calm_moment() -> void:
	await _setup()
	var keeper: BreakKeeper = _main.get("breaks")
	keeper.clock = func() -> float: return _now
	_session.set_physics_process(false)
	_session.director.cleared = _session.director.wave
	Settings.data.break_minutes = 15
	keeper.timer.played = 15.0 * 60.0
	var enemy: Enemy = _session.spawn_enemy(&"drone", Vector3(0, 3, 0))
	enemy.set_physics_process(false)
	check(not await _is_reminded(), "not in a fight")
	enemy.free()
	_session.enemies.clear()
	_session.is_crossing = true
	check(not await _is_reminded(), "nor between two places")
	_session.is_crossing = false
	check(await _is_reminded(), "now")
	check(keeper.timer.played < 10.0, "and once")
	Settings.data.break_minutes = 0
	keeper.timer.played = 9999.0
	check(not await _is_reminded(), "never")
	_teardown()


## In the story: on a walk, and not while they carry something, run, fly or are struck.
func test_the_reminder_never_comes_in_the_middle_of_something() -> void:
	await _setup()
	_main.set_physics_process(false)
	_session.set_physics_process(false)
	_session.clear_enemies()
	var keeper: BreakKeeper = _main.get("breaks")
	var campaign: CampaignDirector = _main.get("campaign")
	_session.director.cleared = _session.director.wave
	_hud.announce("")
	check(keeper.is_calm(), "nothing happens")
	_player.is_carried = true
	check(not keeper.is_calm(), "nobody reads in the air")
	_player.is_carried = false
	_session.is_endless = false
	campaign.set("_is_active", true)
	for type: StringName in campaign.errands:
		campaign.errands[type].set_physics_process(true)
		check_eq(keeper.is_calm(), type == &"walk", type)
		campaign.errands[type].set_physics_process(false)
	for strikes: float in [0.0, 1.6] as Array[float]:
		campaign.marks.set("_step", {"strikes": strikes})
		campaign.marks.set_physics_process(true)
		check_eq(keeper.is_calm(), strikes == 0.0, "a strike every %.1f s" % strikes)
		campaign.marks.set_physics_process(false)
	campaign.set("_is_active", false)
	_session.is_endless = true
	_teardown()


## Between two waves there are three seconds: the next one waits until it has been read.
func test_the_reminder_is_read_whole_between_two_waves() -> void:
	await _setup()
	_session.is_harmless = true
	var keeper: BreakKeeper = _main.get("breaks")
	var endless: EndlessDirector = _main.get("endless")
	endless.answers_alone = true
	Settings.data.break_minutes = 15
	var seen: Dictionary[int, int] = {}
	keeper.timer.played = 16.0 * 60.0
	for tick: int in 4000:
		await tree.physics_frame
		await tree.process_frame
		var wave: int = _session.director.wave
		if _hud.visible and _hud.is_announcing() and (_hud.get("_banner") as Label).text == BreakKeeper.TEXT:
			check(_session.enemies.is_empty(), "not over a fight")
			seen[wave] = seen.get(wave, 0) + 1
		if tick % 20 == 0:
			for enemy: Enemy in _session.enemies.duplicate() as Array[Enemy]:
				enemy.hit(999.0, enemy.global_position)
		if wave == 5:
			break
	check_eq(_session.director.wave, 5, "it goes on")
	check_eq(seen.size(), 1, "once: %s" % seen)
	check(seen.values().max() > 350, "for as long as it takes: %s" % seen)
	_teardown()


## Something else came instead of it: it was not read.
func test_the_reminder_comes_back_if_it_was_cut_short() -> void:
	await _setup()
	var keeper: BreakKeeper = _main.get("breaks")
	_session.set_physics_process(false)
	_session.clear_enemies()
	_session.director.cleared = _session.director.wave
	Settings.data.break_minutes = 15
	keeper.timer.played = 16.0 * 60.0
	for i: int in 300:
		if (_hud.get("_banner") as Label).text == BreakKeeper.TEXT:
			break
		_hud.announce("")
		await tree.process_frame
	await _frames(60)
	check((_hud.get("_banner") as Label).text == BreakKeeper.TEXT, "it is there")
	_hud.announce("endless.spare_health", "", 0.5)
	await _frames(20)
	check(keeper.timer.is_due(15), "it is still to be said")
	check(await _is_reminded(), "again")
	check(not keeper.timer.is_due(15), "and now it has been")
	_teardown()


## In the next moments, without anything else to read.
func _is_reminded() -> bool:
	for i: int in 400:
		if (_hud.get("_banner") as Label).text != BreakKeeper.TEXT:
			_hud.announce("")
		await tree.process_frame
	var is_told: bool = (_hud.get("_banner") as Label).text == BreakKeeper.TEXT
	_hud.announce("")
	return is_told


func test_a_pause_does_not_count_and_a_long_one_is_a_rest() -> void:
	await _setup()
	var keeper: BreakKeeper = _main.get("breaks")
	keeper.clock = func() -> float: return _now
	Settings.data.break_minutes = 0
	keeper.timer.played = 600.0
	await _frames(60)
	check_near(keeper.timer.played, 601.0, 0.1, "it counts")
	_session.set_paused(true)
	await _frames(60)
	check_near(keeper.timer.played, 601.0, 0.1, "but not the pauses")
	# The phone slept: there are no frames, only another hour.
	_now += 400.0
	await _frames(2)
	check_eq(keeper.timer.played, 0.0, "a rest")
	_session.set_paused(false)
	_main.call("go_to_menu")
	await _frames(60)
	check_eq(keeper.timer.played, 0.0, "nor the menu")
	_teardown()


func _setup() -> void:
	_settings = Settings.data
	_settings_path = Settings.path
	Settings.path = SETTINGS_PATH
	Settings.data = SettingsData.new()
	Settings.data.hands_asked = true
	Settings.data.notice_read = true
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("campaign_path", CAMPAIGN_PATH)
	_session = _main.get_node("World/GameSession")
	_session.record_path = RECORD_PATH
	_player = _main.get_node("World/Player")
	_vortex = _main.get_node("World/Vortex")
	_hud = _main.get_node("UI/Hud")
	tree.root.add_child(_main)
	while not _main.get("is_loaded"):
		await tree.process_frame
	_main.call("start_endless")
	await _frames(5)


func _teardown() -> void:
	tree.paused = false
	_main.free()
	Engine.time_scale = 1.0
	Settings.data = _settings
	Settings.apply()
	Settings.set_process(false)
	Settings.path = _settings_path
	for path: String in [CAMPAIGN_PATH, RECORD_PATH, SETTINGS_PATH] as Array[String]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _frames(count: int) -> void:
	for i: int in count:
		await tree.process_frame

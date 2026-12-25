extends TestCase

const RECORD_PATH: String = "user://test_record.cfg"

var _main: Node
var _session: GameSession
var _player: Player
var _vortex: Vortex
var _spawner: DebrisSpawner
var _kills: Array[Dictionary] = []
var _hurts: Array[float] = []
var _waves: Array[int] = []
var _endings: Array[Vector2i] = []


func test_forty_damage_kills_a_drone_and_scores() -> void:
	await _setup()
	var drone: Drone = _session.spawn_drone(Vector3(0, 3, -12))
	drone.hit(39.0, Vector3.ZERO)
	check_eq(_kills.size(), 0, "39 is not enough")
	drone.hit(1.0, Vector3.ZERO)
	drone.hit(40.0, Vector3.ZERO)
	check_eq(_kills.size(), 1, "and it dies only once")
	check_eq(_kills[0]["gained"], 100)
	check_eq(_session.enemies.size(), 0)
	await _ticks(1)
	check_eq(_scrap().size(), 2, "drops two pieces")
	for piece: Debris in _scrap():
		check_eq(piece.mass_value, 4.0)
	# From the third kill of a combo the multiplier is 2.
	for i: int in 2:
		_session.spawn_drone(Vector3(0, 3, -12)).hit(40.0, Vector3.ZERO)
	check_eq(_session.score.score, 400)
	_teardown()


func test_a_launched_piece_damages_a_drone() -> void:
	await _setup()
	var drone: Drone = _session.spawn_drone(Vector3(0, 3, -10))
	var piece: Debris = _give(Debris.Kind.CAR)
	_vortex.call("_launch")
	check_eq(piece.state, Debris.State.LAUNCHED)
	await _ticks(60)
	check(not is_instance_valid(drone), "a car is enough")
	check_eq(_kills.size(), 1)
	_teardown()


## The piece that hits may be the one that has to make room for the scrap.
func test_a_kill_on_a_full_roof() -> void:
	await _setup()
	_spawner.max_count = 1
	_session.spawn_drone(Vector3(0, 3, -10))
	_give(Debris.Kind.CAR)
	_vortex.call("_launch")
	await _ticks(60)
	check_eq(_kills.size(), 1)
	check_eq(_spawner.get_child_count(), 1, "the count does not grow")
	_teardown()


func test_last_enemy_of_the_wave() -> void:
	await _setup()
	_session.set_physics_process(true)
	for kill: int in 3:
		await _until(func() -> bool: return _session.enemies.size() > 0, 120)
		_session.enemies[0].hit(40.0, Vector3.ZERO)
	check_eq(_kills.map(func(kill: Dictionary) -> bool: return kill["last"]), [false, false, true])
	check_eq(_waves, [1] as Array[int])
	# The slow motion after the last one delays it a bit.
	await _ticks(225)
	check_eq(_waves, [1, 2] as Array[int], "the next one after the break")
	_teardown()


func test_walkers_come_to_the_endless_mode() -> void:
	await _setup()
	_session.set_physics_process(true)
	_session.director.wave = WaveDirector.WALKER_WAVE
	_session.director.set("_to_spawn", WaveDirector.enemies_in_wave(WaveDirector.WALKER_WAVE))
	await _ticks(400)
	var walkers: int = _session.enemies.filter(func(enemy: Enemy) -> bool: return enemy is Walker).size()
	check(walkers >= 2 and walkers < _session.enemies.size(), "%d of %d" % [walkers, _session.enemies.size()])
	_teardown()


func test_walkers_take_the_room_of_others_in_the_endless_mode() -> void:
	await _setup()
	_session.director.wave = WaveDirector.WALKER_WAVE
	_session.director.set("_to_spawn", 5)
	for i: int in 4:
		_session.spawn_enemy(&"walker").can_fire = false
	_session.set_physics_process(true)
	await _ticks(120)
	check_eq(_session.enemies.size(), 4, "there is no room for more")
	_teardown()


func test_the_combo_waits_for_the_next_wave() -> void:
	await _setup()
	_session.set_physics_process(true)
	for kill: int in 3:
		await _until(func() -> bool: return _session.enemies.size() > 0, 120)
		_session.enemies[0].hit(40.0, Vector3.ZERO)
	await _until(func() -> bool: return _waves.size() == 2 and _session.enemies.size() > 0, 400)
	check_eq(_waves, [1, 2] as Array[int])
	check_eq(_session.score.combo, 3, "it survives the break")
	# Only the time counts from here on, not the shots.
	_session.enemy_spawned.connect(func(drone: Drone) -> void: drone.can_fire = false)
	_session.enemies[0].can_fire = false
	await _ticks(170)
	check_eq(_session.score.combo, 3, "still in time")
	await _ticks(20)
	check_eq(_session.score.combo, 0, "too late, with a drone in sight")
	check_eq(_hurts.size(), 0)
	_teardown()


func test_a_hit_during_the_break_ends_the_combo() -> void:
	await _setup()
	_session.score.register_kill(100)
	_session.set_physics_process(true)
	check_eq(_session.enemies.size(), 0)
	_session.call("_hurt", 10.0, GameSession.HurtCause.SHOT, Vector3.ZERO)
	check_eq(_session.score.combo, 0)
	_teardown()


func test_a_shot_spends_a_piece_or_hurts() -> void:
	await _setup()
	_session.score.register_kill(100)
	var piece: Debris = _give(Debris.Kind.CRATE)
	_shoot_player()
	await _ticks(60)
	check(not is_instance_valid(piece), "spent as a shield")
	check_eq(_session.health.current, 100.0)
	check_eq(_session.score.combo, 1)
	check_eq(_session.projectiles.size(), 0)
	_shoot_player()
	await _ticks(60)
	check_eq(_session.health.current, 90.0)
	check_eq(_hurts, [10.0] as Array[float])
	check_eq(_session.hurt_cause, GameSession.HurtCause.SHOT)
	check(_session.hurt_from.distance_to(Vector3(0, 1.4, -10)) < 0.1, "knows where it came from")
	check_eq(_session.score.combo, 0, "breaks the combo")
	_teardown()


## A running player can step over the point where a shot is.
func test_well_aimed_shots_hurt_a_running_player() -> void:
	await _setup()
	_player.set_physics_process(false)
	for running: Vector3 in [Vector3.ZERO, Vector3(0, 0, -9), Vector3(0, 0, 9), Vector3(9, 0, 0),
			Vector3(6.4, 0, -6.4)] as Array[Vector3]:
		var phases: int = 24
		_hurts.clear()
		for phase: int in phases:
			_session.health = HealthModel.new()
			_player.teleport(Vector3(0, 0, 3))
			var seconds: float = 0.4 + phase * 0.0031
			var meeting: Vector3 = _player.vortex_center() + running * seconds
			_session.fire(meeting + Vector3.FORWARD * Projectile.SPEED * seconds, Vector3.BACK)
			for tick: int in 36:
				_player.velocity = running
				_player.move_and_slide()
				await tree.physics_frame
		check_eq(_hurts.size(), phases, "shots that hurt, running at %s" % running)
	_teardown()


func test_a_shot_that_hits_a_wall_does_not_spend_a_piece() -> void:
	await _setup()
	_player.teleport(Vector3(21.15, 0, 9))
	await _ticks(2)
	var piece: Debris = _give(Debris.Kind.CRATE)
	# Against the far side of the duct that covers the player.
	_session.fire(Vector3(12, 1.1, 9), Vector3.RIGHT)
	await _ticks(60)
	check(is_instance_valid(piece), "the duct stopped it")
	check_eq(_session.projectiles.size(), 0)
	_teardown()


func test_the_burst_hurts_right_after_a_shot() -> void:
	await _setup()
	_shoot_player()
	await _until(func() -> bool: return _hurts.size() > 0, 80)
	_vortex.overloaded.emit(_vortex.global_position)
	check_eq(_session.health.current, 60.0)
	check_eq(_hurts, [10.0, 30.0] as Array[float])
	_session.call("_hurt", 10.0, GameSession.HurtCause.SHOT, Vector3.ZERO)
	check_eq(_session.health.current, 60.0, "and it gives its own invulnerability")
	_teardown()


## Freed nodes still get the rest of the tick.
func test_a_drone_killed_in_the_tick_it_would_fire_does_not() -> void:
	await _setup()
	var drone: Drone = _session.spawn_drone(Vector3(0, 3, -12))
	drone.set("_reload", Drone.FIRE_INTERVAL - 0.001)
	await tree.physics_frame
	drone.hit(40.0, Vector3.ZERO)
	await tree.process_frame
	check_eq(_kills.size(), 1)
	check_eq(_session.projectiles.size(), 0)
	_teardown()


func test_old_drones_do_nothing_in_the_new_game() -> void:
	await _setup()
	var drone: Drone = _session.spawn_drone(Vector3(0, 3, -12))
	drone.set("_reload", Drone.FIRE_INTERVAL - 0.001)
	await tree.physics_frame
	_session.restart()
	drone.hit(40.0, Vector3.ZERO)
	await tree.process_frame
	check_eq(_session.projectiles.size(), 0, "no old shots")
	check_eq(_session.score.score, 0, "no old points")
	check_eq(_kills.size(), 0)
	_teardown()


func test_shots_stop_at_walls_and_expire() -> void:
	await _setup()
	_session.fire(Vector3(0, 3, 0), Vector3.DOWN)
	await _ticks(20)
	check_eq(_session.projectiles.size(), 0, "stopped by the floor")
	_session.fire(Vector3(0, 40, 0), Vector3.UP)
	await _ticks(235)
	check_eq(_session.projectiles.size(), 1)
	check_near(_session.projectiles[0].position.y, 40.0 + 14.0 * 235.0 / 60.0, 0.5, "14 m/s")
	await _ticks(10)
	check_eq(_session.projectiles.size(), 0, "4 s of life")
	_teardown()


func test_the_burst_hurts_thirty() -> void:
	await _setup()
	for i: int in 6:
		_give(Debris.Kind.CAR)
	await _ticks(125)
	check_eq(_session.health.current, 70.0)
	check_eq(_session.hurt_cause, GameSession.HurtCause.OVERLOAD)
	check_eq(_vortex.model.load_mass(), 0.0)
	_teardown()


func test_a_drone_keeps_its_distance_and_warns_before_firing() -> void:
	await _setup()
	# A blow slows time down for an instant, and here the ticks are counted.
	_session.is_harmless = true
	var drone: Drone = _session.spawn_drone(Vector3(3, 12, -24))
	var charged: Array[int] = []
	var fired: Array[int] = []
	drone.charging_started.connect(func(_enemy: Enemy, _seconds: float) -> void: charged.append(Engine.get_physics_frames()))
	drone.fired.connect(func(_from: Vector3, _to: Vector3) -> void: fired.append(Engine.get_physics_frames()))
	await _ticks(240)
	for i: int in 24:
		await _ticks(20)
		var distance: float = Vector2(drone.position.x, drone.position.z).length()
		check(distance > 9.5 and distance < 16.5, "at %.1f m" % distance)
		check_near(drone.position.y, Drone.HOVER_HEIGHT, 0.4)
		check(drone.velocity.length() <= Drone.SPEED + 0.1, "speed %.1f" % drone.velocity.length())
	check(fired.size() >= 3, "it shoots: %d times" % fired.size())
	if fired.size() >= 2 and charged.size() >= 2:
		check_eq(fired[1] - fired[0], roundi((Drone.FIRE_INTERVAL - Drone.HASTE_SECONDS) * 60.0),
				"sooner when nothing protects the player")
		check_eq(fired[1] - charged[1], roundi(Drone.WARNING_SECONDS * 60.0), "it warns")
	# As if they had something in orbit.
	drone.vortex = null
	await _until_shot(fired)
	await _until_shot(fired)
	check_eq(fired[-1] - fired[-2], roundi(Drone.FIRE_INTERVAL * 60.0), "at its own pace otherwise")
	_teardown()


func _until_shot(fired: Array[int]) -> void:
	var before: int = fired.size()
	for i: int in 400:
		if fired.size() > before:
			return
		await tree.physics_frame


func test_dying_ends_the_game_once() -> void:
	await _setup()
	_session.score.register_kill(100)
	_session.health.current = 10.0
	_shoot_player()
	_shoot_player()
	await _ticks(80)
	check_eq(_endings, [Vector2i(100, 100)] as Array[Vector2i])
	check(_session.is_over, "over")
	check(_session.is_new_record, "the first record")
	check((_main.get_node("UI/GameOver") as Control).visible, "shows its screen")
	_session.spawn_drone(Vector3(0, 3, -12))
	_vortex.overloaded.emit(Vector3.ZERO)
	_session.toggle_pause()
	check_eq(_endings.size(), 1)
	check(not tree.paused, "nothing to pause")
	_teardown()


func test_restart_leaves_everything_as_new() -> void:
	await _setup()
	_session.set_physics_process(true)
	_give(Debris.Kind.CAR)
	_session.spawn_drone(Vector3(0, 3, -12))
	_session.score.register_kill(100)
	_player.teleport(Vector3(9, 0, 9))
	await _ticks(400)
	_shoot_player()
	_session.health.current = 0.0
	Engine.time_scale = 0.2
	tree.paused = true
	var started: int = Time.get_ticks_msec()
	_session.restart()
	check(Time.get_ticks_msec() - started < 100, "at once")
	check_eq(_session.enemies.size() + _session.projectiles.size(), 0)
	check(not tree.paused, "running")
	check_eq(Engine.time_scale, 1.0)
	check_eq(_session.score.score, 0)
	check_eq(_session.score.combo, 0)
	check_eq(_session.director.wave, 1)
	check_eq(_session.health.current, 100.0)
	check_eq(_vortex.model.item_ids().size(), 0)
	check_eq(_player.position, Vector3.ZERO)
	check_eq(_waves.back(), 1, "announces the first wave")
	_session.set_physics_process(false)
	await _ticks(1)
	check_eq(_session.get_child_count(), GameSession.SHOTS + GameSession.ZONES, "no enemies left in the tree")
	_teardown()


func test_the_record_survives_a_broken_file() -> void:
	var broken: Array[String] = ["", "garbage \u0001[[[", "[record]\nscore=\"many\"", "[record]\nscore=-5",
			"[record]\nscore=nan", "[record]\nscore=9223372036854775807", "[other]\nscore=7"]
	for text: String in broken:
		var file: FileAccess = FileAccess.open(RECORD_PATH, FileAccess.WRITE)
		file.store_string(text)
		file.close()
		# The engine reports the syntax errors, which are expected here.
		Engine.print_error_messages = false
		var session: GameSession = GameSession.new()
		session.record_path = RECORD_PATH
		session.load_record()
		Engine.print_error_messages = true
		check_eq(session.best, 0, "with <%s>" % text)
		session.free()
	await _setup()
	_session.score.register_kill(100)
	_session.set_paused(true)
	check_eq(_session.best, 100, "saved on pausing, in case the game is closed there")
	var next: GameSession = GameSession.new()
	next.record_path = RECORD_PATH
	next.load_record()
	check_eq(next.best, 100)
	next.free()
	_teardown()


## A thumb may still be on the screen, so no menu may depend on the first finger.
func test_menus_work_with_a_second_finger() -> void:
	await _setup()
	_finger(0, Vector2(200, 500), true)
	_session.toggle_pause()
	check(tree.paused, "paused")
	var menu: Menu = _main.get_node("UI/PauseMenu")
	check(menu.visible, "with its menu")
	await _ticks(1)
	await _tap(1, menu.buttons[0])
	check(tree.paused, "ignores taps while it opens")
	await _ticks(30)
	await _tap(1, menu.buttons[0])
	check(not tree.paused, "Continuar resumes")
	check(not menu.visible, "and closes the menu")
	_finger(0, Vector2(200, 500), false)
	_teardown()


func test_game_over_can_be_restarted_with_the_keyboard() -> void:
	await _setup()
	_session.health.current = 10.0
	_shoot_player()
	await _until(func() -> bool: return _session.is_over, 80)
	await _ticks(30)
	_action(&"ui_accept", true)
	await _ticks(1)
	_action(&"ui_accept", false)
	await _ticks(2)
	check(not _session.is_over, "started again")
	check(not (_main.get_node("UI/GameOver") as Control).visible, "closed")
	var has_gamepad: bool = InputMap.action_get_events(&"ui_accept").any(
			func(event: InputEvent) -> bool: return event is InputEventJoypadButton)
	check(has_gamepad, "a gamepad can accept")
	_teardown()


func test_hud_and_menus_stay_inside_the_safe_area() -> void:
	await _setup()
	var safe: Rect2 = Rect2(90, 20, 1100, 670)
	for path: String in ["UI/Hud", "UI/PauseMenu", "UI/GameOver"] as Array[String]:
		var screen: Control = _main.get_node(path)
		screen.show()
		var area: SafeArea = screen.find_children("*", "SafeArea", true, false)[0]
		area.apply(safe)
		await tree.process_frame
		await tree.process_frame
		var found: int = 0
		for node: Node in area.find_children("*", "Control", true, false):
			var control: Control = node as Control
			if control is Label or control is Button:
				found += 1
				check(safe.grow(0.5).encloses(control.get_global_rect()),
						"%s: %s at %s" % [path, control, control.get_global_rect()])
		check(found >= 3, "%s has texts" % path)
	_teardown()


func test_a_reopened_menu_waits_again() -> void:
	await _setup()
	var menu: Menu = _main.get_node("UI/PauseMenu")
	_session.set_paused(true)
	await _ticks(15)
	_session.set_paused(false)
	_session.set_paused(true)
	await _ticks(6)
	check(menu.buttons[0].disabled, "the first opening does not unlock the second")
	await _ticks(15)
	check(not menu.buttons[0].disabled, "0.3 s later")
	_teardown()


func test_android_back() -> void:
	await _setup()
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(tree.paused, "pauses")
	_main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(tree.paused, "losing the focus never resumes")
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not tree.paused, "and resumes")
	_session.health.current = 10.0
	_shoot_player()
	await _until(func() -> bool: return _session.is_over, 80)
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(_session.is_over and not tree.paused, "nothing on the final screen")
	_teardown()


func test_closing_the_window_saves_the_record() -> void:
	await _setup()
	_session.score.register_kill(100)
	_main.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	_session.load_record()
	check_eq(_session.best, 100)
	_teardown()


func test_the_texts_over_the_room_have_a_backing() -> void:
	await _setup()
	var hud: Hud = _main.get_node("UI/Hud")
	var notice: PanelContainer = hud.get("_notice")
	hud.announce("")
	await _ticks(2)
	check(not notice.visible, "nothing to say, no box")
	hud.announce("Una", "pista")
	await _ticks(2)
	check(notice.visible, "a box with the banner")
	for text: String in ["_banner", "_hint"] as Array[String]:
		var label: Label = hud.get(text)
		check(notice.get_global_rect().encloses(label.get_global_rect()), "%s inside" % text)
	for text: String in ["_overload", "_gain"] as Array[String]:
		check((hud.get(text) as Label).get_theme_stylebox(&"normal") is StyleBoxFlat, text)
	_teardown()


func test_hud_marks_do_not_overlap() -> void:
	await _setup()
	var hud: Hud = _main.get_node("UI/Hud")
	var touch: TouchInput = TouchInput.new()
	hud.use_touch(touch)
	# The narrowest landscape; without a window the canvas is square.
	hud.size = Vector2(1280, 720)
	var center: Vector2 = hud.size / 2.0
	for inset: float in [0.0, 90.0, 140.0] as Array[float]:
		touch.set_area(hud.size, Rect2(inset, 0, hud.size.x - inset * 2.0, hud.size.y))
		var ring: float = hud.arrow_radius()
		check(ring >= 150.0, "still outside the hurt arc")
		var reach: float = ring + Hud.ARROW_REACH
		check(center.distance_to(touch.launch_center) - TouchInput.LAUNCH_RADIUS >= reach, "LANZAR, inset %s" % inset)
		check(center.distance_to(touch.absorb_center) - TouchInput.ABSORB_RADIUS >= reach, "ABSORBER, inset %s" % inset)
	await tree.process_frame
	var hint: Label = hud.get("_hint")
	check(not hint.text.is_empty(), "the hint of the first wave")
	check(hint.get_global_rect().end.y <= center.y - Hud.HURT_RADIUS - Hud.HURT_WIDTH / 2.0,
			"the hurt arc stays below %s" % hint.get_global_rect())
	touch.free()
	_teardown()


func test_the_health_label_is_not_restyled_every_frame() -> void:
	await _setup()
	var changes: Array[int] = [0]
	var label: Label = _main.get_node("UI/Hud").get("_health")
	label.theme_changed.connect(func() -> void: changes[0] += 1)
	await _ticks(10)
	check_eq(changes[0], 0, "healthy")
	_session.health.current = 30.0
	await _ticks(10)
	check_eq(changes[0], 1, "low")
	_session.restart()
	await _ticks(10)
	check_eq(changes[0], 2, "healthy again")
	_teardown()


func test_the_bot_plays_and_kills() -> void:
	await _setup(-1)
	var bot: BotInput = BotInput.new()
	bot.player = _player
	bot.vortex = _vortex
	_main.set("_input_source", bot)
	_main.add_child(bot)
	_session.set_physics_process(true)
	await _ticks(1200)
	check(_kills.size() >= 1, "killed %d in 20 s" % _kills.size())
	print("      bot: %d kills, %d hits taken, health %d" % [_kills.size(), _hurts.size(), roundi(_session.health.current)])
	_teardown()


## The whole game, without debris and without waves unless the test asks for them.
func _setup(debris: int = 0) -> void:
	DirAccess.remove_absolute(RECORD_PATH)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_session = _main.get_node("World/GameSession")
	_player = _main.get_node("World/Player")
	_vortex = _main.get_node("World/Vortex")
	_spawner = _main.get_node("World/DebrisSpawner")
	_session.record_path = RECORD_PATH
	if debris >= 0:
		_spawner.max_count = debris
	_session.enemy_killed.connect(func(at: Vector3, gained: int, last: bool) -> void:
		_kills.append({"at": at, "gained": gained, "last": last}))
	_session.player_hurt.connect(func(amount: float) -> void: _hurts.append(amount))
	_session.wave_started.connect(func(n: int) -> void: _waves.append(n))
	_session.game_over.connect(func(score: int, best: int) -> void: _endings.append(Vector2i(score, best)))
	tree.root.add_child(_main)
	_session.set_physics_process(false)
	if debris >= 0:
		_spawner.set_physics_process(false)
	await _until(func() -> bool: return _main.get("is_loaded"), 60)
	Arena.enter(_session)
	_main.call("start_endless")
	if debris >= 0:
		_spawner.max_count = 80
	await _ticks(3)


func _teardown() -> void:
	tree.paused = false
	_main.free()
	DirAccess.remove_absolute(RECORD_PATH)


func _give(kind: Debris.Kind) -> Debris:
	var piece: Debris = Debris.create(kind)
	piece.position = _player.vortex_center() + Vector3(0, 0, -2)
	_spawner.add_child(piece)
	_vortex.call("_capture", piece)
	return piece


func _scrap() -> Array[Debris]:
	return Debris.active.filter(func(piece: Debris) -> bool: return piece.kind == Debris.Kind.SCRAP)


func _shoot_player() -> void:
	_session.fire(_player.vortex_center() + Vector3(0, 0, -10), Vector3.BACK)


func _until(condition: Callable, max_ticks: int) -> void:
	for i: int in max_ticks:
		if condition.call():
			return
		await tree.physics_frame


func _ticks(count: int) -> void:
	for i: int in count:
		await tree.physics_frame
	await tree.process_frame


## Touches as they arrive on a phone, mouse emulation included.
func _tap(index: int, control: Control) -> void:
	var at: Vector2 = control.get_global_rect().get_center()
	_finger(index, at, true)
	await tree.process_frame
	_finger(index, at, false)
	await tree.process_frame


func _finger(index: int, at: Vector2, pressed: bool) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = tree.root.get_final_transform() * at
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _action(action: StringName, pressed: bool) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

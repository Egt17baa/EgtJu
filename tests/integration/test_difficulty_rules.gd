extends TestCase
## What each level of difficulty changes in a fight, and when it is read.

const LEVELS: Array[int] = [0, 1, 2, 3, 4]
const RECORD_PATH: String = "user://test_difficulty_%d.cfg"
const STEP: Dictionary = {"id": &"one", "waves": [{"drones": 1}], "warning": 1.0, "barks": []}
const CENTER: Vector2 = Vector2(500, 400)

var _main: Node
var _session: GameSession
var _player: Player
var _vortex: Vortex
var _campaign: CampaignDirector
var _settings: SettingsData


func test_only_what_enemies_do_hurts_more_or_less() -> void:
	await _setup()
	var hurts: Array[float] = []
	_session.player_hurt.connect(func(amount: float) -> void: hurts.append(amount))
	for level: int in LEVELS:
		_begin(level)
		hurts.clear()
		for cause: Array in [[10.0, GameSession.HurtCause.SHOT], [8.0, GameSession.HurtCause.STRIKE], [30.0, GameSession.HurtCause.OVERLOAD]]:
			_session.health = HealthModel.new()
			_session.call("_hurt", cause[0], cause[1], Vector3.ZERO)
			check_near(100.0 - _session.health.current, hurts.back(), 0.001, "it says the truth")
		_session.graze(5.0, 1.0, Vector3.ZERO)
		var factor: float = Difficulty.DAMAGE[level]
		check_eq(hurts, [10.0 * factor, 8.0 * factor, 30.0, 5.0] as Array[float], Difficulty.NAMES[level])
	_teardown()


func test_enemies_and_the_boss_last_more_or_less() -> void:
	await _setup()
	var full: Dictionary[StringName, float] = {&"drone": 40.0, &"walker": 75.0, &"guardian": 1650.0}
	for level: int in LEVELS:
		_begin(level)
		# As the story does: it is there before its fight.
		_session.stage_guardian(&"standing")
		for kind: StringName in full:
			var enemy: Enemy = _session.spawn_enemy(kind)
			check_near(enemy.health, full[kind] * Difficulty.HEALTH[level], 0.001, "%s in %s" % [kind, Difficulty.NAMES[level]])
			check_eq(enemy.max_health, enemy.health)
		_session.clear_enemies()
		await _ticks(2)
	_teardown()


## Also the time that there is to leave each red circle.
func test_every_attack_warns_as_its_level_says() -> void:
	await _setup()
	for level: int in LEVELS:
		for warning: float in [1.0, 1.25, 2.5] as Array[float]:
			_begin(level)
			var difficulty: Difficulty = Difficulty.new(level)
			var boss: Guardian = _session.spawn_enemy(&"guardian", Vector3.INF, warning)
			var walker: Walker = _session.spawn_enemy(&"walker", Vector3(5, 1.15, 5), warning)
			var drone: Drone = _session.spawn_enemy(&"drone", Vector3(-5, 3, 5), warning)
			var told: Array[float] = []
			var circles: Array[float] = []
			for enemy: Enemy in [boss, walker, drone] as Array[Enemy]:
				enemy.set_physics_process(false)
				enemy.sees_player = true
				enemy.charging_started.connect(func(_one: Enemy, seconds: float) -> void: told.append(seconds))
				enemy.strike_aimed.connect(func(_at: Vector3, _radius: float, seconds: float, _damage: float) -> void: circles.append(seconds))
			for attack: Guardian.Attack in Guardian.Attack.values() as Array[Guardian.Attack]:
				boss.call("_stop_charging")
				boss.call("_begin", attack)
				check_near(boss.call("_warning_seconds"), told.back(), 0.0001)
			boss.call("_stop_charging")
			boss.call("_enter", Guardian.State.ATTACKING)
			boss.call("_aim_strikes")
			walker.call("_enter", Walker.State.AIMING)
			walker.call("_lob")
			drone.set("_reload", 9.0)
			drone.set("_asked_at", -2)
			drone.call("_update_gun", 0.0)
			var note: String = "%s x%.2f" % [difficulty.title(), warning]
			var usual: Array[float] = [1.0, 0.7, 1.5, 1.1, 0.95, 0.7]
			check_eq(told.size(), usual.size(), note)
			for i: int in told.size():
				check_near(told[i], _expected(usual[i] * warning, difficulty, 1.35 if i == 3 else 0.5), 0.0001, "%s, attack %d" % [note, i])
				check(told[i] >= 0.5, "never less than half a second")
			# The stomp, the one of the floor and the ones of the walker.
			for i: int in circles.size():
				check_near(circles[i], _expected(1.1 * warning, difficulty, 1.35 if i == 0 else 0.9), 0.0001, "%s, circle %d" % [note, i])
			check(circles.size() >= 3, "%s: %s" % [note, circles])
			_session.clear_enemies()
			await _ticks(2)
	_teardown()


func test_it_rests_as_its_level_says() -> void:
	await _setup()
	var waits: Dictionary[StringName, Array] = {&"guardian": [], &"drone": [], &"walker": []}
	for level: int in LEVELS:
		for kind: StringName in waits:
			_begin(level)
			_vortex.model.try_absorb(1, 5.0)
			_player.teleport(Vector3(0, 0, 24))
			var enemy: Enemy = _session.spawn_enemy(kind, Vector3(0, 1.15 if kind == &"walker" else 3.0, 8))
			enemy.set_physics_process(false)
			enemy.sees_player = true
			if enemy is Walker:
				# It has nowhere to go.
				enemy.ground = null
				enemy.set("_has_shot", true)
				enemy.call("_enter", Walker.State.WALKING)
			var ticks: int = 0
			while not enemy.is_charging() and ticks < 600:
				enemy.sees_player = true
				if enemy is Drone:
					if ticks == 0:
						enemy.set("_reload", 0.0)
					enemy.call("_update_gun", 1.0 / 60.0)
				elif enemy is Guardian:
					enemy.set("_state_time", (enemy.get("_state_time") as float) + 1.0 / 60.0)
					enemy.call("_rest", 1.0 / 60.0)
				else:
					enemy.call("_walk", 1.0 / 60.0)
				await tree.physics_frame
				ticks += 1
			waits[kind].append(ticks / 60.0)
			_session.clear_enemies()
			_vortex.release_all()
			await _ticks(2)
	for level: int in LEVELS:
		check_near(waits[&"guardian"][level], 2.0 * Difficulty.REST[level], 0.04, "guardian")
		check_near(waits[&"drone"][level], 1.9 * Difficulty.REST[level], 0.04, "drone")
		check_near(waits[&"walker"][level], 0.7 * Difficulty.REST[level], 0.04, "walker")
	_teardown()


func test_how_many_robots_aim_at_once() -> void:
	await _setup()
	for level: int in LEVELS:
		_begin(level)
		_session.is_harmless = true
		for i: int in 5:
			_session.spawn_enemy(&"walker", Vector3(-12 + i * 6, 1.2, -8), 2.0)
		var most: int = 0
		for tick: int in 1500:
			await tree.physics_frame
			most = maxi(most, _session.enemies.filter(func(one: Enemy) -> bool: return one.is_charging()).size())
		check_eq(most, Difficulty.AIMING[level], Difficulty.NAMES[level])
		_session.clear_enemies()
		await _ticks(2)
	_teardown()


## With the glove full, a third of a second to notice and a single finger.
func test_a_finger_gets_out_of_every_circle() -> void:
	for level: int in [Difficulty.Level.MEDIUM, Difficulty.Level.MEDIUM_HARD, Difficulty.Level.HARD] as Array[int]:
		var difficulty: Difficulty = Difficulty.new(level)
		# From the middle of the largest one; and from as close as the guardian lets them be.
		for circle: Array in [[2.4, difficulty.warned(1.1, Difficulty.LEAST_ESCAPE)],
				[Guardian.STOMP_RADIUS - 3.0, difficulty.warned(1.1 * 1.25, Difficulty.LEAST_RETREAT)]]:
			await _setup(SettingsData.Hands.LEFT)
			var kind: Debris.Kind = Debris.Kind.CARGO
			while _vortex.model.load_mass() + Debris.MASSES[kind] <= _vortex.model.capacity:
				_give(kind)
			_finger(CENTER, true)
			await _ticks(18)
			for i: int in range(1, 8):
				_drag(CENTER + Vector2(0, 16 * i))
				await tree.physics_frame
			var ticks: int = 25
			while Vector2(_player.global_position.x, _player.global_position.z).length() <= (circle[0] as float) and ticks < 200:
				await tree.physics_frame
				ticks += 1
			check(ticks / 60.0 <= (circle[1] as float), "%s, %.1f m: %.2f s of %.2f" % [difficulty.title(), circle[0], ticks / 60.0, circle[1]])
			_finger(CENTER, false)
			_teardown()


func test_a_fight_of_the_story_keeps_the_level_with_which_it_began() -> void:
	await _setup()
	_session.is_endless = false
	Settings.data.difficulty = Difficulty.Level.EASY
	_campaign.combat.play(STEP)
	check_eq(_session.difficulty.level, Difficulty.Level.EASY)
	Settings.data.difficulty = Difficulty.Level.HARD
	Settings.apply()
	check_eq(_session.difficulty.level, Difficulty.Level.EASY, "until it is over")
	check_eq(_session.spawn_enemy(&"drone", Vector3(0, 3, -9)).difficulty.level, Difficulty.Level.EASY, "for whoever comes, too")
	_campaign.combat.stop()
	_session.restart()
	_campaign.combat.play(STEP)
	check_eq(_session.difficulty.level, Difficulty.Level.HARD, "another go")
	_campaign.combat.stop()
	_teardown()


func test_a_run_of_the_endless_mode_has_only_one_level() -> void:
	await _setup()
	_session.is_endless = true
	Settings.data.difficulty = Difficulty.Level.MEDIUM_HARD
	_session.restart()
	Settings.data.difficulty = Difficulty.Level.EASY
	Settings.apply()
	_session.set_physics_process(true)
	await _until(func() -> bool: return not _session.enemies.is_empty(), 200)
	check_eq(_session.enemies[0].difficulty.level, Difficulty.Level.MEDIUM_HARD)
	_session.restart()
	check_eq(_session.difficulty.level, Difficulty.Level.EASY, "the next one")
	_teardown()


func test_a_calm_sentinel_is_the_same_in_all() -> void:
	await _setup()
	_begin(Difficulty.Level.HARD)
	check_eq(_session.create_calm(Vector3(0, 0, -8), true).health, Walker.HEALTH)
	_teardown()


func test_one_record_for_each_level() -> void:
	await _setup()
	_session.is_endless = true
	_write_record("[record]\n\nscore=500\n")
	_session.load_record()
	for level: int in LEVELS:
		check_eq(_session.record_of(level), 500 if level == Difficulty.Level.MEDIUM else 0, "the one of before was in Medio")
	for level: int in LEVELS:
		Settings.data.difficulty = level
		_session.restart()
		check_eq(_session.best, 500 if level == Difficulty.Level.MEDIUM else 0)
		_session.score.score = 100 + level
		_session.set_paused(true)
		_session.set_paused(false)
	var next: GameSession = GameSession.new()
	next.record_path = _session.record_path
	next.load_record()
	for level: int in LEVELS:
		check_eq(next.record_of(level), 500 if level == Difficulty.Level.MEDIUM else 100 + level, Difficulty.NAMES[level])
	# What 0.3.0 reads.
	var file: ConfigFile = ConfigFile.new()
	file.load(_session.record_path)
	check_eq(file.get_value("record", "score"), 500)
	next.free()
	_teardown()


func test_a_broken_record_of_a_level_does_not_spoil_the_others() -> void:
	await _setup()
	_write_record("[record]\n\nscore=500\nscore_0=-3\nscore_1=\"x\"\nscore_3=70\nscore_4=9223372036854775807\n")
	_session.load_record()
	check_eq(LEVELS.map(_session.record_of), [0, 0, 500, 70, 0])
	_teardown()


func _expected(usual: float, difficulty: Difficulty, least: float) -> float:
	return maxf(usual * Difficulty.WARNING[difficulty.level], minf(usual, least))


func _write_record(text: String) -> void:
	var file: FileAccess = FileAccess.open(_session.record_path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _begin(level: int) -> void:
	Settings.data.difficulty = level
	_session.take_difficulty()


func _give(kind: Debris.Kind) -> void:
	var piece: Debris = Debris.create(kind)
	piece.position = _player.vortex_center() + Vector3(0, 0, -2)
	_session.spawner.add_child(piece)
	_vortex.call("_capture", piece)


func _finger(at: Vector2, pressed: bool) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.position = tree.root.get_final_transform() * at
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _drag(to: Vector2) -> void:
	var event: InputEventScreenDrag = InputEventScreenDrag.new()
	event.position = tree.root.get_final_transform() * to
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## In an open room without debris, and nobody comes by themselves.
func _setup(hands: int = SettingsData.Hands.BOTH) -> void:
	_settings = Settings.data
	Settings.data = SettingsData.new()
	Settings.data.hands = hands
	Settings.data.hands_asked = true
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("uses_touch", hands != SettingsData.Hands.BOTH)
	_main.set("campaign_path", RECORD_PATH.replace("%d", "%d_story") % OS.get_process_id())
	_session = _main.get_node("World/GameSession")
	_session.record_path = RECORD_PATH % OS.get_process_id()
	_player = _main.get_node("World/Player")
	_vortex = _main.get_node("World/Vortex")
	_campaign = _main.get("campaign")
	tree.root.add_child(_main)
	await _until(func() -> bool: return _main.get("is_loaded"), 60)
	_main.call("start_endless")
	Arena.enter(_session)
	_session.set_physics_process(false)
	_session.spawner.set_physics_process(false)
	for piece: Debris in Debris.active.duplicate() as Array[Debris]:
		piece.free()
	_player.teleport(Vector3.ZERO)
	_player.look_yaw = 0.0
	await _ticks(3)


func _teardown() -> void:
	tree.paused = false
	var paths: Array[String] = [_session.record_path, _main.get("campaign_path")]
	_main.free()
	Engine.time_scale = 1.0
	Settings.data = _settings
	Settings.apply()
	Settings.set_process(false)
	for path: String in paths:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _until(condition: Callable, most: int) -> void:
	for i: int in most:
		if condition.call():
			return
		await tree.physics_frame
	check(false, "it never happened")


func _ticks(count: int) -> void:
	for i: int in count:
		await tree.physics_frame
	await tree.process_frame

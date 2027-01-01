extends TestCase
## What each level of difficulty changes in a fight, when it is read and where it is chosen.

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
			_player.velocity = Vector3(6, 0, 0)
			walker.call("_lob")
			_player.velocity = Vector3.ZERO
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
				check_near(circles[i], _expected(1.1 * warning, difficulty, [1.35, 0.9, 1.1, 1.1][i]), 0.0001, "%s, circle %d" % [note, i])
			# Where they are, and where they are going, unless it goes easy on them.
			check_eq(circles.size(), 4 if warning < Walker.DOUBLE_LOB_WARNING else 3, note)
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


## In Fácil they all wait for one another, whatever they are, and nobody waits for ever.
func test_everyone_gets_their_turn() -> void:
	await _setup()
	_begin(Difficulty.Level.EASY)
	_session.is_harmless = true
	var turns: Dictionary[Enemy, int] = {}
	for i: int in 5:
		var enemy: Enemy = _session.spawn_enemy(&"walker" if i < 2 else &"drone", Vector3(-8 + i * 4, 1.2 if i < 2 else 3.0, -8), 1.0)
		turns[enemy] = 0
		enemy.charging_started.connect(func(one: Enemy, _seconds: float) -> void: turns[one] += 1)
	var most: int = 0
	for tick: int in 3600:
		await tree.physics_frame
		most = maxi(most, _session.enemies.filter(func(one: Enemy) -> bool: return one.is_charging()).size())
	check_eq(most, 1, "one at a time")
	var counts: Array = turns.values()
	check((counts.min() as int) >= 4 and (counts.min() as int) * 4 >= (counts.max() as int), "a minute: %s" % [counts])
	# A walker that waits for another one keeps its place.
	_session.clear_enemies()
	await _ticks(2)
	var walkers: Array[Walker] = []
	for i: int in 2:
		var walker: Walker = _session.spawn_enemy(&"walker", Vector3(-4 + i * 8, 1.15, -8), 1.0)
		walker.set_physics_process(false)
		walker.ground = null
		walkers.append(walker)
	walkers[0].call("_start_charging", 9.0)
	walkers[1].call("_enter", Walker.State.WALKING)
	walkers[1].set("_walk_time", 60.0)
	for i: int in 30:
		walkers[1].sees_player = true
		walkers[1].call("_walk", 1.0 / 60.0)
		await tree.physics_frame
	check((walkers[1].get("_waited") as int) >= 25 and not walkers[1].is_charging(), "it waits in the queue: %d" % walkers[1].get("_waited"))
	_teardown()


## What it says is what it takes, until the shot leaves or the circle strikes.
func test_the_warning_is_the_real_time() -> void:
	await _setup()
	for level: int in [Difficulty.Level.EASY, Difficulty.Level.HARD] as Array[int]:
		for kind: StringName in [&"walker", &"drone"] as Array[StringName]:
			_begin(level)
			_session.is_harmless = true
			var enemy: Enemy = _session.spawn_enemy(kind, Vector3(0, 1.2 if kind == &"walker" else 3.0, -9), 1.0)
			var told: Array[float] = []
			var shot: Array[int] = []
			var start: Array[int] = []
			enemy.charging_started.connect(func(_one: Enemy, seconds: float) -> void:
				told.append(seconds)
				start.append(Engine.get_physics_frames()))
			enemy.fired.connect(func(_from: Vector3, _way: Vector3) -> void: shot.append(Engine.get_physics_frames()))
			await _until(func() -> bool: return not shot.is_empty(), 900)
			check_near((shot[0] - start.back()) / 60.0, told.back(), 0.035, "%s in %s" % [kind, Difficulty.NAMES[level]])
			_session.clear_enemies()
			await _ticks(2)
		var strikes: Array[int] = []
		for zone: StrikeZone in _session.get("_zones") as Array[StrikeZone]:
			zone.struck.connect(func(_one: StrikeZone) -> void: strikes.append(Engine.get_physics_frames()))
		var walker: Walker = _session.spawn_enemy(&"walker", Vector3(20, 1.2, 0), 1.0)
		walker.set_physics_process(false)
		_player.velocity = Vector3(6, 0, 0)
		var begun: int = Engine.get_physics_frames()
		walker.call("_lob")
		await _ticks(140)
		check_eq(strikes.size(), 2, "both")
		for tick: int in strikes:
			check_near((tick - begun) / 60.0, 1.1 * maxf(Difficulty.WARNING[level], 1.0), 0.035, "a circle in %s" % Difficulty.NAMES[level])
		_session.clear_enemies()
		_teardown()
		await _setup()
	_teardown()


func test_the_guardian_changes_at_the_same_parts_of_its_health() -> void:
	await _setup()
	for level: int in LEVELS:
		_begin(level)
		_session.dismiss_guardian()
		var boss: Guardian = _session.spawn_enemy(&"guardian")
		boss.set_physics_process(false)
		var parts: Array[float] = []
		boss.phase_changed.connect(func(_phase: int) -> void: parts.append(snappedf(boss.health / boss.max_health, 0.001)))
		for i: int in 1200:
			if boss.phase == 3:
				break
			boss.state = Guardian.State.RESTING
			boss.hit(97.0, _player.global_position, boss.global_position + Vector3(0, 9, 0))
		check_eq(parts, [0.8, 0.3] as Array[float], Difficulty.NAMES[level])
		_session.clear_enemies()
		await _ticks(2)
	_teardown()


## They run straight on with the glove full, and one falls on them and another one ahead.
func test_a_finger_gets_out_of_two_circles_at_once() -> void:
	for level: int in [Difficulty.Level.MEDIUM_HARD, Difficulty.Level.HARD] as Array[int]:
		for way: Vector2 in [Vector2(0, -112), Vector2(0, 112), Vector2(112, 0), Vector2(-112, 0)] as Array[Vector2]:
			await _setup(SettingsData.Hands.LEFT)
			while _vortex.model.load_mass() + Debris.MASSES[Debris.Kind.CARGO] <= _vortex.model.capacity:
				_give(Debris.Kind.CARGO)
			_begin(level)
			_session.is_harmless = false
			var hurts: Array[float] = []
			_session.player_hurt.connect(func(amount: float) -> void: hurts.append(amount))
			_finger(CENTER, true)
			for i: int in range(1, 8):
				_drag(CENTER + Vector2(0, -16 * i))
				await tree.physics_frame
			await _ticks(40)
			var walker: Walker = _session.spawn_enemy(&"walker", _player.global_position + Vector3(22, 1.15, -6), 1.0)
			walker.set_physics_process(false)
			var circles: Array[float] = []
			walker.strike_aimed.connect(func(_at: Vector3, _radius: float, seconds: float, _damage: float) -> void: circles.append(seconds))
			walker.call("_lob")
			await _ticks(20)
			for i: int in range(1, 6):
				_drag(CENTER + Vector2(0, -112).lerp(way, i / 5.0))
				await tree.physics_frame
			await _ticks(70)
			check(circles.size() == 2 and hurts.is_empty(), "%s towards %s: %s" % [Difficulty.NAMES[level], way, hurts])
			_finger(CENTER, false)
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
	_session.health = HealthModel.new()
	_session.is_harmless = false
	_session.call("_hurt", 10.0, GameSession.HurtCause.SHOT, Vector3.ZERO)
	check_near(_session.health.current, 96.0, 0.001, "and what it hurts")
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


# ---- The screens

func test_a_new_game_asks_and_a_saved_one_does_not() -> void:
	await _open()
	var menu: MainMenu = _main.get("menu")
	var question: DifficultyMenu = menu.get("_difficulty")
	for level: int in [Difficulty.Level.MEDIUM, Difficulty.Level.HARD, Difficulty.Level.EASY] as Array[int]:
		(menu.get("_new") as NeonButton).pressed.emit()
		if (menu.get("_confirm") as Menu).visible:
			(menu.get("_confirm") as ConfirmMenu).accepted.emit()
		check(question.visible and _main.get("mode") == 0, "it asks")
		check_eq(tree.root.gui_get_focus_owner(), question.buttons[Settings.data.difficulty], "the last one has the focus")
		question.buttons[level].pressed.emit()
		check_eq(Settings.data.difficulty, level)
		check(not question.visible and _main.get("mode") == 2, "and it begins")
		_main.call("go_to_menu")
		(menu.get("_continue") as NeonButton).pressed.emit()
		check(not question.visible and _main.get("mode") == 2, "it goes on without a question")
		_main.call("go_to_menu")
	(menu.get("_endless") as NeonButton).pressed.emit()
	check(question.visible, "also in the endless mode")
	check(question.opening_seconds >= 0.6, "the second tap on the answer before does not choose")
	_main.call("_go_back")
	check(menu.visible and not question.visible and _main.get("mode") == 0, "without an answer, back")
	check_eq(tree.root.gui_get_focus_owner(), menu.get("_endless"), "where they were")
	(menu.get("_endless") as NeonButton).pressed.emit()
	Settings.set_process(false)
	question.buttons[Difficulty.Level.MEDIUM_HARD].pressed.emit()
	check(Settings.is_processing(), "it is going to be saved")
	check_eq(_main.get("mode"), 1)
	check_eq(_session.difficulty.level, Difficulty.Level.MEDIUM_HARD)
	await _ticks(60)
	Settings.save_file()
	var file: ConfigFile = ConfigFile.new()
	file.load(Settings.path)
	check_eq(file.get_value("settings", "difficulty"), Difficulty.Level.MEDIUM_HARD, "it is saved")
	_session.score.score = 42
	_main.call("_pause")
	_main.call("go_to_menu")
	check_eq(Texts.of(((menu.get("_endless") as NeonButton).get("_note_label") as Label).text), "Récord en Medio difícil: 42", "of the game that was left")
	_teardown()


func test_the_menu_shows_the_record_of_the_last_level() -> void:
	await _open()
	var menu: MainMenu = _main.get("menu")
	_write_record("[record]\n\nscore=500\nscore_4=70\n")
	_session.load_record()
	var said: Callable = func() -> String: return Texts.of(((menu.get("_endless") as NeonButton).get("_note_label") as Label).text)
	for one: Array in [[Difficulty.Level.MEDIUM, "Récord en Medio: 500"], [Difficulty.Level.HARD, "Récord en Difícil: 70"],
			[Difficulty.Level.EASY, "Aguanta todo lo que puedas"]]:
		Settings.data.difficulty = one[0]
		Settings.apply()
		check_eq(said.call(), one[1])
	menu.describe("Capítulo 2: La huida", true, 0)
	Settings.data.difficulty = Difficulty.Level.MEDIUM_HARD
	Settings.apply()
	check_eq(Texts.of(((menu.get("_continue") as NeonButton).get("_note_label") as Label).text),
			"Capítulo 2: La huida · Medio difícil", "the story goes on with it, chosen here or not")
	menu.describe("", false, 0)
	Settings.apply()
	check_eq(said.call(), "Termina la historia para abrirlo", "still locked")
	check((menu.get("_endless") as NeonButton).is_locked(), "and it does not open")
	_teardown()


func test_it_is_fixed_during_a_run_of_the_endless_mode() -> void:
	await _open()
	var pause: PauseMenu = _main.get_node("UI/PauseMenu")
	var over: GameOver = _main.get_node("UI/GameOver")
	Settings.data.difficulty = Difficulty.Level.MEDIUM_EASY
	_main.call("start_endless")
	_main.call("_pause")
	pause.open_submenu(pause.settings_menu)
	await _ticks(30)
	var button: NeonButton = pause.settings_menu.difficulty_button
	check(button.is_locked() and button.disabled, "locked")
	check_eq(Texts.of((button.get("_note_label") as Label).text), "No cambia hasta que acabe la partida", "and why")
	check_eq(tree.root.gui_get_focus_owner(), pause.settings_menu.quality_button, "the focus goes to the next one")
	pause.settings_menu.go_back()
	_session.set_paused(false)
	_session.score.score = 7
	_session.is_harmless = false
	_session.call("_hurt", 900.0, GameSession.HurtCause.SHOT, Vector3.ZERO)
	check_eq(Texts.of((over.get("_best") as Label).text), "¡Nuevo récord en Medio fácil!")
	check(not (over.get("_easier") as NeonButton).visible, "it is only for the story")
	over.open_submenu(over.settings_menu)
	check(not over.settings_menu.difficulty_button.is_locked(), "it is over")
	over.settings_menu.difficulty_button.pressed.emit()
	check_eq(Settings.data.difficulty, Difficulty.Level.MEDIUM)
	_main.call("go_to_menu")
	_main.call("start_campaign")
	check(not SettingsMenu.is_level_fixed, "nor in the story")
	_teardown()


func test_the_settings_go_through_every_level() -> void:
	await _open()
	var settings: SettingsMenu = (_main.get("menu") as MainMenu).settings_menu
	settings.open()
	check_eq(tree.root.gui_get_focus_owner(), settings.quality_button, "one press too many does not change it")
	var shown: Array[String] = []
	for i: int in 6:
		shown.append(Texts.of((settings.get("_difficulty_text") as Label).text).to_upper())
		settings.difficulty_button.pressed.emit()
	check_eq(shown, ["MEDIO", "MEDIO DIFÍCIL", "DIFÍCIL", "FÁCIL", "MEDIO FÁCIL", "MEDIO"] as Array[String])
	check_eq(Texts.of((settings.difficulty_button.get("_note_label") as Label).text), "Desde el próximo combate o intento")
	_teardown()


func test_losing_the_same_fight_twice_offers_an_easier_one() -> void:
	await _open()
	var over: GameOver = _main.get_node("UI/GameOver")
	var easier: NeonButton = over.get("_easier")
	Settings.data.difficulty = Difficulty.Level.MEDIUM_EASY
	_main.call("start_campaign")
	await _go_to_fight(&"cargo_1")
	_lose()
	check(over.visible and not easier.visible, "not the first time")
	over.retry_pressed.emit()
	await _go_to_fight(&"cargo_2")
	_lose()
	check(not easier.visible, "nor the first time in another one")
	over.retry_pressed.emit()
	_lose()
	check(easier.visible, "the second time")
	check_eq(tree.root.gui_get_focus_owner(), over.get("_retry"), "never by default")
	check_eq(easier.get_index(), (over.get("_retry") as NeonButton).get_index() + 1, "it is the second one")
	check_eq(Texts.of((easier.get("_note_label") as Label).text), "Repites en Fácil")
	check_eq(Settings.data.difficulty, Difficulty.Level.MEDIUM_EASY, "nor by itself")
	await _ticks(30)
	easier.pressed.emit()
	check_eq(Settings.data.difficulty, Difficulty.Level.EASY)
	check(not over.visible and not _session.is_over and _campaign.model.current()["id"] == &"cargo_2", "the same fight")
	check_eq(_session.difficulty.level, Difficulty.Level.EASY, "at that level")
	for i: int in 2:
		_lose()
		check(not easier.visible, "there is nothing below")
		check_eq(Texts.of((over.get("_best") as Label).text), Texts.of(GameOver.FIGHT_TEXT), "nor a word about it")
		if i == 0:
			over.retry_pressed.emit()
	over.open_submenu(over.settings_menu)
	over.settings_menu.difficulty_button.pressed.emit()
	over.settings_menu.go_back()
	check(easier.visible and Texts.of((easier.get("_note_label") as Label).text) == "Repites en Fácil", "it knows of a change")
	over.open_submenu(over.settings_menu)
	for i: int in 4:
		over.settings_menu.difficulty_button.pressed.emit()
	over.settings_menu.go_back()
	check_eq(Texts.of((over.get("_best") as Label).text), Texts.of(GameOver.FIGHT_TEXT), "back in Fácil")
	_main.call("start_campaign")
	await _go_to_fight(&"cargo_2")
	_lose()
	check(not easier.visible, "a new game begins to count again")
	_teardown()


func test_it_counts_again_after_a_change_or_a_win() -> void:
	await _open()
	var over: GameOver = _main.get_node("UI/GameOver")
	var easier: NeonButton = over.get("_easier")
	check(not easier.visible, "from the start")
	Settings.data.difficulty = Difficulty.Level.HARD
	_main.call("start_campaign")
	await _go_to_fight(&"cargo_1")
	_lose()
	over.retry_pressed.emit()
	_lose()
	easier.pressed.emit()
	check_eq(Settings.data.difficulty, Difficulty.Level.MEDIUM_HARD, "only one")
	_lose()
	check(not easier.visible, "the first one at this level")
	Settings.data.difficulty = Difficulty.Level.MEDIUM
	over.retry_pressed.emit()
	_lose()
	check(not easier.visible, "changed in the settings")
	over.retry_pressed.emit()
	_campaign.combat.ended.emit()
	await _go_to_fight(&"cargo_1")
	_lose()
	check(not easier.visible, "it was won in between")
	over.retry_pressed.emit()
	_lose()
	check(easier.visible, "twice in a row")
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
	Settings.data.notice_read = true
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


func _lose() -> void:
	_session.is_harmless = false
	_session.health = HealthModel.new()
	_session.call("_hurt", 900.0, GameSession.HurtCause.SHOT, Vector3.ZERO)
	check(_session.is_over, "lost")


func _go_to_fight(id: StringName) -> void:
	var model: CampaignModel = _campaign.model
	model.restore({"step": id})
	_campaign.data.record(model, _campaign.upgrades)
	_campaign.retry()
	check_eq(_campaign.model.current()["id"], id)
	await _ticks(2)


## The whole game, in its main menu, with the endless mode open.
func _open() -> void:
	await _setup()
	_campaign.data.is_endless_unlocked = true
	_main.call("go_to_menu")

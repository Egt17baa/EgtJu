extends TestCase
## The upgrades of the endless mode, in the whole game.

const RECORD_PATH: String = "user://test_endless_upgrades_%d.cfg"
const SAFE: Rect2 = Rect2(90, 20, 1100, 670)

## Some tests need another one.
var _window: Vector2i = (Engine.get_main_loop() as SceneTree).root.size
var _main: Node
var _session: GameSession
var _player: Player
var _vortex: Vortex
var _endless: EndlessDirector
var _settings: SettingsData


func test_every_other_wave_gives_one_of_three() -> void:
	await _setup()
	await _clear(1)
	await _ticks(120)
	check(not _endless.menu.visible and not tree.paused, "not after the first one")
	await _clear(2)
	await _ticks(30)
	check(not _endless.menu.visible, "its end is seen first")
	await _until(func() -> bool: return _endless.menu.visible, 60)
	check_eq(_endless.menu.buttons.size(), 3)
	check(tree.paused and not _main.get_node("UI/PauseMenu").get("visible"), "everything waits, without the pause")
	check(not (_main.get_node("UI/Hud") as Hud).visible, "nor the controls")
	check(_endless.menu.buttons.all(func(card: NeonButton) -> bool: return card.disabled), "a tap of the fight does not choose")
	check(_endless.menu.opening_seconds >= 0.6, "for long enough")
	_session.score.register_kill(100)
	var combo: int = _session.score.combo
	var wave: int = _session.director.wave
	for i: int in 600:
		await tree.process_frame
	check(_endless.menu.visible and _session.director.wave == wave and _session.score.combo == combo, "for as long as it takes")
	var card: NeonButton = _endless.menu.buttons[1]
	var id: StringName = card.get_meta(&"upgrade")
	card.pressed.emit()
	check_eq(_endless.upgrades.level(id), 1)
	check(not _endless.menu.visible and not tree.paused and (_main.get_node("UI/Hud") as Hud).visible, "and it goes on")
	check(_session.enemies.is_empty(), "with some time left")
	await _until(func() -> bool: return _session.director.wave == 3, 200)
	_teardown()


func test_it_is_worth_what_it_says_until_the_run_is_over() -> void:
	await _setup()
	for id: StringName in [&"fast_legs", &"capacity", &"wide_magnet"] as Array[StringName]:
		_endless.call("_take", id)
	check_eq([_player.base_speed, _vortex.model.capacity, _vortex.pull_radius], [10.0, 125.0, 12.5])
	_main.call("retry")
	check_eq([_player.base_speed, _vortex.model.capacity, _vortex.pull_radius], [9.0, 100.0, 10.0], "another go")
	check_eq(_endless.upgrades.levels(), UpgradeModel.new().levels())
	_endless.call("_take", &"fast_legs")
	_main.call("start_campaign")
	check_eq(_player.base_speed, 9.0, "nothing of it goes to the story")
	_main.call("start_endless")
	check_eq(_endless.upgrades.levels(), UpgradeModel.new().levels(), "nor comes from another run")
	_teardown()


func test_the_story_keeps_its_own() -> void:
	await _setup()
	var campaign: CampaignDirector = _main.get("campaign")
	_main.call("start_campaign")
	campaign.model.restore({"step": &"cargo_2"})
	campaign.upgrades.take(&"fast_legs")
	campaign.data.record(campaign.model, campaign.upgrades)
	campaign.retry()
	check_eq(_player.base_speed, 10.0, "after a restart")
	_teardown()


func test_the_repair_is_after_each_wave() -> void:
	await _setup()
	_session.health.current = 20.0
	_endless.call("_take", &"repair")
	check_eq(_session.health.current, 55.0, "now")
	await _clear(1)
	check_eq(_session.health.current, 90.0, "after the first one, too")
	_teardown()


func test_with_everything_it_gives_health() -> void:
	await _setup()
	for id: StringName in UpgradeModel.IDS:
		for i: int in UpgradeModel.max_level(id):
			if id != &"repair" or i == 0:
				_endless.upgrades.take(id)
	_session.health.current = 10.0
	await _clear(4)
	await _until(func() -> bool: return _endless.menu.visible, 90)
	check_eq(_endless.menu.buttons.size(), 1, "only what is left")
	_endless.menu.buttons[0].pressed.emit()
	_session.health.current = 10.0
	_endless.call("_offer")
	check(not _endless.menu.visible and not tree.paused, "nothing to ask")
	check_eq(_session.health.current, 60.0)
	var hud: Hud = _main.get_node("UI/Hud")
	check_eq([Texts.of((hud.get("_banner") as Label).text), Texts.of((hud.get("_hint") as Label).text)], ["+50 de vida", "Ya tienes todas las mejoras"])
	_teardown()


func test_a_pause_on_top_of_the_question() -> void:
	await _setup()
	_offer_now()
	var pause: PauseMenu = _main.get_node("UI/PauseMenu")
	_main.call("_pause")
	check(pause.visible and not _endless.menu.visible, "the pause")
	_main.call("_go_back")
	check(not pause.visible and _endless.menu.visible and tree.paused, "back to the question")
	await _frames(2)
	check(tree.root.gui_get_focus_owner() in _endless.menu.buttons, "with the focus: %s, last %s" % [tree.root.gui_get_focus_owner(), _endless.menu.get("_last_focus")])
	_main.call("_pause")
	_main.call("retry")
	check(not pause.visible and not _endless.menu.visible and not tree.paused and not _session.is_held, "another go")
	_offer_now()
	_main.call("_pause")
	_main.call("go_to_menu")
	check(not _endless.menu.visible and not tree.paused, "to the menu")
	await _ticks(5)
	_main.call("start_endless")
	await _clear(2)
	await _ticks(10)
	_session.is_harmless = false
	_session.call("_hurt", 900.0, GameSession.HurtCause.SHOT, Vector3.ZERO)
	await _ticks(120)
	check(_session.is_over and not _endless.menu.visible, "nor once it is over")
	_teardown()


## Between the last enemy and the question: what the old run earned is not asked in the new one.
func test_another_go_forgets_the_question_that_was_coming() -> void:
	await _setup()
	await _clear(2)
	await _ticks(10)
	check(_endless.get("_offer_in") > 0.0 and not _endless.menu.visible, "it is about to ask")
	_main.call("retry")
	for i: int in 150:
		await tree.physics_frame
		if _endless.menu.visible or tree.paused:
			break
	check(not _endless.menu.visible and not tree.paused and not _session.is_held, "nobody asks")
	_teardown()


func test_the_pause_shows_the_ones_they_have() -> void:
	await _setup()
	var pause: PauseMenu = _main.get_node("UI/PauseMenu")
	var row: UpgradeRow = pause.get("_upgrades")
	_main.call("_pause")
	check(not row.visible, "none")
	_main.call("_go_back")
	for id: StringName in [&"blast", &"blast", &"repair"] as Array[StringName]:
		_endless.call("_take", id)
	_main.call("_pause")
	check(row.is_visible_in_tree() and row.get_child_count() == 2, "two")
	_main.call("_go_back")
	_teardown()


## The numbers and the rest of the cards, and the pause with all of them, on a phone with a notch.
func test_everything_fits() -> void:
	await _setup()
	tree.root.size = Vector2i(1280, 720)
	var menu: UpgradeMenu = _endless.menu
	for area: Node in menu.find_children("*", "SafeArea", true, false):
		(area as SafeArea).apply(SAFE)
	for level: int in 2:
		for from: int in [0, 3, 5] as Array[int]:
			var model: UpgradeModel = UpgradeModel.new()
			var offer: Array[StringName] = []
			for id: StringName in UpgradeModel.IDS.slice(from, from + 3):
				if level < UpgradeModel.max_level(id):
					offer.append(id)
					if level == 1:
						model.take(id)
			menu.present(offer, model, [], "endless.wave_cleared", {"wave": 2})
			await _frames(3)
			check(SAFE.grow(0.5).encloses(menu.column.get_global_rect()), "the menu: %s" % menu.column.get_global_rect())
			for card: NeonButton in menu.buttons:
				var id: StringName = card.get_meta(&"upgrade")
				var content: Control = card.get_child(card.get_child_count() - 1) as Control
				check(content.get_combined_minimum_size().y <= content.size.y + 0.5 and card.get_global_rect().encloses(content.get_global_rect()),
						"%s %d: %s in %s" % [id, level, content.get_combined_minimum_size(), content.size])
				var numbers: RichTextLabel = card.find_children("*", "RichTextLabel", true, false)[0]
				check_eq(numbers.get_parsed_text().replace("\u00a0", " "), UpgradeText.numbers(id, level, true))
				check(numbers.get_content_height() <= numbers.size.y + 0.5 and numbers.get_line_count() <= 2, "%s %d: two lines: %d, %d of %d" % [id, level, numbers.get_line_count(), numbers.get_content_height(), numbers.size.y])
	menu.close()
	var pause: PauseMenu = _main.get_node("UI/PauseMenu")
	for area: Node in pause.find_children("*", "SafeArea", true, false):
		(area as SafeArea).apply(SAFE)
	for id: StringName in UpgradeModel.IDS:
		for i: int in 2:
			_endless.upgrades.take(id)
	_main.call("_pause")
	await _frames(3)
	check(SAFE.grow(0.5).encloses(pause.panel.get_global_rect()), "the pause: %s" % pause.panel.get_global_rect())
	_teardown()


## With a real finger, and with each half of the keyboard.
func test_a_finger_or_half_a_keyboard_chooses() -> void:
	for how: Array in [[SettingsData.Hands.LEFT, true], [SettingsData.Hands.RIGHT, true],
			[SettingsData.Hands.LEFT, false, KEY_D, KEY_SPACE], [SettingsData.Hands.RIGHT, false, KEY_RIGHT, KEY_ENTER]]:
		await _setup(how[0], how[1])
		_offer_now()
		var second: NeonButton = _endless.menu.buttons[1]
		var id: StringName = second.get_meta(&"upgrade")
		for early: bool in [true, false] as Array[bool]:
			if not early:
				await _frames(60)
			if how[1]:
				for pressed: bool in [true, false] as Array[bool]:
					var event: InputEventScreenTouch = InputEventScreenTouch.new()
					event.position = tree.root.get_final_transform() * second.get_global_rect().get_center()
					event.pressed = pressed
					_send(event)
					await tree.process_frame
			else:
				for key: Key in ([how[3]] if early else [how[2], how[3]]) as Array[Key]:
					for pressed: bool in [true, false] as Array[bool]:
						var event: InputEventKey = InputEventKey.new()
						event.keycode = key
						event.physical_keycode = key
						event.pressed = pressed
						_send(event)
						await tree.process_frame
			check_eq(_endless.upgrades.level(id), 0 if early else 1, "%s, early %s" % [how, early])
		check(not tree.paused, "and it goes on")
		_teardown()


func _offer_now() -> void:
	_endless.call("_offer")
	check(_endless.menu.visible and tree.paused, "it asks")


## Nobody is left of that wave.
func _clear(wave: int) -> void:
	_session.director.wave = wave
	_session.director.set("_to_spawn", 0)
	_session.director.set("_break_time", 0.0)
	_session.clear_enemies()
	await _ticks(2)


func _setup(hands: int = SettingsData.Hands.BOTH, is_touch: bool = false) -> void:
	_settings = Settings.data
	Settings.data = SettingsData.new()
	Settings.data.hands = hands
	Settings.data.hands_asked = true
	Settings.data.notice_read = true
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("uses_touch", is_touch)
	_main.set("campaign_path", RECORD_PATH.replace("%d", "%d_story") % OS.get_process_id())
	_session = _main.get_node("World/GameSession")
	_session.record_path = RECORD_PATH % OS.get_process_id()
	_player = _main.get_node("World/Player")
	_vortex = _main.get_node("World/Vortex")
	_endless = _main.get("endless")
	tree.root.add_child(_main)
	await _until(func() -> bool: return _main.get("is_loaded"), 60)
	_main.call("start_endless")
	_session.is_harmless = true
	await _ticks(3)


func _teardown() -> void:
	tree.paused = false
	var paths: Array[String] = [_session.record_path, _main.get("campaign_path")]
	_main.free()
	tree.root.size = _window
	Engine.time_scale = 1.0
	Settings.data = _settings
	Settings.apply()
	Settings.set_process(false)
	for path: String in paths:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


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


func _frames(count: int) -> void:
	for i: int in count:
		await tree.process_frame

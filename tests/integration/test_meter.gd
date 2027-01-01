extends TestCase
## The meter in the game, and its menu.

const SETTINGS_PATH: String = "user://test_meter_settings.cfg"
const CAMPAIGN_PATH: String = "user://test_meter_campaign.cfg"
const RECORD_PATH: String = "user://test_meter_record.cfg"
const MEASURES_PATH: String = "user://test_meter.csv"


class RecordedMenu extends MeterMenu:
	var copied: PackedStringArray = []


	func _put(text: String) -> void:
		copied.append(text)


class RecordedMeter extends Meter:
	var watched: Array[bool] = []
	var _asked: int = 0


	func _watch_gpu(is_on: bool) -> void:
		watched.append(is_on)


	## One is slow and the next one is not.
	func _gpu() -> float:
		_asked += 1
		return 10.0 if _asked % 2 == 0 else 8.0


var _main: Node
var _session: GameSession
var _meter: Meter
var _settings_path: String
var _settings_data: SettingsData
var _measures_path: String


func test_it_is_off_until_they_want_it() -> void:
	await _setup()
	_main.call("start_endless")
	await _frames(20)
	check(not _meter.visible and not _meter.is_processing(), "it costs nothing")
	_turn(true)
	check(_meter.visible and _meter.is_processing(), "at once")
	_turn(false)
	check(not _meter.visible and not _meter.is_processing(), "and off again")
	check(not FileAccess.file_exists(MEASURES_PATH), "nothing written")
	_teardown()


## Left on the last time, it has nothing to change when the game opens.
func test_it_measures_the_graphics_from_the_start() -> void:
	await _setup()
	Settings.data.meter = true
	var meter: RecordedMeter = RecordedMeter.new()
	meter.session = _session
	meter.tell_mode = func() -> String: return "endless"
	tree.root.add_child(meter)
	check(meter.visible and meter.is_processing(), "on")
	check_eq(meter.watched, [true] as Array[bool])
	meter.set_process(false)
	for i: int in 60:
		meter.add(0.02)
	check(meter.text().ends_with(" · GPU 9 con esperas"), "the mean, and not the last one: %s" % meter.text())
	Settings.data.meter = false
	Settings.apply()
	Settings.apply()
	check_eq(meter.watched, [true, false] as Array[bool], "and it leaves them alone")
	meter.free()
	_teardown()


func test_what_it_shows_and_writes() -> void:
	await _setup()
	_main.call("start_endless")
	_turn(true)
	_meter.set_process(false)
	_spend(0.55, 0.02)
	_spend(1.0, 0.02)
	check(_meter.text().begins_with("50 fps · 1 %: 50 · 20 ms · física máx. "), _meter.text())
	check(not _meter.text().contains("GPU"), "without a screen nobody knows")
	var now: String = _meter.text()
	_spend(0.3, 0.1)
	check_eq(_meter.text(), now, "twice a second")
	_spend(0.3, 0.1)
	check(_meter.text().begins_with("%d fps · 1 %%: 10" % roundi(_meter.measures.fps(0.5))), _meter.text())
	check_eq(Measures.read(), "", "not yet")
	_spend(4.0, 0.02)
	var lines: PackedStringArray = Measures.read().split("\n", false)
	check_eq(lines.size(), 2, "the names and one line")
	var cells: PackedStringArray = lines[1].split(",")
	check_eq(cells.slice(1, 5), PackedStringArray(["endless", "reactor", str(_session.director.wave), str(Settings.data.quality)]))
	check_eq(cells[10].to_int(), _session.enemies.size(), "enemies")
	check_eq(cells[11].to_int(), Debris.active.size(), "debris")
	check_eq(cells[5].to_int(), Settings.data.frame_limit, "what they asked for")
	check_eq(cells[14], ProjectSettings.get_setting("application/config/version"))
	_spend(5.0, 0.02)
	check_eq(Measures.read().count("\n"), 3, "one every 5 s")
	_session.set_paused(true)
	_spend(6.2, 0.02)
	check(Measures.read().split("\n", false)[-1].contains(",pause,"), "a pause says so")
	_session.set_paused(false)
	_main.call("go_to_menu")
	_spend(6.2, 0.02)
	check(Measures.read().split("\n", false)[-1].contains(",menu,"), "and the menu")
	_teardown()


func test_another_place_begins_again() -> void:
	await _setup()
	_main.call("start_endless")
	_turn(true)
	_meter.set_process(false)
	_spend(4.8, 0.1)
	_session.go_to(&"hangar")
	_spend(4.8, 0.01)
	check_eq(Measures.read(), "", "half of each one is no measure")
	_spend(1.0, 0.01)
	check(Measures.read().contains(",endless,hangar,"), Measures.read())
	check_near(Measures.read().split("\n", false)[1].split(",")[8].to_float(), 100.0, 0.2, "nothing of the other one")
	_teardown()


## Not what one plays with, nor the health, with any hand.
func test_it_covers_nothing() -> void:
	for is_touch: bool in [true, false] as Array[bool]:
		for hands: int in SettingsData.Hands.values() as Array[int]:
			for is_swapped: bool in [false, true] as Array[bool]:
				await _setup(is_touch, hands, is_swapped)
				var old_size: Vector2i = tree.root.size
				tree.root.size = Vector2i(1280, 720)
				_main.call("start_endless")
				_turn(true)
				_meter.set_process(false)
				_spend(1.2, 0.02)
				await _frames(3)
				var name: String = "touch %s, hands %d, swapped %s" % [is_touch, hands, is_swapped]
				var hud: Hud = _main.get_node("UI/Hud")
				var line: Rect2 = (_meter.get("_label") as Label).get_global_rect()
				check(line.size.x > 100.0 and line.size.y < 40.0 and Rect2(0, 0, 1280, 720).encloses(line), "%s: %s" % [name, line])
				check((_meter.get("_label") as Label).mouse_filter == Control.MOUSE_FILTER_IGNORE, "a finger goes through")
				check(line.position.y > 600.0, "%s: far from the health" % name)
				check(_meter.get_index() > hud.get_index() and _meter.get_index() < (_main.get_node("UI/PauseMenu") as Node).get_index(),
						"over the game, under the menus")
				if is_touch and hands == SettingsData.Hands.BOTH:
					var touch: TouchInput = _main.get("_input_source")
					touch.set_area(Vector2(1280, 720), Rect2(0, 0, 1280, 720))
					for button: Array in [[touch.absorb_center, touch.absorb_radius], [touch.launch_center, touch.launch_radius]] as Array[Array]:
						var center: Vector2 = button[0]
						var radius: float = button[1]
						check(center.clamp(line.position, line.end).distance_to(center) > radius, "%s: over a button" % name)
				tree.root.size = old_size
				_teardown()


func test_the_menu() -> void:
	await _setup()
	var settings: SettingsMenu = (_main.get("menu") as MainMenu).settings_menu
	_main.get("menu").call("_open_settings")
	await _frames(30)
	settings.meter_button.pressed.emit()
	await _frames(30)
	var menu: MeterMenu = settings.meter_menu
	check(menu.visible and not settings.panel.visible, "in place of the settings")
	check(menu.meter_button.has_focus(), "ready for a gamepad")
	menu.meter_button.pressed.emit()
	check(Settings.data.meter and _meter.visible, "on")
	menu.meter_button.pressed.emit()
	check(not Settings.data.meter and not _meter.visible, "off")
	_main.call("_go_back")
	check(not menu.visible and settings.panel.visible, "back to the settings")
	await _frames(30)
	check(settings.meter_button.has_focus(), "where it was")
	_teardown()


func test_copying_and_erasing() -> void:
	await _setup()
	var menu: RecordedMenu = RecordedMenu.new()
	tree.root.add_child(menu)
	menu.open()
	menu.copy_button.pressed.emit()
	check_eq(menu.copied[-1], Texts.of("meter.nothing"))
	_main.call("start_endless")
	_turn(true)
	_meter.set_process(false)
	_spend(6.0, 0.02)
	menu.copy_button.pressed.emit()
	check(menu.copied[-1].contains("Sala del reactor: 50 fps, 1 % peor 50"), menu.copied[-1])
	check_eq((menu.get("_copy_text") as Label).text, "meter.copied")
	menu.erase_button.pressed.emit()
	check(not FileAccess.file_exists(MEASURES_PATH), "gone")
	check_eq([(menu.get("_copy_text") as Label).text, (menu.get("_erase_text") as Label).text], ["", "meter.erased"])
	menu.free()
	_teardown()


func test_the_menus_fit() -> void:
	for is_pc: bool in [true, false] as Array[bool]:
		for language: String in Texts.LANGUAGES:
			Settings.is_pc = is_pc
			await _setup()
			Settings.data.language = language
			Settings.apply()
			var old_size: Vector2i = tree.root.size
			tree.root.size = Vector2i(1280, 720)
			var safe: Rect2 = Rect2(90, 20, 1100, 670)
			var settings: SettingsMenu = (_main.get("menu") as MainMenu).settings_menu
			settings.show()
			for screen: Menu in [settings, settings.meter_menu, settings.screen_menu] as Array[Menu]:
				if screen != settings:
					settings.panel.hide()
					settings.meter_menu.hide()
				screen.show()
				(screen as OptionsMenu).call("_show_values")
				screen.area.apply(safe)
				await _frames(3)
				for node: Node in screen.panel.find_children("*", "Control", true, false):
					var control: Control = node as Control
					if control is Label or control is NeonButton:
						check(safe.grow(0.5).encloses(control.get_global_rect()), "%s, %s: %s" % [language, control, control.get_global_rect()])
			# The value too, which only comes when they press it.
			for button: NeonButton in [settings.meter_menu.copy_button, settings.meter_menu.erase_button] as Array[NeonButton]:
				button.pressed.emit()
				var width: float = 0.0
				for child: Node in button.get_children():
					width += (child as Label).get_minimum_size().x
				check(width + 12.0 <= button.size.x - NeonButton.SIDE * 2.0, "%.0f in %.0f" % [width, button.size.x])
			tree.root.size = old_size
			_teardown()
	Settings.is_pc = true


func _turn(is_on: bool) -> void:
	Settings.data.meter = is_on
	Settings.apply()


## As if so many seconds went by, with frames that take this long.
func _spend(seconds: float, frame: float) -> void:
	for i: int in roundi(seconds / frame):
		_meter.add(frame)


func _frames(count: int) -> void:
	for i: int in count:
		await tree.process_frame


func _setup(is_touch: bool = false, hands: int = SettingsData.Hands.BOTH, is_swapped: bool = false) -> void:
	_settings_path = Settings.path
	_settings_data = Settings.data
	_measures_path = Measures.path
	Measures.path = MEASURES_PATH
	Measures.erase()
	Settings.path = SETTINGS_PATH
	Settings.data = SettingsData.new()
	Settings.data.hands = hands
	Settings.data.hands_asked = true
	Settings.data.notice_read = true
	Settings.data.swap_sides = is_swapped
	Settings.data.button_scale = SettingsData.MAX_BUTTON_SCALE
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_session = _main.get_node("World/GameSession")
	_session.record_path = RECORD_PATH
	_main.set("campaign_path", CAMPAIGN_PATH)
	_main.set("uses_touch", is_touch)
	tree.root.add_child(_main)
	_meter = _main.get("meter")
	for i: int in 200:
		if _main.get("is_loaded"):
			break
		await tree.process_frame
	check(_main.get("is_loaded"), "loaded")


func _teardown() -> void:
	tree.paused = false
	_main.free()
	Measures.erase()
	Measures.path = _measures_path
	Settings.data = _settings_data
	Settings.apply()
	Settings.set_process(false)
	Settings.path = _settings_path
	DesktopInput.map_keys(_settings_data.hands)
	for path: String in [RECORD_PATH, SETTINGS_PATH, CAMPAIGN_PATH] as Array[String]:
		DirAccess.remove_absolute(path)

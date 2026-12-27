extends TestCase
## The screen of a computer and how hard it works, with the whole game. The engine keeps the limit of frames without a
## screen too, but at a fixed step it does not wait for it, so it slows no test down.

const RECORD_PATH: String = "user://test_screen_record.cfg"
const SETTINGS_PATH: String = "user://test_screen_settings.cfg"
const CAMPAIGN_PATH: String = "user://test_screen_campaign.cfg"


## Remembers what it asked of the window, which does not exist here.
class RecordedSettings extends "res://src/game/settings.gd":
	var modes: Array[Window.Mode] = []
	var now: Window.Mode = Window.MODE_MAXIMIZED
	## The filter of the shadows and the one of the glow.
	var smoothed: Array = []


	func _mode() -> Window.Mode:
		return now


	func _set_mode(mode: Window.Mode) -> void:
		modes.append(mode)
		now = mode


	func _smooth(shadows: RenderingServer.ShadowQuality, glow: bool) -> void:
		smoothed = [shadows, glow]


## Remembers what it did with the mouse.
class RecordedInput extends DesktopInput:
	var modes: Array[Input.MouseMode] = []


	func _set_mouse(mode: Input.MouseMode) -> void:
		modes.append(mode)


var _main: Node
var _session: GameSession
var _settings_path: String
var _settings_data: SettingsData


func test_less_when_nobody_looks() -> void:
	await _setup()
	check(not Settings.is_paced, "without a screen")
	check_eq(Engine.max_fps, 0, "a test, a bot and a tool go as fast as they can")
	Settings.is_paced = true
	check_eq(Engine.max_fps, _limit(30), "in the menu")
	_main.call("start_endless")
	check_eq(Engine.max_fps, _limit(60), "playing")
	_session.set_paused(true)
	check_eq(Engine.max_fps, _limit(30), "in the pause")
	Settings.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check_eq(Engine.max_fps, _limit(10), "with another window in front")
	Settings.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check_eq(Engine.max_fps, _limit(30), "back in the pause")
	_session.set_paused(false)
	check_eq(Engine.max_fps, _limit(60), "at once")
	(_main.get("endless") as EndlessDirector).call("_offer")
	check(tree.paused, "an upgrade to choose")
	check_eq(Engine.max_fps, _limit(30), "while they do")
	(_main.get("endless") as EndlessDirector).call("_on_chosen", &"repair")
	check_eq(Engine.max_fps, _limit(60), "and the fight goes on")
	for limit: int in [30, 120, 0] as Array[int]:
		Settings.data.frame_limit = limit
		Settings.apply()
		check_eq(Engine.max_fps, _limit(limit), "with a limit of %d" % limit)
	_main.call("go_to_menu")
	check_eq(Engine.max_fps, _limit(30), "in the menu again")
	_main.call("start_campaign")
	check_eq(Engine.max_fps, 0, "in the story, without a limit")
	_teardown()
	check_eq(Engine.max_fps, 0, "nothing is left")


## Another window comes in front in the middle of a fight, and the game stops as it always did.
func test_losing_the_focus_pauses_and_comes_back() -> void:
	await _setup()
	Settings.is_paced = true
	_main.call("start_endless")
	tree.root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(tree.paused, "nobody plays")
	check_eq(Engine.max_fps, _limit(10))
	tree.root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(tree.paused, "until they say so")
	check_eq(Engine.max_fps, _limit(30))
	_teardown()


## A phone that is not here.
class Phone extends PhoneScreen:
	var rate: float = 60.0
	var most: float = 120.0
	var obeys: bool = true
	var asked: Array[float] = []
	var remakes: int = 0


	func _read_rate() -> float:
		return rate


	func _read_peak() -> float:
		return most


	func _ask(wanted: float) -> void:
		asked.append(wanted)
		if obeys and wanted > 0.0:
			rate = wanted


	func _remake() -> void:
		remakes += 1


	func pass_seconds(seconds: float) -> void:
		for i: int in ceili(seconds * 10.0):
			add(0.1)


func test_a_phone_of_120() -> void:
	var phone: Phone = Phone.new()
	phone.want(60)
	phone.pass_seconds(5.0)
	check_eq([phone.limit, phone.asked, phone.remakes], [63, [] as Array[float], 0], "nothing to ask for 60")
	phone.want(30)
	check_eq(phone.limit, 30)
	phone.want(120)
	check_eq(phone.limit, 63, "not until the screen says so")
	phone.pass_seconds(0.2)
	check_eq([phone.limit, phone.remakes], [126, 1])
	phone.pass_seconds(2.0)
	check_eq(phone.asked, [120.0, 0.0] as Array[float], "then the pacing of the engine asks by itself")
	phone.want(60)
	check_eq(phone.limit, 60, "in the menu")
	phone.want(120)
	check_eq([phone.limit, phone.remakes, phone.asked.size()], [126, 1, 2], "and back without more")
	phone.rate = 60.0
	phone.wake()
	phone.pass_seconds(4.0)
	check_eq([phone.limit, phone.asked.size()], [126, 4], "it asks again after being away")


func test_a_phone_that_does_not_reach_120() -> void:
	var phone: Phone = Phone.new()
	phone.obeys = false
	phone.want(120)
	phone.pass_seconds(5.0)
	check_eq([phone.limit, phone.remakes, phone.asked], [63, 0, [120.0, 0.0] as Array[float]], "refused: it stays at 60")
	phone = Phone.new()
	phone.obeys = false
	phone.want(120)
	phone.want(60)
	check_eq(phone.asked, [120.0, 0.0] as Array[float], "it no longer wants it")
	phone = Phone.new()
	phone.most = 60.0
	phone.want(120)
	check_eq([phone.limit, phone.asked.size()], [63, 0], "an old screen is not even asked")
	phone = Phone.new()
	phone.most = 0.0
	check_eq(phone.peak(), 60, "nor one that does not say")
	# Without Android, nothing breaks.
	var none: PhoneScreen = PhoneScreen.new()
	none.want(120)
	none.add(10.0)
	check_eq(none.peak(), 60)


func test_the_frames_of_a_phone_in_the_settings() -> void:
	Settings.is_pc = false
	var before: PhoneScreen = Settings.phone
	var phone: Phone = Phone.new()
	Settings.phone = phone
	await _setup()
	Settings.is_paced = true
	Settings.data.frame_limit = 60
	var menu: SettingsMenu = (_main.get("menu") as MainMenu).settings_menu
	menu.open()
	var seen: Array[int] = []
	for i: int in 3:
		menu.frames_button.pressed.emit()
		seen.append(Settings.data.frame_limit)
	check_eq(seen, [120, 30, 60] as Array[int])
	Settings.data.frame_limit = 120
	Settings.apply()
	check(phone.asked.is_empty(), "no more than 60 in the menus")
	_main.call("start_endless")
	check_eq(phone.asked, [120.0] as Array[float], "playing")
	phone.pass_seconds(2.0)
	_session.set_paused(true)
	check_eq(Engine.max_fps, 60, "in the pause")
	phone.set("_peak", 60.0)
	menu.open()
	check_eq((menu.get("_frames_text") as Label).text, "60", "the truth, whatever was saved")
	check_eq((menu.frames_button.get("_note_label") as Label).text, Texts.of("settings.frames_screen", {"amount": 60}))
	menu.frames_button.pressed.emit()
	menu.frames_button.pressed.emit()
	check_eq(Settings.data.frame_limit, 60, "120 is not offered")
	_teardown()
	check_eq(Engine.max_fps, 0)
	Settings.phone = before
	Settings.is_pc = true


func test_a_phone_does_not_change() -> void:
	Settings.is_pc = false
	await _setup()
	Settings.data.quality = SettingsData.Quality.MEDIUM
	Settings.data.auto_resolution = true
	Settings.is_paced = true
	Settings.apply()
	_main.call("start_endless")
	for what: int in [Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_FOCUS_IN] as Array[int]:
		Settings.notification(what)
		check_eq(Engine.max_fps, FramePace.phone_limit(60, DisplayServer.screen_get_refresh_rate()), "60, wherever it is")
	check(not tree.process_frame.is_connected(Settings._measure_frame), "nor is anything measured")
	check_near(tree.root.scaling_3d_scale, 0.85, 0.001, "the size of always")
	var menu: SettingsMenu = (_main.get("menu") as MainMenu).settings_menu
	check(menu.screen_button == null and menu.screen_menu == null, "nor offered")
	check(menu.frames_button != null, "but how many frames")
	_teardown()
	Settings.is_pc = true


func test_the_picture_shrinks_when_it_is_late() -> void:
	await _setup()
	Settings.data.quality = SettingsData.Quality.MEDIUM
	Settings.data.auto_resolution = true
	Settings.apply()
	Settings.is_paced = true
	_main.call("start_endless")
	check(tree.process_frame.is_connected(Settings._measure_frame), "it looks")
	var full: float = tree.root.scaling_3d_scale
	# As if each frame took 25 ms.
	for i: int in 170:
		Settings.set("_last_frame", Time.get_ticks_usec() - 25000)
		Settings._measure_frame()
	check(tree.root.scaling_3d_scale < full - 0.04, "smaller: %.2f" % tree.root.scaling_3d_scale)
	_session.set_paused(true)
	check(not tree.process_frame.is_connected(Settings._measure_frame), "not in the pause, with fewer frames")
	_session.set_paused(false)
	Settings.data.volume = 0.3
	Settings.apply()
	check(tree.root.scaling_3d_scale < full - 0.04, "another setting does not undo it")
	Settings.data.quality = SettingsData.Quality.HIGH
	Settings.apply()
	check_near(tree.root.scaling_3d_scale, 1.0, 0.001, "another quality begins again")
	Settings.data.auto_resolution = false
	Settings.apply()
	check(not tree.process_frame.is_connected(Settings._measure_frame), "turned off")
	_teardown()


## With the keyboard and the gamepad, which share the actions, and with a finger.
func test_the_menu() -> void:
	await _setup()
	Settings.data.auto_resolution = true
	var menu: SettingsMenu = (_main.get("menu") as MainMenu).settings_menu
	_main.get("menu").call("_open_settings")
	await _frames(30)
	check(menu.quality_button.has_focus(), "where it always was")
	await _press(&"ui_right")
	check(menu.screen_button.has_focus(), "beside it")
	await _press(&"ui_left")
	check(menu.quality_button.has_focus(), "and back")
	await _press(&"ui_right")
	await _press(&"ui_down")
	check(menu.controls_button.has_focus(), "the row below")
	await _press(&"ui_up")
	check(menu.screen_button.has_focus(), "and up again")
	await _press(&"ui_accept")
	await _frames(30)
	var screen: ScreenMenu = menu.screen_menu
	check(screen.visible and not menu.panel.visible, "in place of the settings")
	check(screen.full_button.has_focus(), "ready for a gamepad")
	await _press(&"ui_accept")
	check(not Settings.data.full_screen, "in a window")
	await _press(&"ui_accept")
	await _press(&"ui_down")
	check(screen.limit_button.has_focus(), "the next one")
	var seen: Array[String] = []
	for i: int in FramePace.LIMITS.size():
		seen.append(Texts.of((screen.get("_limit_text") as Label).text))
		await _press(&"ui_accept")
	check_eq(seen, ["60", "120", "Sin límite", "30"] as Array[String])
	check_eq(Settings.data.frame_limit, 60, "round again")
	await _press(&"ui_down")
	check(screen.resolution_button.has_focus(), "and the last")
	await _press(&"ui_accept")
	check(not Settings.data.auto_resolution, "off")
	var middle: Vector2 = screen.resolution_button.get_global_rect().get_center()
	for pressed: bool in [true, false] as Array[bool]:
		var touch: InputEventScreenTouch = InputEventScreenTouch.new()
		touch.position = tree.root.get_final_transform() * middle
		touch.pressed = pressed
		Input.parse_input_event(touch)
		Input.flush_buffered_events()
		await _frames(1)
	check(Settings.data.auto_resolution, "on again, with a finger")
	_main.call("_go_back")
	check(not screen.visible and menu.panel.visible, "back to the settings")
	await _frames(30)
	check(menu.screen_button.has_focus(), "where it was")
	_teardown()


func test_the_menu_fits() -> void:
	await _setup()
	var old_size: Vector2i = tree.root.size
	tree.root.size = Vector2i(1280, 720)
	var safe: Rect2 = Rect2(90, 20, 1100, 670)
	var menu: SettingsMenu = (_main.get("menu") as MainMenu).settings_menu
	menu.show()
	for screen: Menu in [menu, menu.screen_menu] as Array[Menu]:
		if screen == menu.screen_menu:
			menu.panel.hide()
		screen.show()
		screen.area.apply(safe)
		await _frames(3)
		for node: Node in screen.panel.find_children("*", "Control", true, false):
			var control: Control = node as Control
			if control is Label or control is NeonButton:
				check(safe.grow(0.5).encloses(control.get_global_rect()), "%s inside" % control)
	# The name and the value of a half do not touch.
	for button: NeonButton in [menu.quality_button, menu.screen_button] as Array[NeonButton]:
		var width: float = 0.0
		for child: Node in button.get_children():
			width += (child as Label).get_minimum_size().x
		check(width + 12.0 <= button.size.x - NeonButton.SIDE * 2.0, "%.0f in %.0f" % [width, button.size.x])
	tree.root.size = old_size
	_teardown()


## High asks for all that it always had, and a phone for what it had with each quality.
func test_medium_is_lighter_on_a_computer() -> void:
	var settings: RecordedSettings = RecordedSettings.new()
	settings.path = SETTINGS_PATH
	settings.data.auto_resolution = false
	tree.root.add_child(settings)
	for case: Array in [
		[SettingsData.Quality.LOW, 0.65, RenderingServer.SHADOW_QUALITY_HARD, false, Viewport.ANISOTROPY_2X],
		[SettingsData.Quality.MEDIUM, 0.72, RenderingServer.SHADOW_QUALITY_HARD, false, Viewport.ANISOTROPY_2X],
		[SettingsData.Quality.HIGH, 1.0, RenderingServer.SHADOW_QUALITY_SOFT_LOW, true, Viewport.ANISOTROPY_4X],
	]:
		settings.data.quality = case[0]
		settings.apply()
		check_near(tree.root.scaling_3d_scale, case[1], 0.001)
		check_eq(settings.smoothed, case.slice(2, 4))
		check_eq(tree.root.anisotropic_filtering_level, case[4])
	settings.is_pc = false
	settings.smoothed = []
	for case: Array in [[SettingsData.Quality.LOW, 0.7], [SettingsData.Quality.MEDIUM, 0.85], [SettingsData.Quality.HIGH, 1.0]]:
		settings.data.quality = case[0]
		settings.apply()
		check_near(tree.root.scaling_3d_scale, case[1], 0.001)
		check_eq(settings.smoothed, [], "a phone keeps what the project says")
		check_eq(tree.root.anisotropic_filtering_level, Viewport.ANISOTROPY_4X)
	settings.free()
	Settings.apply()
	Settings.set_process(false)


func test_the_whole_screen() -> void:
	var settings: RecordedSettings = RecordedSettings.new()
	settings.path = SETTINGS_PATH
	tree.root.add_child(settings)
	settings.data.full_screen = true
	settings.apply()
	check_eq(settings.modes, [] as Array[Window.Mode], "a bot, a tool and a test stay in their window")
	_key(KEY_F11)
	check(settings.data.full_screen, "and they have no shortcut")
	settings.is_paced = true
	check_eq(settings.modes, [Window.MODE_FULLSCREEN] as Array[Window.Mode], "without borders")
	settings.data.volume = 0.5
	settings.apply()
	check_eq(settings.modes.size(), 1, "it is already so")
	settings.modes.clear()
	_key(KEY_F11)
	check(not settings.data.full_screen, "F11")
	check_eq(settings.modes, [Window.MODE_WINDOWED] as Array[Window.Mode], "back to its window")
	settings.modes.clear()
	settings.now = Window.MODE_MAXIMIZED
	settings.apply()
	check_eq(settings.modes, [] as Array[Window.Mode], "which can be as large as they want")
	_key(KEY_ENTER, true)
	check(settings.data.full_screen, "Alt and Enter")
	check_eq(settings.modes, [Window.MODE_FULLSCREEN] as Array[Window.Mode])
	_key(KEY_ENTER)
	check(settings.data.full_screen, "not Enter alone")
	settings.modes.clear()
	settings.now = Window.MODE_MINIMIZED
	settings.apply()
	check_eq(settings.modes, [] as Array[Window.Mode], "it does not come back by itself")
	settings.save_file()
	settings.data.full_screen = false
	settings.load_file()
	check(settings.data.full_screen, "saved")
	settings.is_paced = false
	settings.set_process(false)
	settings.free()
	# It had added one more limiter to the sound.
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	DirAccess.remove_absolute(SETTINGS_PATH)
	Settings.apply()


## With one hand nobody aims with the mouse, and its arrow would be in the middle of the fight.
func test_the_arrow_of_the_mouse() -> void:
	var input: RecordedInput = RecordedInput.new()
	tree.root.add_child(input)
	check_eq(input.modes.back(), Input.MOUSE_MODE_CAPTURED, "with two hands, it aims")
	input.captures_mouse = false
	check_eq(input.modes.back(), Input.MOUSE_MODE_VISIBLE, "in a menu")
	var data: SettingsData = SettingsData.new()
	data.hands = SettingsData.Hands.RIGHT
	input.configure(data)
	check_eq(input.modes.back(), Input.MOUSE_MODE_VISIBLE, "also with one hand")
	input.captures_mouse = true
	check_eq(input.modes.back(), Input.MOUSE_MODE_HIDDEN, "playing with one hand")
	_move_mouse(1.0)
	await _frames(1)
	check_eq(input.modes.back(), Input.MOUSE_MODE_HIDDEN, "the table shakes")
	_move_mouse(9.0)
	await _frames(1)
	check_eq(input.modes.back(), Input.MOUSE_MODE_VISIBLE, "it moves")
	await _frames(100)
	check_eq(input.modes.back(), Input.MOUSE_MODE_VISIBLE, "for two seconds")
	await _frames(30)
	check_eq(input.modes.back(), Input.MOUSE_MODE_HIDDEN, "and it goes")
	tree.paused = true
	check_eq(input.modes.back(), Input.MOUSE_MODE_VISIBLE, "in the pause")
	tree.paused = false
	check_eq(input.modes.back(), Input.MOUSE_MODE_HIDDEN, "back to the game")
	input.free()


## The engine does nothing if it is asked for what it believes that it already has, so it has to be let go first.
func test_two_hands_get_the_mouse_back() -> void:
	var again: Array[Input.MouseMode] = [Input.MOUSE_MODE_VISIBLE, Input.MOUSE_MODE_CAPTURED]
	var input: RecordedInput = RecordedInput.new()
	tree.root.add_child(input)
	input.modes.clear()
	_click()
	check_eq(input.modes, [] as Array[Input.MouseMode], "a shot is only a shot")
	input.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check_eq(input.modes, again, "the window is back")
	input.modes.clear()
	_click()
	check_eq(input.modes, again, "and with the first click in it")
	input.modes.clear()
	_click()
	check_eq(input.modes, [] as Array[Input.MouseMode], "not with the next one")
	tree.paused = true
	input.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check_eq(input.modes, [Input.MOUSE_MODE_VISIBLE] as Array[Input.MouseMode], "in the pause it is theirs")
	tree.paused = false
	check_eq(input.modes, again, "after the pause")
	input.free()


## The bars and the crosshair took a tenth of the scripts of a wave, for the same picture.
func test_the_hud_is_drawn_when_it_changes() -> void:
	await _setup()
	_main.call("start_endless")
	_session.is_harmless = true
	_session.set_physics_process(false)
	var hud: Hud = _main.get_node("UI/Hud")
	(_main.get_node("World/Vortex") as Vortex).set_physics_process(false)
	await _frames(30)
	var drawn: Array[int] = [0, 0, 0]
	hud.draw.connect(func() -> void: drawn[0] += 1)
	(hud.get("_crosshair") as Control).draw.connect(func() -> void: drawn[1] += 1)
	(hud.get("_arrows") as Control).draw.connect(func() -> void: drawn[2] += 1)
	await _frames(10)
	check_eq(drawn.slice(0, 2), [0, 0], "nothing has changed")
	check(drawn[2] >= 9, "the arrows turn with the view: %d" % drawn[2])
	_session.health.current = 60.0
	await _frames(3)
	check(drawn[0] >= 2, "the bar, and what the blow took away: %d" % drawn[0])
	check_eq(drawn[1], 0, "not the crosshair")
	(_main.get_node("World/Vortex") as Vortex).model.try_absorb(1, 3.0)
	await _frames(3)
	check(drawn[1] >= 1, "it fills up")
	_teardown()


func _limit(wanted: int) -> int:
	return FramePace.limit(wanted, DisplayServer.screen_get_refresh_rate())


func _setup() -> void:
	_settings_path = Settings.path
	_settings_data = Settings.data
	Settings.path = SETTINGS_PATH
	Settings.data = SettingsData.new()
	Settings.data.auto_resolution = false
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_session = _main.get_node("World/GameSession")
	_session.record_path = RECORD_PATH
	_main.set("campaign_path", CAMPAIGN_PATH)
	tree.root.add_child(_main)
	for i: int in 200:
		if _main.get("is_loaded"):
			break
		await tree.process_frame
	check(_main.get("is_loaded"), "loaded")


func _teardown() -> void:
	tree.paused = false
	_main.free()
	Settings.data = _settings_data
	Settings.apply()
	Settings.set_process(false)
	Settings.path = _settings_path
	for path: String in [RECORD_PATH, SETTINGS_PATH, CAMPAIGN_PATH] as Array[String]:
		DirAccess.remove_absolute(path)


func _press(action: StringName) -> void:
	for pressed: bool in [true, false] as Array[bool]:
		var event: InputEventAction = InputEventAction.new()
		event.action = action
		event.pressed = pressed
		_send(event)
	await _frames(2)


func _key(key: Key, with_alt: bool = false) -> void:
	for pressed: bool in [true, false] as Array[bool]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.alt_pressed = with_alt
		event.pressed = pressed
		_send(event)


func _click() -> void:
	for pressed: bool in [true, false] as Array[bool]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		_send(event)


func _move_mouse(pixels: float) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.relative = Vector2(pixels, 0.0)
	event.screen_relative = event.relative
	_send(event)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _frames(count: int) -> void:
	for i: int in count:
		await tree.process_frame

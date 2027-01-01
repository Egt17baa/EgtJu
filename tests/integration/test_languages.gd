extends TestCase
## The game in its two languages: every menu fits in both, what is on the screen changes at once, and a story
## that was saved in one goes on in the other.

const CAMPAIGN_PATH: String = "user://test_languages_story.cfg"
const RECORD_PATH: String = "user://test_languages_record.cfg"
## A phone with a notch, and with the corners of its screen round.
const SAFE: Rect2 = Rect2(90, 20, 1100, 670)
## Of a Button whose text is its own.
const CENTER: float = 0.5

## Some tests need another one.
var _window: Vector2i = (Engine.get_main_loop() as SceneTree).root.size
var _main: Node
var _menu: MainMenu
var _campaign: CampaignDirector
var _hud: Hud
var _settings: SettingsData


## Each text in its place, with its real font, and each menu on the screen.
func test_every_menu_fits_in_both() -> void:
	await _setup()
	tree.root.size = Vector2i(1280, 720)
	var menus: Array[Menu] = []
	for node: Node in _main.find_children("*", "", true, false):
		if node is Menu:
			menus.append(node as Menu)
	check(menus.size() >= 12, "%d menus" % menus.size())
	_menu.close()
	for language: String in Texts.LANGUAGES:
		_speak(language)
		for is_touch: bool in [false, true] as Array[bool]:
			ControlsMenu.has_touch = is_touch
			for menu: Menu in menus:
				if menu is UpgradeMenu:
					for from: int in UpgradeModel.IDS.size():
						var offer: Array[StringName] = []
						for i: int in 3:
							offer.append(UpgradeModel.IDS[(from + i) % UpgradeModel.IDS.size()])
						(menu as UpgradeMenu).present(offer, UpgradeModel.new(), [{"speaker": "eco", "text": "Cada vez pesas más. Lo noto en el suelo. Elige."}])
						await _look(menu, language)
				elif menu is ChoiceMenu:
					for step: Dictionary in _choices():
						(menu as ChoiceMenu).present(step["prompt"], step["options"], step["type"] == "choice")
						await _look(menu, language)
				else:
					if menu is PauseMenu:
						(menu as PauseMenu).describe(_campaign.place_text(), true, true)
					menu.open()
					await _look(menu, language)
				menu.close()
	ControlsMenu.has_touch = DisplayServer.is_touchscreen_available()
	_teardown()


## From the settings, with nothing to start again.
func test_what_is_on_the_screen_changes_at_once() -> void:
	await _setup()
	await _frames(2)
	var title: Label = (_menu.get("_new") as NeonButton).get("_name_label")
	var spanish: float = title.get_minimum_size().x
	_menu.language_button.pressed.emit()
	await _frames(2)
	check_eq(Settings.data.language, "en", "one press")
	check(title.get_minimum_size().x != spanish, "the menu has changed")
	var note: Label = (_menu.get("_continue") as NeonButton).get("_note_label")
	check(note.text.ends_with("· Medium"), "also what is put together: %s" % note.text)
	_menu.language_button.pressed.emit()
	await _frames(2)
	check_eq(Settings.data.language, "es", "and back")
	check(note.text.ends_with("· Medio"), note.text)
	_teardown()


## Next to the title, and the first one of all.
func test_the_language_is_in_the_settings() -> void:
	await _setup()
	_menu.call("_open_settings")
	await _frames(30)
	var settings: SettingsMenu = _menu.settings_menu
	check(settings.visible and settings.language_button.is_visible_in_tree(), "there")
	check(not _menu.language_button.is_visible_in_tree(), "and only there")
	var others: Array[float] = []
	for button: NeonButton in settings.buttons:
		if button != settings.language_button and button.is_visible_in_tree():
			others.append(button.global_position.y)
	check(settings.language_button.global_position.y < others.min(), "above the rest")
	settings.language_button.pressed.emit()
	check_eq(Settings.data.language, "en")
	_menu.go_back()
	await _frames(30)
	check(_menu.language_button.is_visible_in_tree(), "it is back in the menu")
	_teardown()


## What is saved are names of steps, which are the same in both.
func test_a_saved_story_goes_on_in_the_other_language() -> void:
	await _setup()
	var saved: CampaignModel = CampaignModel.new(_campaign.model.story)
	while saved.current()["id"] != "cargo_2":
		if saved.current()["type"] in CampaignModel.QUESTION_TYPES:
			saved.answer(saved.questions()[saved.current()["id"]][0])
		else:
			saved.advance()
	_campaign.data.record(saved, UpgradeModel.new())
	_campaign.data.save_file()
	var spanish: String = _campaign.progress_text()
	_teardown(false)
	await _setup("en")
	check(_campaign.data.has_progress(), "it is there")
	check_eq(spanish, "Capítulo 3 · %s" % _campaign.model.story.chapter_title(3))
	check_eq(_campaign.progress_text(), "Chapter 3 · %s" % Texts.of(_campaign.model.story.chapter_title(3)))
	_main.call("continue_campaign")
	await _frames(5)
	check_eq(StringName(_campaign.model.current()["id"]), &"cargo_2", "in the same place")
	_teardown()


func _choices() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for chapter: Dictionary in Texts.read(Texts.STORY_PATH % "es")["chapters"]:
		for step: Dictionary in chapter["steps"]:
			if step["type"] in ["ask", "choice"]:
				var made: Dictionary = step.duplicate(true)
				for option: Dictionary in made["options"]:
					option["id"] = StringName(option["id"] as String)
				found.append(made)
	return found


func _look(menu: Menu, language: String) -> void:
	menu.area.apply(SAFE)
	await _frames(3)
	var place: String = "%s, %s, %s" % [menu.get_script().get_global_name(), language, "touch" if ControlsMenu.has_touch else "keys"]
	for node: Node in menu.area.find_children("*", "Control", true, false):
		var control: Control = node as Control
		if not control.is_visible_in_tree() or not (control is Label or control is Button or control is RichTextLabel):
			continue
		var is_scrolled: bool = false
		var above: Node = control.get_parent()
		while above != menu:
			is_scrolled = is_scrolled or above is ScrollContainer
			above = above.get_parent()
		var rect: Rect2 = control.get_global_rect()
		var about: String = "%s: '%s' %s" % [place, Texts.of(str(control.get("text"))), rect]
		check(not _is_key(Texts.of(str(control.get("text")))), "a key instead of a text, %s" % about)
		if not is_scrolled:
			check(SAFE.grow(0.5).encloses(rect), "out of the screen, %s" % about)
		if control is Label:
			_check_label(control as Label, about)
		elif control is Button and not (control as Button).text.is_empty():
			var button: Button = control as Button
			var wide: float = button.get_theme_font(&"font").get_string_size(Texts.of(button.text), HORIZONTAL_ALIGNMENT_LEFT, -1,
					button.get_theme_font_size(&"font_size")).x
			check(wide <= rect.size.x - 16.0, "wider than its button by %.0f, %s" % [wide - rect.size.x, about])


## Also with something around it, which leaves it without a translation.
func _is_key(text: String) -> bool:
	return RegEx.create_from_string("(^|[^a-z./])(common|settings|controls|screen|hands|menu|pause|over|endless|hud|upgrade|language|difficulty|place)\\.[a-z_]{3,}").search(text) != null


func _check_label(label: Label, about: String) -> void:
	var text: String = Texts.of(label.text)
	if label.uppercase:
		text = text.to_upper()
	var font: Font = label.get_theme_font(&"font")
	var font_size: int = label.get_theme_font_size(&"font_size")
	var room: float = label.size.x - label.get_theme_stylebox(&"normal").get_minimum_size().x + 0.5
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		for line: String in text.split("\n"):
			var wide: float = font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			check(wide <= room, "wider than its place by %.0f, %s" % [wide - room, about])
	else:
		check(label.get_line_count() * label.get_line_height() <= label.size.y + label.get_line_height() * CENTER, "taller than its place, %s" % about)
		for word: String in text.split(" "):
			check(font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= room or word.begins_with("https"), "a word is cut, %s" % about)


func _speak(language: String) -> void:
	Settings.data.language = language
	Settings.apply()


func _setup(language: String = "es") -> void:
	if _settings == null:
		_settings = Settings.data
	Settings.data = SettingsData.new()
	Settings.data.hands_asked = true
	Settings.data.notice_read = true
	_speak(language)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("campaign_path", CAMPAIGN_PATH)
	(_main.get_node("World/GameSession") as GameSession).record_path = RECORD_PATH
	_hud = _main.get_node("UI/Hud")
	tree.root.add_child(_main)
	while not _main.get("is_loaded"):
		await tree.process_frame
	_menu = _main.get("menu")
	_campaign = _main.get("campaign")


func _teardown(is_last: bool = true) -> void:
	tree.paused = false
	_main.free()
	tree.root.size = _window
	Engine.time_scale = 1.0
	if not is_last:
		return
	Settings.data = _settings
	_settings = null
	Settings.apply()
	Settings.set_process(false)
	for path: String in [CAMPAIGN_PATH, RECORD_PATH] as Array[String]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _frames(count: int) -> void:
	for i: int in count:
		await tree.process_frame

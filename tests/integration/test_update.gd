extends TestCase
## Installing 0.2 over 0.1.0 keeps what the player had.

## Written by the code of 0.1.0 (commit 5974b7e), byte by byte.
const OLD_SETTINGS: String = "[settings]\n\nquality=0\nreduce_flashes=true\nsensitivity=1.7\nvolume=0.35\n"
const OLD_RECORD: String = "[record]\n\nscore=12340\n"
const OLD_CODE: int = 1

var _folder: String = "user://test_update_%d" % OS.get_process_id()


func test_it_goes_over_the_previous_version() -> void:
	# The folder of user:// has the name of the game.
	check_eq(ProjectSettings.get_setting("application/config/name"), "Vórtice")
	check(not ProjectSettings.get_setting("application/config/use_custom_user_dir"), "the usual folder")
	var presets: ConfigFile = ConfigFile.new()
	check_eq(presets.load("res://export_presets.cfg"), OK)
	check_eq(presets.get_value("preset.0", "name"), "Android")
	check_eq(presets.get_value("preset.0.options", "package/unique_name"), "io.github.egt17baa.vortice")
	check(int(presets.get_value("preset.0.options", "version/code")) > OLD_CODE, "Android takes it as newer")
	# The real paths, not the ones of the tests.
	check_eq((load("res://src/game/settings.gd") as GDScript).get_script_constant_map()["PATH"], "user://settings.cfg")
	var session: GameSession = GameSession.new()
	check_eq(session.record_path, "user://record.cfg")
	session.free()


func test_the_settings_of_the_previous_version() -> void:
	var path: String = _write("settings.cfg", OLD_SETTINGS)
	var settings: Node = (load("res://src/game/settings.gd") as GDScript).new()
	settings.set("path", path)
	settings.call("load_file")
	var expected: Dictionary = {"language": "es", "quality": 0, "reduce_flashes": true, "sensitivity": 1.7, "volume": 0.35,
			"music_volume": 1.0, "voice_volume": 1.0, "hands": 0, "hands_asked": false, "auto_launch": false,
			"button_scale": 1.0, "swap_sides": false, "vibration": false, "difficulty": Difficulty.Level.MEDIUM,
			"full_screen": true, "frame_limit": 60, "auto_resolution": SettingsData.default_auto_resolution(),
			"phone_resolution": true, "meter": false, "companion": true, "comfort": false, "notice_read": false, "view_degrees": 95, "break_minutes": 30,
			"flashes_before": false, "break_before": 30}
	check_eq((settings.get("data") as SettingsData).to_dict(), expected, "with the new ones at their default")
	settings.call("save_file")
	settings.set("data", SettingsData.new())
	settings.call("load_file")
	check_eq((settings.get("data") as SettingsData).to_dict(), expected, "and saved again")
	settings.free()
	_clean()


## The whole game, with the record of 0.1.0 and no story saved.
func test_the_record_of_the_previous_version_and_a_new_story() -> void:
	var record: String = _write("record.cfg", OLD_RECORD)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.set("campaign_path", _folder.path_join("campaign.cfg"))
	var session: GameSession = main.get_node("World/GameSession")
	session.record_path = record
	tree.root.add_child(main)
	while not main.get("is_loaded"):
		await tree.physics_frame
	check_eq(session.best, 12340)
	var campaign: CampaignDirector = main.get("campaign")
	check(not campaign.data.has_progress() and not campaign.data.is_endless_unlocked, "a new story")
	var menu: MainMenu = main.get("menu")
	check(not (menu.get("_continue") as NeonButton).visible, "nothing to go on with")
	menu.new_pressed.emit()
	check_eq(campaign.model.current()["id"], campaign.model.story.steps[0]["id"], "from the start")
	check(campaign.data.has_progress(), "and it is saved")
	main.call("start_endless")
	session.set("best", 0)
	session.load_record()
	check_eq(session.best, 12340, "the story does not touch the record")
	main.free()
	_clean()


func _write(file_name: String, text: String) -> String:
	DirAccess.make_dir_recursive_absolute(_folder)
	var file: FileAccess = FileAccess.open(_folder.path_join(file_name), FileAccess.WRITE)
	file.store_string(text)
	file.close()
	return _folder.path_join(file_name)


func _clean() -> void:
	for file_name: String in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(file_name))
	DirAccess.remove_absolute(_folder)

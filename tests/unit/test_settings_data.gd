extends TestCase

const PATH: String = "user://test_settings.cfg"


## Remembers what it told to the shaders.
class RecordedSettings extends "res://src/game/settings.gd":
	var wear: Array[float] = []


	func _show_wear(depth: float) -> void:
		wear.append(depth)


func test_defaults() -> void:
	var data: SettingsData = SettingsData.new()
	check_eq(data.quality, 1 if OS.has_feature("mobile") else 2)
	check_eq(data.reduce_flashes, false)
	check_eq(data.sensitivity, 1.0)
	check(data.volume > 0.0 and data.volume <= 1.0, "it sounds")
	check_eq(data.hands, SettingsData.Hands.BOTH)
	check(not data.is_one_handed() and not data.hands_asked and not data.auto_launch and not data.swap_sides and not data.vibration,
			"the controls of 0.2.0")
	check_eq(data.button_scale, 1.0)
	check_eq(data.difficulty, Difficulty.Level.MEDIUM)


func test_goes_through_a_dictionary() -> void:
	var data: SettingsData = SettingsData.from_dict(
			{"quality": 0, "reduce_flashes": true, "sensitivity": 2, "volume": 0.0, "music_volume": 0.5, "voice_volume": 0,
			"hands": 2, "hands_asked": true, "auto_launch": true, "button_scale": 1.5, "swap_sides": true, "vibration": true,
			"difficulty": 4})
	check_eq(data.to_dict(), {"quality": 0, "reduce_flashes": true, "sensitivity": 2.0, "volume": 0.0,
			"music_volume": 0.5, "voice_volume": 0.0, "hands": 2, "hands_asked": true, "auto_launch": true,
			"button_scale": 1.5, "swap_sides": true, "vibration": true, "difficulty": 4})
	check(data.is_one_handed(), "the right one")
	check_eq(SettingsData.from_dict(data.to_dict()).to_dict(), data.to_dict())


func test_nonsense_becomes_the_default() -> void:
	var defaults: Dictionary = SettingsData.new().to_dict()
	for bad: Variant in ["x", null, NAN, INF, -INF, -5, 99, 1e30, [], {}, Vector2.ONE] as Array[Variant]:
		var data: SettingsData = SettingsData.from_dict(
				{"quality": bad, "reduce_flashes": bad, "sensitivity": bad, "volume": bad,
				"music_volume": bad, "voice_volume": bad, "hands": bad, "hands_asked": bad, "auto_launch": bad,
				"button_scale": bad, "swap_sides": bad, "vibration": bad, "difficulty": bad})
		check_eq(data.to_dict(), defaults, str(bad))
	check_eq(SettingsData.from_dict({}).to_dict(), defaults)
	check_eq(SettingsData.from_dict({"quality": 1.5}).to_dict(), defaults)
	check_eq(SettingsData.from_dict({"reduce_flashes": 1, "hands": 3, "button_scale": 0.7, "difficulty": 5}).to_dict(), defaults)


func test_setting_values_keeps_them_in_range() -> void:
	var data: SettingsData = SettingsData.new()
	data.quality = 7
	data.sensitivity = 50.0
	data.volume = -1.0
	check_eq(data.quality, 2)
	check_eq(data.sensitivity, 3.0)
	check_eq(data.volume, 0.0)
	data.music_volume = 3.0
	data.voice_volume = -0.1
	check_eq(Vector2(data.music_volume, data.voice_volume), Vector2(1, 0))
	data.hands = 9
	data.difficulty = 9
	check_eq(data.difficulty, Difficulty.Level.HARD)
	data.button_scale = 9.0
	check_eq(data.hands, SettingsData.Hands.RIGHT)
	check_eq(data.button_scale, 1.5)
	data.button_scale = 0.0
	check_eq(data.button_scale, 0.8)
	data.volume = NAN
	check_eq(data.volume, 0.0)


func test_a_broken_file_loads_the_defaults() -> void:
	var settings: Node = (load("res://src/game/settings.gd") as GDScript).new()
	settings.path = PATH
	for content: String in ["", "[settings", "\u0001\u0002 = = [", "[settings]\nquality=\"alta\"\nvolume=nan\nsensitivity=-3",
			"quality=0"] as Array[String]:
		var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
		file.store_string(content)
		file.close()
		# The engine reports broken files, as it should.
		Engine.print_error_messages = false
		settings.load_file()
		Engine.print_error_messages = true
		check_eq(settings.data.to_dict(), SettingsData.new().to_dict(), content)
	settings.data.quality = 0
	settings.data.sensitivity = 1.7
	settings.save_file()
	settings.data = SettingsData.new()
	settings.load_file()
	check_eq(settings.data.quality, 0)
	check_near(settings.data.sensitivity, 1.7)
	DirAccess.remove_absolute(PATH)
	settings.load_file()
	check_eq(settings.data.to_dict(), SettingsData.new().to_dict(), "no file")
	settings.free()


func test_the_name_of_the_controls() -> void:
	var data: SettingsData = SettingsData.new()
	check_eq(data.controls(true), "touch")
	check_eq(data.controls(false), "desktop")
	data.swap_sides = true
	check_eq(data.controls(true), "touch_swapped")
	data.hands = SettingsData.Hands.LEFT
	check_eq(data.controls(true), "one_finger")
	check_eq(data.controls(false), "keys_left")
	data.hands = SettingsData.Hands.RIGHT
	check_eq(data.controls(false), "keys_right")


## Low has none at all, and what moves is worn from further away in high.
func test_the_quality_says_how_near_the_wear_is_seen() -> void:
	var settings: RecordedSettings = RecordedSettings.new()
	settings.path = PATH
	tree.root.add_child(settings)
	settings.wear.clear()
	for quality: SettingsData.Quality in [SettingsData.Quality.LOW, SettingsData.Quality.MEDIUM, SettingsData.Quality.HIGH] as Array[SettingsData.Quality]:
		settings.data.quality = quality
		settings.apply()
	check_eq(settings.wear, [0.0, 7.0, 14.0] as Array[float])
	settings.set_process(false)
	settings.free()
	# It had added one more limiter to the sound.
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	DirAccess.remove_absolute(PATH)
	Settings.apply()

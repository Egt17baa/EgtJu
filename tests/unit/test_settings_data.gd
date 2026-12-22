extends TestCase

const PATH: String = "user://test_settings.cfg"


func test_defaults() -> void:
	var data: SettingsData = SettingsData.new()
	check_eq(data.quality, 1 if OS.has_feature("mobile") else 2)
	check_eq(data.reduce_flashes, false)
	check_eq(data.sensitivity, 1.0)
	check(data.volume > 0.0 and data.volume <= 1.0, "it sounds")


func test_goes_through_a_dictionary() -> void:
	var data: SettingsData = SettingsData.from_dict(
			{"quality": 0, "reduce_flashes": true, "sensitivity": 2, "volume": 0.0, "music_volume": 0.5, "voice_volume": 0})
	check_eq(data.to_dict(), {"quality": 0, "reduce_flashes": true, "sensitivity": 2.0, "volume": 0.0,
			"music_volume": 0.5, "voice_volume": 0.0})
	check_eq(SettingsData.from_dict(data.to_dict()).to_dict(), data.to_dict())


func test_nonsense_becomes_the_default() -> void:
	var defaults: Dictionary = SettingsData.new().to_dict()
	for bad: Variant in ["x", null, NAN, INF, -INF, -5, 99, 1e30, [], {}, Vector2.ONE] as Array[Variant]:
		var data: SettingsData = SettingsData.from_dict(
				{"quality": bad, "reduce_flashes": bad, "sensitivity": bad, "volume": bad,
				"music_volume": bad, "voice_volume": bad})
		check_eq(data.to_dict(), defaults, str(bad))
	check_eq(SettingsData.from_dict({}).to_dict(), defaults)
	check_eq(SettingsData.from_dict({"quality": 1.5}).to_dict(), defaults)
	check_eq(SettingsData.from_dict({"reduce_flashes": 1}).to_dict(), defaults)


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

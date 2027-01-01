extends TestCase

const PATH: String = "user://test_settings.cfg"


## Remembers what it told to the shaders.
class RecordedSettings extends "res://src/game/settings.gd":
	var wear: Array[float] = []


	func _show_wear(depth: float) -> void:
		wear.append(depth)


func test_defaults() -> void:
	var data: SettingsData = SettingsData.new()
	check_eq(data.quality, SettingsData.default_quality())
	check_eq(data.frame_limit, 60)
	check(data.full_screen, "the whole screen of a computer")
	check(not data.meter, "nothing is measured until they say so")
	check_eq(data.reduce_flashes, false)
	check_eq(data.sensitivity, 1.0)
	check(data.volume > 0.0 and data.volume <= 1.0, "it sounds")
	check_eq(data.hands, SettingsData.Hands.BOTH)
	check(not data.is_one_handed() and not data.hands_asked and not data.auto_launch and not data.swap_sides and not data.vibration,
			"the controls of 0.2.0")
	check_eq(data.button_scale, 1.0)
	check_eq(data.difficulty, Difficulty.Level.MEDIUM)


## With nothing saved. The names of the drivers are the ones of the engine.
func test_the_first_quality_depends_on_the_graphics() -> void:
	var medium: SettingsData.Quality = SettingsData.Quality.MEDIUM
	check_eq(SettingsData.quality_for(RenderingDevice.DEVICE_TYPE_DISCRETE_GPU, "vulkan"), SettingsData.Quality.HIGH)
	for weak: RenderingDevice.DeviceType in [RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, RenderingDevice.DEVICE_TYPE_VIRTUAL_GPU,
			RenderingDevice.DEVICE_TYPE_CPU, RenderingDevice.DEVICE_TYPE_OTHER] as Array[RenderingDevice.DeviceType]:
		check_eq(SettingsData.quality_for(weak, "vulkan"), medium, "of kind %d" % weak)
		check_eq(SettingsData.quality_for(weak, "opengl3"), medium, "of kind %d" % weak)
	check_eq(SettingsData.quality_for(RenderingDevice.DEVICE_TYPE_DISCRETE_GPU, "d3d12"), medium,
			"it takes the graphics of a processor for some of their own")
	if not OS.has_feature("mobile"):
		check_eq(SettingsData.default_auto_resolution(), SettingsData.default_quality() == medium)


func test_what_was_saved_is_not_touched() -> void:
	for quality: int in 3:
		check_eq(SettingsData.from_dict({"quality": quality}).quality, quality, "from a version without the rest")
	for limit: int in FramePace.LIMITS:
		check_eq(SettingsData.from_dict({"frame_limit": limit}).frame_limit, limit)
	for is_on: bool in [false, true] as Array[bool]:
		check_eq(SettingsData.from_dict({"auto_resolution": is_on}).auto_resolution, is_on)
	check(SettingsData.from_dict({"auto_resolution": false}).phone_resolution, "0.7.0 left the other one off in every phone")
	for hands: int in SettingsData.Hands.values() as Array[int]:
		check_eq(SettingsData.from_dict({"hands": hands}).hands, hands)
	check_eq([SettingsData.Hands.BOTH, SettingsData.Hands.LEFT, SettingsData.Hands.RIGHT], [0, 1, 2], "as they have always been saved")
	check_eq(SettingsData.from_dict({"frame_limit": 45}).frame_limit, 60, "not one of them")
	check_eq(SettingsData.from_dict({"frame_limit": 30.0}).frame_limit, 60, "nor a whole number")


func test_goes_through_a_dictionary() -> void:
	var data: SettingsData = SettingsData.from_dict(
			{"language": "en", "quality": 0, "reduce_flashes": true, "sensitivity": 2, "volume": 0.0, "music_volume": 0.5, "voice_volume": 0,
			"hands": 2, "hands_asked": true, "auto_launch": true, "button_scale": 1.5, "swap_sides": true, "vibration": true,
			"difficulty": 4, "full_screen": false, "frame_limit": 0, "auto_resolution": false, "phone_resolution": false, "meter": true, "companion": false, "comfort": true,
			"notice_read": true, "view_degrees": 105, "break_minutes": 0, "flashes_before": true, "break_before": 60})
	check_eq(data.to_dict(), {"language": "en", "quality": 0, "reduce_flashes": true, "sensitivity": 2.0, "volume": 0.0,
			"music_volume": 0.5, "voice_volume": 0.0, "hands": 2, "hands_asked": true, "auto_launch": true,
			"button_scale": 1.5, "swap_sides": true, "vibration": true, "difficulty": 4,
			"full_screen": false, "frame_limit": 0, "auto_resolution": false, "phone_resolution": false, "meter": true, "companion": false, "comfort": true,
			"notice_read": true, "view_degrees": 105, "break_minutes": 0, "flashes_before": true, "break_before": 60})
	check(data.is_one_handed(), "the right one")
	check_eq(SettingsData.from_dict(data.to_dict()).to_dict(), data.to_dict())


func test_nonsense_becomes_the_default() -> void:
	var defaults: Dictionary = SettingsData.new().to_dict()
	for bad: Variant in ["x", null, NAN, INF, -INF, -5, 99, 1e30, [], {}, Vector2.ONE] as Array[Variant]:
		var data: SettingsData = SettingsData.from_dict(
				{"quality": bad, "reduce_flashes": bad, "sensitivity": bad, "volume": bad,
				"music_volume": bad, "voice_volume": bad, "hands": bad, "hands_asked": bad, "auto_launch": bad,
				"button_scale": bad, "swap_sides": bad, "vibration": bad, "difficulty": bad,
				"full_screen": bad, "frame_limit": bad, "auto_resolution": bad, "phone_resolution": bad, "meter": bad, "companion": bad, "comfort": bad,
				"notice_read": bad, "view_degrees": bad, "break_minutes": bad, "flashes_before": bad, "break_before": bad})
		check_eq(data.to_dict(), defaults, str(bad))
	check_eq(SettingsData.from_dict({}).to_dict(), defaults)
	check_eq(SettingsData.from_dict({"quality": 1.5}).to_dict(), defaults)
	check_eq(SettingsData.from_dict({"reduce_flashes": 1, "hands": 4, "button_scale": 0.7, "difficulty": 5}).to_dict(), defaults)


## It takes nothing away from who tries it.
func test_the_comfort_mode_gives_back_what_they_had() -> void:
	for reduced: bool in [false, true] as Array[bool]:
		for minutes: int in SettingsData.BREAKS:
			var data: SettingsData = SettingsData.from_dict({"reduce_flashes": reduced, "break_minutes": minutes, "sensitivity": 1.7})
			var before: Dictionary = data.to_dict()
			data.set_comfort(true)
			check(data.comfort and data.reduce_flashes, "calm")
			check_eq(data.break_minutes, 15 if minutes > 0 else 0, "sooner, unless they want none")
			check_eq(data.sensitivity, 1.7, "their hand stays as it was")
			data.set_comfort(true)
			data = SettingsData.from_dict(data.to_dict())
			data.set_comfort(false)
			for key: String in ["comfort", "reduce_flashes", "break_minutes", "sensitivity", "view_degrees"] as Array[String]:
				check_eq(data.to_dict()[key], before[key], "%s, with %d minutes" % [key, minutes])


func test_what_they_change_during_the_comfort_mode_stays() -> void:
	var data: SettingsData = SettingsData.from_dict({"reduce_flashes": true, "break_minutes": 30})
	data.set_comfort(true)
	data.reduce_flashes = false
	data.break_minutes = 60
	check(data.comfort, "each one can be changed by itself")
	data.set_comfort(false)
	check(not data.reduce_flashes and data.break_minutes == 60, "theirs")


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
	check_eq(data.hands, SettingsData.Hands.KEYS)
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
	data.hands = SettingsData.Hands.KEYS
	check_eq(data.controls(false), "keys")
	check_eq(data.controls(true), "one_finger", "keys are nothing on a screen")
	check(data.is_one_handed(), "without a mouse, the game does the rest")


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
	DirAccess.remove_absolute(PATH)
	Settings.apply()

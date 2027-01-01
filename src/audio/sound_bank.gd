class_name SoundBank
extends RefCounted
## Every sound and every piece of music, by its name. They are loaded in another thread
## behind the loading screen, and kept for as long as the app runs, so that nothing is
## loaded in the middle of a fight.

const DEMO: String = "res://assets/godot_tps_demo/audio/%s.wav"
const TRACK: String = "res://assets/godot_tps_demo/audio/%s.ogg"
const OWN: String = "res://assets/vortice/audio/%s.wav"
## From the demo.
const SAMPLES: Array[StringName] = [&"door", &"robot_shot", &"robot_hit", &"robot_charge", &"robot_step",
		&"robot_blast", &"step", &"land", &"shot_end"]
const TRACKS: Array[StringName] = [&"menu_music", &"level_low", &"level_high", &"menu_strings", &"menu_return",
		&"menu_theme"]
## Made by tools/bake_audio.gd.
const BAKED: Array[StringName] = [&"press", &"focus", &"absorb", &"pad_echo", &"pad_home", &"bells", &"voice_eco",
		&"voice_log", &"motif", &"motif_home", &"title", &"ambient", &"klaxon", &"servo", &"goal", &"launch",
		&"impact", &"shield", &"clang", &"explosion", &"hurt", &"burst", &"alert", &"voice_sentinel",
		&"voice_ibarra", &"voice_vega", &"voice_vega_4", &"voice_guardian", &"hover", &"drone_shot", &"cannon", &"thud", &"whizz", &"cleared", &"crunch", &"wreck", &"clink",
		&"upgrade", &"core", &"pulse_level", &"pulse_menu", &"heavy_step", &"roar", &"cage_close", &"cage_open",
		&"choice", &"strain", &"drag", &"bees", &"creak", &"engine_torn", &"set_down", &"blanket", &"air_out", &"air_in",
		&"floor_breaks", &"let_go", &"weight", &"landing", &"water_take", &"water_pour", &"drip", &"ram_rise", &"ram",
		&"barrels", &"vent", &"fountain", &"mach_hum", &"mach_fan", &"mach_pipe", &"mach_field", &"mach_rail", &"mach_knock",
		&"mach_relay", &"mach_cable", &"servo_turn", &"servo_stop", &"step_tile", &"step_plate", &"step_grate", &"step_stone",
		&"step_dust", &"gen_feed", &"gen_loop", &"gen_start", &"gen_stop", &"gen_arc", &"gen_pulse", &"gen_repair", &"gen_drop", &"bed_air",
		&"swell_air", &"warn_air", &"march", &"rush", &"heart", &"glass",
		&"nexo_hello_1", &"nexo_hello_2", &"nexo_hello_3", &"nexo_ask_1", &"nexo_ask_2", &"nexo_ask_3", &"nexo_near_1", &"nexo_near_2",
		&"nexo_near_3", &"nexo_far_1", &"nexo_far_2", &"nexo_proud_1", &"nexo_proud_2", &"nexo_proud_3", &"nexo_happy_1", &"nexo_happy_2",
		&"nexo_happy_3", &"nexo_scared_1", &"nexo_scared_2", &"nexo_scared_3", &"nexo_sleepy_1", &"nexo_sleepy_2", &"nexo_sad_1", &"nexo_sad_2",
		&"nexo_fins"]

static var _bank: Dictionary[StringName, AudioStream] = {}
## The files that are still being loaded.
static var _paths: Dictionary[StringName, String] = {}


## Null until everything has been loaded, and for a name that does not exist.
static func stream(kind: StringName) -> AudioStream:
	return _bank.get(kind) if is_complete() else null


## The ones that are not music.
static func sound(kind: StringName) -> AudioStreamWAV:
	return stream(kind) as AudioStreamWAV


static func is_complete() -> bool:
	return _paths.is_empty() and not _bank.is_empty()


static func start() -> void:
	if not _paths.is_empty() or is_complete():
		return
	for about: Array in [[SAMPLES, DEMO], [BAKED, OWN], [TRACKS, TRACK]] as Array[Array]:
		for kind: StringName in about[0]:
			_paths[kind] = (about[1] as String) % kind
			ResourceLoader.load_threaded_request(_paths[kind])


## Takes what is ready.
static func check() -> void:
	for kind: StringName in _paths.keys():
		if ResourceLoader.load_threaded_get_status(_paths[kind]) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_take(kind)


## Waits for whatever is left.
static func finish() -> void:
	for kind: StringName in _paths.keys():
		_take(kind)


static func _take(kind: StringName) -> void:
	_bank[kind] = ResourceLoader.load_threaded_get(_paths[kind])
	_paths.erase(kind)

class_name Score
extends RefCounted
## What sounds at each moment of the story, and in the endless mode what Tension asks for. A mood is a mix of layers; the steps and the
## shots of data/campaign_es.json choose one by their id. What a table does not mention
## goes on as it was.

## stream: its name in the bank of MusicDirector. speed: 0.5 is an octave lower and twice
## as long. bar and beats: of its rhythm, in seconds, at that speed; nothing for a pad.
## with: starts at the same point of its bar as that other layer.
const LAYERS: Dictionary[StringName, Dictionary] = {
	&"menu": {"stream": &"menu_music", "bar": 4.00157, "beats": 4},
	&"low": {"stream": &"level_low", "bar": 3.11835, "beats": 4},
	&"high": {"stream": &"level_high", "bar": 3.11835, "beats": 4},
	&"strings": {"stream": &"menu_strings", "bar": 4.00157, "beats": 4},
	&"return": {"stream": &"menu_return", "bar": 4.00157, "beats": 4},
	&"theme": {"stream": &"menu_theme", "bar": 4.00157, "beats": 4},
	&"memory": {"stream": &"menu_theme", "speed": 0.5},
	&"home": {"stream": &"pad_home"},
	&"home_c": {"stream": &"pad_home", "speed": 0.8909},
	&"echo": {"stream": &"pad_echo"},
	&"echoes": {"stream": &"pad_echo", "speed": 1.4983},
	&"bells": {"stream": &"bells"},
	&"level_pulse": {"stream": &"pulse_level", "bar": 3.11835, "beats": 4, "with": [&"low", &"high"]},
	&"menu_pulse": {"stream": &"pulse_menu", "bar": 4.00157, "beats": 4, "with": [&"strings", &"return", &"theme"]},
	# Of the endless mode, over the ones of their same bar.
	&"march": {"stream": &"march", "bar": 4.00157, "beats": 4, "with": [&"strings", &"return", &"theme"]},
	&"rush": {"stream": &"rush", "bar": 3.11835, "beats": 4, "with": [&"low", &"high"]},
	&"heart": {"stream": &"heart", "bar": 3.11835, "beats": 4, "with": [&"low", &"high"]},
	&"glass": {"stream": &"glass", "bar": 3.11835, "beats": 4, "with": [&"low", &"high"]},
}

## mix: volume of each layer in dB; the rest stop. cutoff: of the filter, in Hz. fade: in
## seconds. waits: until the next beat of what is playing.
const MOODS: Dictionary[StringName, Dictionary] = {
	&"silence": {"mix": {}, "fade": 1.6},
	## At once: someone has just gone quiet.
	&"hush": {"mix": {}, "fade": 0.35},
	&"menu": {"mix": {&"menu": -13.0}, "cutoff": 18000.0, "fade": 0.8},
	&"credits": {"mix": {&"menu": -11.0}, "cutoff": 18000.0, "fade": 0.8},
	&"title": {"mix": {&"home": -24.0}, "cutoff": 900.0, "fade": 1.2},
	## The dock: far machines and nobody.
	&"alone": {"mix": {&"home": -23.0, &"bells": -26.0}, "cutoff": 2600.0, "fade": 2.5},
	&"practice": {"mix": {&"home": -24.0, &"bells": -26.0, &"low": -21.0}, "cutoff": 700.0, "fade": 2.5},
	## ECO speaks. The voice of Meridiano gets exactly this one.
	&"eco": {"mix": {&"echo": -17.0}, "cutoff": 2200.0, "fade": 2.0},
	&"log": {"mix": {&"home": -20.0}, "cutoff": 1200.0, "fade": 2.0},
	&"danger": {"mix": {&"home": -22.0, &"low": -17.0}, "cutoff": 480.0, "fade": 1.2},
	&"first_fight": {"mix": {&"low": -11.0}, "cutoff": 3000.0, "fade": 0.6, "waits": true},
	&"fight_1": {"mix": {&"low": -10.0}, "cutoff": 4500.0, "fade": 0.5, "waits": true},
	&"fight_2": {"mix": {&"low": -9.5, &"level_pulse": -20.0}, "cutoff": 9000.0, "fade": 0.5, "waits": true},
	&"fight_3": {"mix": {&"high": -9.0, &"level_pulse": -18.0}, "cutoff": 18000.0, "fade": 0.5, "waits": true},
	&"fight_4": {"mix": {&"high": -8.0, &"level_pulse": -15.0}, "cutoff": 18000.0, "fade": 0.5, "waits": true},
	&"after": {"mix": {&"home": -20.0, &"high": -24.0}, "cutoff": 500.0, "fade": 2.0},
	## The theme of the menu, slow and far, as something that one no longer remembers.
	&"memory": {"mix": {&"memory": -15.0, &"home_c": -22.0}, "cutoff": 1500.0, "fade": 2.5},
	&"confession": {"mix": {&"echo": -16.0, &"memory": -23.0}, "cutoff": 1300.0, "fade": 2.5},
	&"guardian": {"mix": {&"strings": -20.0}, "cutoff": 320.0, "fade": 1.5},
	&"boss_1": {"mix": {&"strings": -12.0, &"menu_pulse": -21.0}, "cutoff": 5000.0, "fade": 0.4, "waits": true},
	&"boss_2": {"mix": {&"return": -11.0, &"menu_pulse": -18.0}, "cutoff": 18000.0, "fade": 0.4, "waits": true},
	&"boss_3": {"mix": {&"theme": -10.0, &"menu_pulse": -14.0}, "cutoff": 18000.0, "fade": 0.3, "waits": true},
	&"farewell": {"mix": {&"echo": -18.0}, "cutoff": 1000.0, "fade": 3.0},
	&"sunrise": {"mix": {&"memory": -14.0}, "cutoff": 2600.0, "fade": 3.5},
	&"escape": {"mix": {&"strings": -13.0, &"menu_pulse": -20.0}, "cutoff": 6000.0, "fade": 1.0},
	&"fall": {"mix": {&"memory": -12.0}, "cutoff": 4000.0, "fade": 1.5},
	&"answered": {"mix": {&"echo": -17.0, &"echoes": -21.0}, "cutoff": 3500.0, "fade": 1.5},
	## Out in the open, with nobody to hear anything.
	&"void": {"mix": {&"home_c": -25.0, &"bells": -27.0}, "cutoff": 1500.0, "fade": 2.5},
	&"call": {"mix": {&"home_c": -20.0}, "cutoff": 1500.0, "fade": 2.0},
	## Of the endless mode: see Tension. Nothing at all, not even the machines: only the robot.
	&"still": {"mix": {}, "fade": 0.3},
	&"calm": {"mix": {&"home": -20.0, &"low": -22.0}, "cutoff": 900.0, "fade": 1.8, "waits": true},
	## In the dark, one hears oneself.
	&"dark_1": {"mix": {&"echo": -18.0, &"heart": -13.0}, "cutoff": 1100.0, "fade": 1.0, "waits": true},
	&"dark_2": {"mix": {&"low": -13.0, &"echo": -20.0, &"heart": -10.0}, "cutoff": 1600.0, "fade": 1.0, "waits": true},
	&"float_1": {"mix": {&"low": -15.0, &"home": -21.0, &"glass": -21.0}, "cutoff": 2600.0, "fade": 1.0, "waits": true},
	&"float_2": {"mix": {&"low": -11.0, &"home": -22.0, &"glass": -18.0}, "cutoff": 5000.0, "fade": 1.0, "waits": true},
	&"swarm_1": {"mix": {&"low": -11.0, &"rush": -15.0}, "cutoff": 9000.0, "fade": 0.5, "waits": true},
	&"swarm_2": {"mix": {&"high": -9.5, &"rush": -12.0}, "cutoff": 18000.0, "fade": 0.5, "waits": true},
	&"colossus_1": {"mix": {&"strings": -14.0, &"march": -11.0}, "cutoff": 7000.0, "fade": 0.4, "waits": true},
	&"colossus_2": {"mix": {&"return": -11.5, &"march": -8.5, &"menu_pulse": -19.0}, "cutoff": 18000.0, "fade": 0.4, "waits": true},
}

const STEPS: Dictionary[StringName, StringName] = {
	&"wake": &"silence",
	&"hello": &"eco",
	&"training": &"practice",
	&"meet": &"practice",
	&"contact": &"alone",
	&"dock_first": &"first_fight",
	&"farewell": &"hush",
	&"farewell_after": &"hush",
	&"first_log": &"log",
	&"dock_guard": &"first_fight",
	&"leave_dock": &"eco",
	&"hangar_arrival": &"alone",
	&"hangar_search": &"alone",
	&"tow_container": &"practice",
	&"tow_engine_1": &"practice",
	&"hangar_1": &"fight_1",
	&"tow_engine_2": &"practice",
	&"hangar_2": &"fight_1",
	&"upgrade_hangar": &"after",
	&"hangar_ready": &"eco",
	&"seat": &"hush",
	&"seat_after": &"hush",
	&"hangar_lane": &"eco",
	# Only what creaks.
	&"hangar_line": &"silence",
	&"hangar_back": &"log",
	&"deck_arrival": &"alone",
	&"cargo_1": &"fight_1",
	&"upgrade_1": &"after",
	&"second_log": &"log",
	&"cargo_2": &"fight_2",
	&"suspicion": &"hush",
	&"suspicion_after": &"hush",
	&"third_log": &"log",
	&"upgrade_2": &"after",
	# Nothing of ECO, not even its instrument.
	&"cargo_mute": &"danger",
	&"truce": &"alone",
	&"admission": &"confession",
	&"cargo_3": &"fight_3",
	&"upgrade_3": &"silence",
	&"deck_door": &"alone",
	&"plaza_arrival": &"alone",
	&"plaza_uncover": &"alone",
	&"plaza_street": &"log",
	&"plaza_row": &"fight_1",
	&"plaza_house": &"alone",
	&"bees": &"memory",
	&"plaza_dawn": &"sunrise",
	&"plaza_1": &"fight_2",
	&"upgrade_plaza": &"after",
	&"plaza_water": &"sunrise",
	&"house_41": &"memory",
	&"plaza_out": &"alone",
	&"roof_lock": &"silence",
	&"leap_out": &"void",
	&"roof_chairs": &"log",
	&"roof_plate": &"hush",
	&"name": &"hush",
	&"roof_salute": &"silence",
	&"roof_1": &"fight_3",
	&"leap_back_1": &"void",
	&"roof_2": &"fight_3",
	&"leap_back_2": &"void",
	&"roof_3": &"fight_4",
	&"leap_home": &"void",
	&"roof_voice": &"eco",
	&"door_walk": &"alone",
	&"door_guard": &"fight_3",
	&"door_tag": &"alone",
	&"truth": &"memory",
	&"door_silence": &"hush",
	&"confession": &"confession",
	# Only the heart of the reactor.
	&"core_arrival": &"silence",
	&"round": &"farewell",
	&"guardian_talk": &"guardian",
	&"guardian": &"boss_1",
	&"guardian_falls": &"silence",
	&"last_talk": &"farewell",
	&"final_choice": &"silence",
	&"close_shift": &"farewell",
	&"open_locks": &"farewell",
	&"ending_close": &"farewell",
	&"close_walk": &"silence",
	&"close_ship": &"sunrise",
	&"cage_opened": &"escape",
	&"release_run": &"escape",
	&"ending_release": &"escape",
	&"credits": &"credits",
	&"epilogue": &"silence",
}

## Of the waves of a combat after the first one, and of the phases of the guardian.
const WAVES: Dictionary[StringName, Array] = {
	&"cargo_1": [&"fight_2"],
	&"cargo_2": [&"fight_3"],
	&"cargo_3": [&"fight_4"],
	&"hangar_2": [&"fight_1", &"fight_2"],
	&"dock_guard": [&"first_fight", &"fight_1"],
	&"cargo_mute": [&"danger", &"fight_2"],
	&"plaza_row": [&"fight_1", &"fight_2"],
	&"plaza_1": [&"fight_3", &"fight_3"],
	&"door_guard": [&"fight_3", &"fight_4"],
	&"roof_1": [&"fight_4"],
	&"roof_2": [&"fight_4"],
	&"guardian": [&"boss_2", &"boss_3"],
}

## Once a combat is won. From the second one of the deck on, they leave a silence.
const CLEARED: Dictionary[StringName, StringName] = {
	&"dock_first": &"alone",
	&"cargo_1": &"after",
	&"cargo_2": &"hush",
	&"cargo_3": &"hush",
	&"hangar_1": &"alone",
	&"hangar_2": &"after",
	&"dock_guard": &"alone",
	&"cargo_mute": &"hush",
	&"plaza_row": &"alone",
	&"plaza_1": &"after",
	&"door_guard": &"hush",
	&"roof_1": &"hush",
	&"roof_2": &"hush",
	&"roof_3": &"hush",
	&"guardian": &"hush",
}

## By step and shot.
const SHOTS: Dictionary[StringName, StringName] = {
	&"wake/dock_alarm": &"alone",
	&"wake/vega_wakes": &"eco",
	&"truth/deck_black_hole": &"hush",
	&"core_arrival/guardian_rises": &"guardian",
	&"ending_close/reactor_dims": &"silence",
	&"close_ship/vega_window": &"farewell",
	&"ending_release/station_falls": &"fall",
	&"ending_release/black_hole_close": &"answered",
	&"ending_release/rescue_ship": &"sunrise",
	&"epilogue/vega_back": &"call",
	&"epilogue/black_hole_close": &"eco",
	&"epilogue/vega_window": &"hush",
	&"epilogue/ship_vega": &"hush",
}

## What is heard when something changes in a place: the sound, how loud and at which pitch. What
## happens out in the open is hardly heard: only what comes through the floor.
const ACT_SOUNDS: Dictionary[StringName, Array] = {
	&"engine_on": [&"core", -12.0, 0.8],
	&"ship_ready": [&"door", -11.0, 1.2],
	&"uncover": [&"blanket", -9.0, 1.0],
	&"open_41": [&"door", -11.0, 1.1],
	&"bees_home": [&"goal", -14.0, 1.2],
	&"lock_opens": [&"air_out", -10.0, 1.0],
	&"lock_air": [&"air_in", -8.0, 1.0],
	&"take_tag": [&"clink", -15.0, 1.1],
	&"take_plate": [&"clink", -13.0, 0.8],
	&"out_falls": [&"floor_breaks", -13.0, 0.85],
}

## The same for a circle that is stepped on, by its step and its place in it, from 0.
const MARK_SOUNDS: Dictionary[StringName, Array] = {
	&"plaza_water/0": [&"water_take", -13.0, 1.0],
	&"plaza_water/1": [&"water_pour", -14.0, 1.0],
}

## A sound for some shots: its name, volume in dB and speed.
const SHOT_SOUNDS: Dictionary[StringName, Array] = {
	&"wake/dock_alarm": [&"klaxon", -13.0, 1.0],
	&"wake/vega_wakes": [&"servo", -11.0, 0.8],
	&"wake/vega_glove": [&"absorb", -11.0, 0.5],
	&"farewell_after/dock_door": [&"klaxon", -16.0, 1.0],
	&"suspicion_after/deck_vega": [&"servo", -11.0, 0.8],
	&"leave_dock/dock_exit": [&"door", -9.0, 0.9],
	&"truth/reactor_door": [&"door", -10.0, 0.75],
	&"core_arrival/reactor_wide": [&"door", -11.0, 0.6],
	&"core_arrival/guardian_rises": [&"roar", -10.0, 0.8],
	&"hangar_arrival/hangar_mouth": [&"door", -10.0, 0.7],
	&"plaza_arrival/plaza_street_view": [&"door", -10.0, 0.8],
	&"ending_close/glove_in_cage": [&"servo", -9.0, 0.7],
	&"ending_close/reactor_dims": [&"cage_close", -12.0, 0.8],
	&"cage_opened/cage_opens": [&"door", -9.0, 0.7],
	&"cage_opened/reactor_free": [&"cage_open", -11.0, 0.9],
	&"ending_release/capsule_leaves": [&"launch", -10.0, 0.45],
	&"ending_release/station_falls": [&"cage_close", -13.0, 0.5],
	&"epilogue/glove_in_cage": [&"motif", -17.0, 1.335],
	&"epilogue/glove_glow": [&"motif", -17.0, 1.335],
}

## The heart of the reactor, which is ECO, from 0 to 1.
const CORE: Dictionary[StringName, float] = {
	&"ending_close/reactor_dims": 0.4,
	&"ending_close/reactor_dark": 0.0,
	&"epilogue/reactor_dark": 0.0,
	&"epilogue/sentinel_visits": 0.0,
	&"cage_opened/cage_opens": 1.4,
	&"cage_opened/reactor_free": 1.6,
}
## Who says «buenos días» as VEGA-7 taught ECO. The ones who only tell about it do not.
const GREETERS: Array[StringName] = [&"eco", &"vega", &"voice"]
const GREETING: String = "story.greeting"


## The motif for a line, or nothing. When it is VEGA-7 who says it, it gets its last note.
static func motif_for(speaker: StringName, text: String) -> StringName:
	if speaker not in GREETERS or not Texts.of(text).to_lower().contains(Texts.of(GREETING)):
		return &""
	return &"motif_home" if speaker == &"vega" else &"motif"

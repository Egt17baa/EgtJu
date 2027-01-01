class_name AudioMix
extends RefCounted
## The buses, and how loud each one is. Everything goes through Master, whose limiter
## and volume belong to Settings. The ones here:
## - Music, behind a filter that closes when the story comes closer.
## - Effects, what happens in the place, held by a compressor and with a bit of its echo.
## - Voice, what the characters say. Each recorded one goes through where it is heard: Radio, Near...
## - Interface, the menus.
## - Blows, what the player takes. The music and the effects step aside for as long as it
##   lasts: the audio thread does it, as the ear would notice the steps of a frame.

const MUSIC: StringName = &"Music"
const EFFECTS: StringName = &"Effects"
const VOICE: StringName = &"Voice"
## What is said behind something thick. It goes into the one of the voices.
const MUFFLED: StringName = &"Muffled"
const MUFFLED_HZ: float = 520.0
## Where the recorded voices are heard, all into the one of the voices, and all light: the words come first.
## The loudspeakers of the station.
const RADIO: StringName = &"Radio"
## The loudspeaker of the place where ECO is.
const NEAR: StringName = &"Near"
## Behind something thick, as MUFFLED, but whole words have to be understood.
const COVERED: StringName = &"Covered"
const METAL: StringName = &"Metal"
const GIANT: StringName = &"Giant"
## An old recording.
const TAPE: StringName = &"Tape"
## What comes down the cable of the roof.
const CABLE: StringName = &"Cable"
const INTERFACE: StringName = &"Interface"
const BLOWS: StringName = &"Blows"
## The shots, away from the compressor of the effects: it would flatten them against the
## warnings.
const SHOTS: StringName = &"Shots"
## The warning of the vortex that is about to burst. The rest steps aside, a little, for as long as each pulse.
const PULSE: StringName = &"Pulse"
## Those of the enemies about to attack: like the effects, but they step aside for no pulse, and have no echo.
const WARNINGS: StringName = &"Warnings"
## Of each one with the settings at their most: a crowded fight comes to about -16 LUFS,
## and the limiter only touches its worst blows.
const LEVELS: Dictionary[StringName, float] = {MUSIC: 6.0, EFFECTS: 5.0, VOICE: 5.0, INTERFACE: 5.0, BLOWS: 4.0,
		SHOTS: 2.0, PULSE: 5.0, WARNINGS: 5.0}
## With nothing to cut.
const OPEN_HZ: float = 18000.0
## Quieter than everything: this is off.
const SILENCE_DB: float = -60.0
## Changing what the audio thread is using on every frame can crash the engine, so
## volumes move in steps, too small to be heard.
const STEP_DB: float = 0.1
## How much of the echo of the place the voices that come from it have: the words come first.
const VOICE_ECHO: float = 0.35

static var _filter: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
static var _reverb: AudioEffectReverb = AudioEffectReverb.new()
## The same room, for the recorded voices that are in it. Whoever does not speak costs nothing.
static var _voice_room: AudioEffectReverb = AudioEffectReverb.new()
## How much lower the music is while someone talks.
static var _duck_db: float = 0.0
## And the effects.
static var _effects_duck_db: float = 0.0


## Only the first time.
static func build() -> void:
	if AudioServer.get_bus_index(MUSIC) != -1:
		return
	for bus: StringName in [MUSIC, EFFECTS, VOICE, INTERFACE, BLOWS, SHOTS, PULSE, WARNINGS] as Array[StringName]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, &"Master")
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, MUFFLED)
	AudioServer.set_bus_send(AudioServer.bus_count - 1, VOICE)
	var cloth: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
	cloth.cutoff_hz = MUFFLED_HZ
	AudioServer.add_bus_effect(AudioServer.bus_count - 1, cloth)
	_build_voices()
	_filter.cutoff_hz = OPEN_HZ
	_filter.resonance = 0.5
	AudioServer.add_bus_effect(AudioServer.get_bus_index(MUSIC), _filter)
	var compressor: AudioEffectCompressor = AudioEffectCompressor.new()
	compressor.threshold = -15.0
	compressor.ratio = 3.5
	compressor.attack_us = 4000.0
	compressor.release_ms = 160.0
	set_room(Rooms.of(&""), 0.0)
	AudioServer.add_bus_effect(AudioServer.get_bus_index(EFFECTS), _reverb)
	for bus: StringName in [EFFECTS, WARNINGS] as Array[StringName]:
		AudioServer.add_bus_effect(AudioServer.get_bus_index(bus), compressor)
	for bus: StringName in [MUSIC, EFFECTS, WARNINGS] as Array[StringName]:
		AudioServer.add_bus_effect(AudioServer.get_bus_index(bus), _step_aside())
	for bus: StringName in [MUSIC, EFFECTS, BLOWS, SHOTS] as Array[StringName]:
		AudioServer.add_bus_effect(AudioServer.get_bus_index(bus), _give_way())
	Settings.changed.connect(apply_settings)
	apply_settings()


static func apply_settings() -> void:
	_set_bus(MUSIC, linear_to_db(maxf(Settings.data.music_volume, 0.001)) + _duck_db)
	_set_bus(EFFECTS, _effects_duck_db)
	_set_bus(INTERFACE, 0.0)
	_set_bus(BLOWS, 0.0)
	_set_bus(PULSE, 0.0)
	_set_bus(SHOTS, _effects_duck_db)
	_set_bus(WARNINGS, _effects_duck_db)
	_set_bus(VOICE, linear_to_db(maxf(Settings.data.voice_volume, 0.001)))
	AudioServer.set_bus_mute(AudioServer.get_bus_index(MUSIC), Settings.data.music_volume <= 0.0)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(VOICE), Settings.data.voice_volume <= 0.0)


static func set_duck(db: float) -> void:
	if db != _duck_db and (absf(db - _duck_db) >= STEP_DB or db == 0.0):
		_duck_db = db
		apply_settings()


## The same for what happens in the place. What the player takes stays as it is.
static func set_effects_duck(db: float) -> void:
	if db != _effects_duck_db and (absf(db - _effects_duck_db) >= STEP_DB or db == 0.0):
		_effects_duck_db = db
		apply_settings()


static func set_cutoff(hz: float) -> void:
	# A difference of less than a fiftieth is not heard.
	if absf(hz - _filter.cutoff_hz) > _filter.cutoff_hz * 0.02:
		_filter.cutoff_hz = hz


## How a place answers, and how much, from 0. Only on entering it: see STEP_DB.
static func set_room(room: Rooms.Room, amount: float) -> void:
	for reverb: AudioEffectReverb in [_reverb, _voice_room] as Array[AudioEffectReverb]:
		reverb.room_size = room.size
		reverb.damping = room.damping
		reverb.predelay_msec = room.first_ms
		reverb.predelay_feedback = room.again
		reverb.hipass = room.thin
		reverb.spread = room.spread
		reverb.dry = 1.0
	_reverb.wet = amount
	_voice_room.wet = amount * VOICE_ECHO
	# The bass of a voice in a room is only mud.
	_voice_room.hipass = maxf(room.thin, 0.25)


## The peak of the loudest of some buses now, in dB.
static func loudness(buses: Array[StringName]) -> float:
	var most: float = SILENCE_DB
	for bus: StringName in buses:
		var index: int = AudioServer.get_bus_index(bus)
		most = maxf(most, AudioServer.get_bus_peak_volume_left_db(index, 0))
		most = maxf(most, AudioServer.get_bus_peak_volume_right_db(index, 0))
	return most


## For what is playing.
static func set_volume(player: Node, volume_db: float) -> void:
	var before: float = player.get(&"volume_db")
	if absf(volume_db - before) > STEP_DB:
		player.set(&"volume_db", volume_db)


static func _build_voices() -> void:
	_add_voice(RADIO, [_cut_below(260.0), _cut_above(5200.0), _room(0.25, 0.04), _voice_room])
	_add_voice(NEAR, [_cut_below(110.0), _cut_above(9500.0), _voice_room])
	_add_voice(COVERED, [_cut_above(1500.0), _voice_room])
	_add_voice(METAL, [_cut_below(150.0), _echo(9.0, -9.0), _voice_room])
	# It talks over the loudest music of all, and its chest is a room too.
	_add_voice(GIANT, [_room(0.85, 0.07), _voice_room], 2.0)
	# What these two take away, in volume, they give back.
	_add_voice(TAPE, [_cut_below(340.0), _cut_above(4300.0)], 1.5)
	_add_voice(CABLE, [_cut_below(380.0), _cut_above(3800.0), _echo(95.0, -17.0)], 2.0)


static func _add_voice(bus: StringName, effects: Array[AudioEffect], volume_db: float = 0.0) -> void:
	AudioServer.add_bus()
	var index: int = AudioServer.bus_count - 1
	AudioServer.set_bus_volume_db(index, volume_db)
	AudioServer.set_bus_name(index, bus)
	AudioServer.set_bus_send(index, VOICE)
	for effect: AudioEffect in effects:
		AudioServer.add_bus_effect(index, effect)


static func _cut_below(hz: float) -> AudioEffect:
	var made: AudioEffectHighPassFilter = AudioEffectHighPassFilter.new()
	made.cutoff_hz = hz
	made.db = AudioEffectFilter.FILTER_12DB
	return made


static func _cut_above(hz: float) -> AudioEffect:
	var made: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
	made.cutoff_hz = hz
	made.db = AudioEffectFilter.FILTER_12DB
	return made


static func _room(room_size: float, wet: float) -> AudioEffect:
	var made: AudioEffectReverb = AudioEffectReverb.new()
	made.room_size = room_size
	made.damping = 0.6
	made.hipass = 0.2
	made.wet = wet
	made.dry = 1.0
	return made


## One, so soon after that it is not heard as another, or far enough to be one.
static func _echo(milliseconds: float, level_db: float) -> AudioEffect:
	var made: AudioEffectDelay = AudioEffectDelay.new()
	made.dry = 1.0
	made.tap1_delay_ms = milliseconds
	made.tap1_level_db = level_db
	made.tap1_pan = 0.0
	made.tap2_active = false
	made.feedback_active = false
	return made


## Turns a bus down while there is something in the one of the blows.
static func _step_aside() -> AudioEffectCompressor:
	var made: AudioEffectCompressor = AudioEffectCompressor.new()
	made.sidechain = BLOWS
	made.threshold = -26.0
	made.ratio = 2.5
	made.attack_us = 1500.0
	made.release_ms = 220.0
	return made


## The same for the pulse of the overload, but hardly: a few dB when it has to be loud, nothing when it is soft.
static func _give_way() -> AudioEffectCompressor:
	var made: AudioEffectCompressor = AudioEffectCompressor.new()
	made.sidechain = PULSE
	made.threshold = -30.0
	made.ratio = 1.4
	made.attack_us = 15000.0
	made.release_ms = 180.0
	return made


static func _set_bus(bus: StringName, volume_db: float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), LEVELS[bus] + volume_db)

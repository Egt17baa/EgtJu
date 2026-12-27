class_name AudioMix
extends RefCounted
## The buses, and how loud each one is. Everything goes through Master, whose limiter
## and volume belong to Settings. The ones here:
## - Music, behind a filter that closes when the story comes closer.
## - Effects, what happens in the place, held by a compressor and with a bit of its echo.
## - Voice, the syllables of the characters.
## - Interface, the menus.
## - Blows, what the player takes. The music and the effects step aside for as long as it
##   lasts: the audio thread does it, as the ear would notice the steps of a frame.

const MUSIC: StringName = &"Music"
const EFFECTS: StringName = &"Effects"
const VOICE: StringName = &"Voice"
## What is said behind something thick. It goes into the one of the voices.
const MUFFLED: StringName = &"Muffled"
const MUFFLED_HZ: float = 520.0
const INTERFACE: StringName = &"Interface"
const BLOWS: StringName = &"Blows"
## The shots, away from the compressor of the effects: it would flatten them against the
## warnings.
const SHOTS: StringName = &"Shots"
## Of each one with the settings at their most: a crowded fight comes to about -16 LUFS,
## and the limiter only touches its worst blows.
const LEVELS: Dictionary[StringName, float] = {MUSIC: 6.0, EFFECTS: 5.0, VOICE: 5.0, INTERFACE: 5.0, BLOWS: 4.0,
		SHOTS: 2.0}
## With nothing to cut.
const OPEN_HZ: float = 18000.0
## Quieter than everything: this is off.
const SILENCE_DB: float = -60.0
## Changing what the audio thread is using on every frame can crash the engine, so
## volumes move in steps, too small to be heard.
const STEP_DB: float = 0.1

static var _filter: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
static var _reverb: AudioEffectReverb = AudioEffectReverb.new()
## How much lower the music is while someone talks.
static var _duck_db: float = 0.0


## Only the first time.
static func build() -> void:
	if AudioServer.get_bus_index(MUSIC) != -1:
		return
	for bus: StringName in [MUSIC, EFFECTS, VOICE, INTERFACE, BLOWS, SHOTS] as Array[StringName]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, &"Master")
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, MUFFLED)
	AudioServer.set_bus_send(AudioServer.bus_count - 1, VOICE)
	var cloth: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
	cloth.cutoff_hz = MUFFLED_HZ
	AudioServer.add_bus_effect(AudioServer.bus_count - 1, cloth)
	_filter.cutoff_hz = OPEN_HZ
	_filter.resonance = 0.5
	AudioServer.add_bus_effect(AudioServer.get_bus_index(MUSIC), _filter)
	var compressor: AudioEffectCompressor = AudioEffectCompressor.new()
	compressor.threshold = -15.0
	compressor.ratio = 3.5
	compressor.attack_us = 4000.0
	compressor.release_ms = 160.0
	_reverb.room_size = 0.72
	_reverb.damping = 0.6
	_reverb.spread = 0.8
	_reverb.hipass = 0.25
	_reverb.wet = 0.0
	_reverb.dry = 1.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index(EFFECTS), _reverb)
	AudioServer.add_bus_effect(AudioServer.get_bus_index(EFFECTS), compressor)
	for bus: StringName in [MUSIC, EFFECTS] as Array[StringName]:
		AudioServer.add_bus_effect(AudioServer.get_bus_index(bus), _step_aside())
	Settings.changed.connect(apply_settings)
	apply_settings()


static func apply_settings() -> void:
	_set_bus(MUSIC, linear_to_db(maxf(Settings.data.music_volume, 0.001)) + _duck_db)
	_set_bus(EFFECTS, 0.0)
	_set_bus(INTERFACE, 0.0)
	_set_bus(BLOWS, 0.0)
	_set_bus(SHOTS, 0.0)
	_set_bus(VOICE, linear_to_db(maxf(Settings.data.voice_volume, 0.001)))
	AudioServer.set_bus_mute(AudioServer.get_bus_index(MUSIC), Settings.data.music_volume <= 0.0)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(VOICE), Settings.data.voice_volume <= 0.0)


static func set_duck(db: float) -> void:
	if db != _duck_db and (absf(db - _duck_db) >= STEP_DB or db == 0.0):
		_duck_db = db
		apply_settings()


static func set_cutoff(hz: float) -> void:
	# A difference of less than a fiftieth is not heard.
	if absf(hz - _filter.cutoff_hz) > _filter.cutoff_hz * 0.02:
		_filter.cutoff_hz = hz


## How much a place answers, from 0.
static func set_echo(amount: float) -> void:
	_reverb.wet = amount


## For what is playing.
static func set_volume(player: Node, volume_db: float) -> void:
	var before: float = player.get(&"volume_db")
	if absf(volume_db - before) > STEP_DB:
		player.set(&"volume_db", volume_db)


## Turns a bus down while there is something in the one of the blows.
static func _step_aside() -> AudioEffectCompressor:
	var made: AudioEffectCompressor = AudioEffectCompressor.new()
	made.sidechain = BLOWS
	made.threshold = -26.0
	made.ratio = 2.5
	made.attack_us = 1500.0
	made.release_ms = 220.0
	return made


static func _set_bus(bus: StringName, volume_db: float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), LEVELS[bus] + volume_db)

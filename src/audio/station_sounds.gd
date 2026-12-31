class_name StationSounds
extends Node3D
## What the living station sounds like: the generator that takes scrap, wakes up, runs and lets go, and what the system of
## the place does. It only listens to Station. While it works, the machines of the place work harder too.

## In dB. The loop is heard for as long as it runs: under everything that warns.
const FEED_DB: float = -8.0
const START_DB: float = -2.0
const STOP_DB: float = -7.5
const LOOP_DB: float = -15.0
const ARC_DB: float = -2.0
const PULSE_DB: float = -7.0
const REPAIR_DB: float = -19.0
const DROP_DB: float = -9.0
## Of what it takes, from empty to full.
const FEED_PITCH: Vector2 = Vector2(0.85, 1.4)
## From how far on the loop fades, in metres.
const LOOP_NEAR: float = 6.0
## It comes in once the start has said that it runs, in seconds, and goes away with this.
const LOOP_AFTER: float = 1.1
const LOOP_RATE: Vector2 = Vector2(0.9, 2.5)
## With less than this left, the wheel begins to tire, down to that pitch.
const TIRED: float = 0.15
const TIRED_PITCH: float = 0.82
## Between two sounds of the repair, while it mends.
const REPAIR_SECONDS: float = 4.5
## What the machines of a place that runs work, and as always. See AudioDirector.set_system().
const POWERED: float = 2.0
const USUAL: float = 1.0
const LEAST: float = 0.004

var station: Station
var session: GameSession
var audio: AudioDirector

var _loop: AudioStreamPlayer3D = AudioDirector.create_voice()
var _level: float = 0.0
var _wait: float = 0.0
var _repair_time: float = 0.0


func _ready() -> void:
	_loop.unit_size = LOOP_NEAR
	_loop.max_db = LOOP_DB
	add_child(_loop)
	audio.follow(_loop)
	station.fed_piece.connect(_on_fed_piece)
	station.grid.started.connect(_on_started)
	station.grid.stopped.connect(func(_place: StringName) -> void: _play(&"gen_stop", _machine(), STOP_DB))
	station.powered.connect(func(place: StringName) -> void: audio.set_system(place, POWERED))
	station.unpowered.connect(func(place: StringName) -> void: audio.set_system(place, USUAL))
	station.arc_struck.connect(func(from: Vector3, _to: Vector3) -> void: audio.play(&"gen_arc", from, ARC_DB))
	station.pulsed.connect(func(at: Vector3, _radius: float) -> void: audio.play(&"gen_pulse", at, PULSE_DB))
	# Several come at once, and are heard as one.
	station.delivered.connect(func(at: Vector3) -> void: audio.play(&"gen_drop", at + Vector3.UP * 3.0, DROP_DB))
	session.restarted.connect(_on_restarted)


func _process(delta: float) -> void:
	_sound_loop(RealTime.of(delta))
	_sound_repair(delta)


func _sound_loop(real: float) -> void:
	_wait = maxf(_wait - real, 0.0)
	var is_wanted: bool = station.is_on and _wait <= 0.0 and not session.is_over and not audio.is_hushed()
	_level = move_toward(_level, 1.0 if is_wanted else 0.0, real * (LOOP_RATE.x if is_wanted else LOOP_RATE.y))
	if _level <= LEAST or station.place.is_empty():
		_level = 0.0
		if _loop.playing:
			_loop.stop()
		return
	_loop.global_position = _machine()
	if not _loop.playing:
		_loop.stream = SoundBank.sound(&"gen_loop")
		if _loop.stream == null:
			return
		_loop.volume_db = AudioMix.SILENCE_DB
		_loop.play()
		audio.is_fuller = true
	AudioMix.set_volume(_loop, LOOP_DB + linear_to_db(maxf(_level, 0.001)))
	var left: float = station.grid.charge(station.place)
	_loop.pitch_scale = lerpf(TIRED_PITCH, 1.0, minf(left / TIRED, 1.0)) * AudioDirector.tempo()


func _sound_repair(delta: float) -> void:
	_repair_time = maxf(_repair_time - delta, 0.0)
	if _repair_time <= 0.0 and station.is_mending():
		_repair_time = REPAIR_SECONDS
		_play(&"gen_repair", session.player.vortex_center(), REPAIR_DB)


func _on_fed_piece(_at: Vector3, charge: float) -> void:
	_play(&"gen_feed", _machine(), FEED_DB, lerpf(FEED_PITCH.x, FEED_PITCH.y, charge))


func _on_started(_place: StringName) -> void:
	_wait = LOOP_AFTER
	_play(&"gen_start", _machine(), START_DB)


## It is told again: with each run, the machines work as always.
func _on_restarted() -> void:
	_level = 0.0
	_loop.stop()
	_repair_time = 0.0
	if station.is_on:
		audio.set_system(station.place, POWERED)


## Always with its own pitch: these are notes.
func _play(kind: StringName, at: Vector3, volume_db: float, pitch: float = 1.0) -> void:
	var voice: AudioStreamPlayer3D = audio.play(kind, at, volume_db, 1.0, true)
	if voice != null:
		voice.pitch_scale = pitch * AudioDirector.tempo()


func _machine() -> Vector3:
	return station.generator.global_transform * Generator.MOUTH

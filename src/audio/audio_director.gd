class_name AudioDirector
extends Node3D
## Gives each event its sound. It only listens to the game. The sounds are made in
## another thread during the first moments, and kept for as long as the app runs.
## The players pause along with the world.

const VOICES: int = 12
## A sound does not start again before this, in milliseconds of real time: many at
## once are only louder.
const LEAST_GAP: int = 45
## Room for several at once. The limiter of Settings takes care of the rest.
const LEVEL_DB: float = -3.0
const PITCH_SPREAD: float = 0.09
const AMBIENT_DB: float = -17.0
const HUM_DB: float = -13.0
## Interval between warnings when overloaded: at the beginning and at the end.
const WARNING_SECONDS: Vector2 = Vector2(0.42, 0.16)
## Quieter than everything: this is off.
const SILENCE_DB: float = -60.0
## Smaller changes of volume are not worth it, nor heard.
const VOLUME_STEP_DB: float = 0.1

static var _bank: Dictionary[StringName, AudioStreamWAV] = {}
static var _task: int = -1
static var _is_quitting: bool = false

var session: GameSession
var player: Player
var vortex: Vortex

## The one that started the longest ago comes first.
var _voices: Array[AudioStreamPlayer3D] = []
var _last_played: Dictionary[StringName, int] = {}
var _ambient: AudioStreamPlayer = AudioStreamPlayer.new()
## The same loop, higher: the voice of the vortex, which rises with the load.
var _hum: AudioStreamPlayer = AudioStreamPlayer.new()
var _ambient_db: float = SILENCE_DB
var _pull: float = 0.0
var _warning_time: float = 0.0


func _ready() -> void:
	_is_quitting = false
	if _bank.size() < Synth.SECONDS.size() and _task == -1:
		_task = WorkerThreadPool.add_task(_render_all, false, "Synth")
	for i: int in VOICES:
		var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		voice.unit_size = 14.0
		voice.max_db = LEVEL_DB
		voice.panning_strength = 0.6
		voice.attenuation_filter_db = 0.0
		add_child(voice)
		_voices.append(voice)
	for loop: AudioStreamPlayer in [_ambient, _hum] as Array[AudioStreamPlayer]:
		loop.volume_db = SILENCE_DB
		add_child(loop)
	vortex.absorbed.connect(_on_absorbed)
	vortex.launched.connect(_on_launched)
	vortex.shielded.connect(func(at: Vector3) -> void: play(&"impact", at, -5.0, 1.5))
	vortex.overloaded.connect(func(at: Vector3) -> void: play(&"burst", at, 3.0))
	session.enemy_killed.connect(_on_enemy_killed)
	session.player_hurt.connect(_on_player_hurt)
	session.game_over.connect(func(_score: int, _best: int) -> void: play(&"burst", player.global_position, 2.0, 0.7))
	session.restarted.connect(stop_all)


func _exit_tree() -> void:
	# The engine must not close with the thread at work.
	if _task != -1:
		_is_quitting = true
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _process(delta: float) -> void:
	if _task != -1 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	if not _ambient.playing and _bank.has(Synth.LOOP):
		_ambient.stream = _bank[Synth.LOOP]
		_hum.stream = _bank[Synth.LOOP]
		_ambient.play()
		_hum.play()
	var smoothing: float = 1.0 - exp(-6.0 * delta)
	var ratio: float = minf(vortex.model.load_ratio(), 1.3)
	_pull = lerpf(_pull, 1.0 if player.intent.absorb and not session.is_over else ratio * 0.35, smoothing)
	# Everything sounds deeper in slow motion.
	var tempo: float = lerpf(0.55, 1.0, Engine.time_scale)
	_ambient_db = lerpf(_ambient_db, AMBIENT_DB, smoothing * 0.3)
	_set_volume(_ambient, _ambient_db)
	_ambient.pitch_scale = tempo
	_set_volume(_hum, linear_to_db(maxf(_pull * db_to_linear(HUM_DB), 0.001)))
	_hum.pitch_scale = (1.8 + ratio * 1.6) * tempo
	_warn(delta)


## Null while it is still being made.
static func sound(kind: StringName) -> AudioStreamWAV:
	return _bank.get(kind)


## Plays it somewhere, each time at a slightly different pitch. With no free voice
## it takes the one that has been playing the longest.
func play(kind: StringName, at: Vector3, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var now: int = Time.get_ticks_msec()
	if not _bank.has(kind) or now - _last_played.get(kind, -LEAST_GAP) < LEAST_GAP:
		return
	_last_played[kind] = now
	var place: int = maxi(_voices.find_custom(
			func(one: AudioStreamPlayer3D) -> bool: return not one.playing), 0)
	var voice: AudioStreamPlayer3D = _voices.pop_at(place)
	_voices.append(voice)
	voice.stream = _bank[kind]
	voice.global_position = at
	voice.volume_db = volume_db + LEVEL_DB
	voice.pitch_scale = pitch * randf_range(1.0 - PITCH_SPREAD, 1.0 + PITCH_SPREAD) \
			* lerpf(0.6, 1.0, Engine.time_scale)
	voice.play()


func stop_all() -> void:
	for voice: AudioStreamPlayer3D in _voices:
		voice.stop()
	_pull = 0.0
	_warning_time = 0.0


## Changing the volume of what is playing on every frame can crash the audio thread of
## the engine, so it moves in steps, and stops within one of where it was going.
func _set_volume(loop: AudioStreamPlayer, volume_db: float) -> void:
	if absf(volume_db - loop.volume_db) > VOLUME_STEP_DB:
		loop.volume_db = volume_db


func _warn(delta: float) -> void:
	if vortex.model.load_ratio() <= 1.0 or session.is_over:
		_warning_time = 0.0
		return
	_warning_time -= delta
	if _warning_time <= 0.0:
		var progress: float = vortex.model.overload_progress()
		_warning_time = lerpf(WARNING_SECONDS.x, WARNING_SECONDS.y, progress)
		play(&"overload", vortex.global_position, -4.0, 1.0 + progress * 0.35)


func _on_absorbed(_piece: Debris) -> void:
	# The fuller, the higher: the ear knows how close the overload is.
	play(&"absorb", vortex.global_position, -5.0, 0.75 + 0.7 * minf(vortex.model.load_ratio(), 1.2))


func _on_launched(piece: Debris) -> void:
	play(&"launch", piece.global_position, -3.0, 1.25 - piece.mass_value * 0.022)
	# The same piece can be launched many times.
	if not piece.impacted.is_connected(_on_impacted):
		piece.impacted.connect(_on_impacted)


func _on_impacted(piece: Debris, _target: Node3D, at: Vector3) -> void:
	play(&"impact", at, -3.0, 1.25 - piece.mass_value * 0.025)


func _on_enemy_killed(at: Vector3, _gained: int, last_of_wave: bool) -> void:
	play(&"explosion", at, 5.0 if last_of_wave else 1.0, 0.8 if last_of_wave else 1.1)


func _on_player_hurt(_amount: float) -> void:
	play(&"hurt", player.vortex_center(), 0.0)


## In the other thread. The bank belongs to the main one, which gets each sound as
## soon as it is ready.
static func _render_all() -> void:
	for kind: StringName in Synth.SECONDS:
		if _is_quitting:
			return
		_store.call_deferred(kind, Synth.render(kind))


static func _store(kind: StringName, sound: AudioStreamWAV) -> void:
	_bank[kind] = sound

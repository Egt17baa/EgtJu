class_name CompanionSounds
extends Node3D
## The voice of Nexo: it has no words, so it asks, warns or is glad with a few round notes, from where it is. It only listens to
## Companion. It is always there, so it says little: one thing at a time, seconds apart, and in a fight only what matters. The
## voices of the story lower it with the rest of the effects. Near it, its fins are heard too.

## Of each call, its variants, its volume in dB, how long after it anything else may be said, how long until the same is said
## again, and if it is only chat, which waits for a better moment.
const CALLS: Dictionary[StringName, Dictionary] = {
	&"hello": {"of": [&"nexo_hello_1", &"nexo_hello_2", &"nexo_hello_3"], "db": -18.0, "again": 20.0, "chat": false},
	&"ask": {"of": [&"nexo_ask_1", &"nexo_ask_2", &"nexo_ask_3"], "db": -20.0, "again": 12.0, "chat": true},
	&"here": {"of": [&"nexo_ask_3", &"nexo_hello_1", &"nexo_ask_2"], "db": -18.0, "again": 8.0, "chat": false},
	&"near": {"of": [&"nexo_near_1", &"nexo_near_2", &"nexo_near_3"], "db": -13.0, "again": 0.0, "chat": false},
	&"far": {"of": [&"nexo_far_1", &"nexo_far_2"], "db": -14.0, "again": 0.0, "chat": false},
	&"proud": {"of": [&"nexo_proud_1", &"nexo_proud_2", &"nexo_proud_3"], "db": -18.0, "again": 0.0, "chat": false},
	&"happy": {"of": [&"nexo_happy_1", &"nexo_happy_2", &"nexo_happy_3"], "db": -19.0, "again": 10.0, "chat": true},
	&"scared": {"of": [&"nexo_scared_1", &"nexo_scared_2", &"nexo_scared_3"], "db": -18.0, "again": 12.0, "chat": false},
	&"sleepy": {"of": [&"nexo_sleepy_1", &"nexo_sleepy_2"], "db": -24.0, "again": 40.0, "chat": true},
	&"sad": {"of": [&"nexo_sad_1", &"nexo_sad_2"], "db": -19.0, "again": 0.0, "chat": false},
}
## What it says when it begins to feel like that; the rest it says with what it does.
const MOODS: Dictionary[StringName, StringName] = {&"curious": &"ask", &"happy": &"happy", &"scared": &"scared", &"sleepy": &"sleepy"}
## Between any two calls, in seconds of real time.
const GAP: float = 3.0
## A danger this near, in metres to the player, is told in a hurry.
const NEAR: float = 10.0
## The blow comes first.
const SAD_AFTER: float = 1.1
const SPREAD: float = 0.03
## It starts to fade this far from the camera; it is hardly ever further.
const REACH: float = 7.0
const FINS: StringName = &"nexo_fins"
const FINS_DB: float = -27.0
const FINS_REACH: float = 1.6
## Of its fins, still and as fast as that, in metres per second, and how fast they come and go.
const FINS_PITCH: Vector2 = Vector2(0.9, 1.3)
const FAST: float = 9.0
const FINS_RATE: float = 2.5
const LEAST: float = 0.004

var companion: Companion
var session: GameSession
var audio: AudioDirector

var _voice: AudioStreamPlayer3D = AudioDirector.create_voice()
var _fins: AudioStreamPlayer3D = AudioDirector.create_voice()
var _clock: float = 0.0
var _said_at: float = -INF
## When it said each thing, and which of its variants.
var _last: Dictionary[StringName, float] = {}
var _variant: Dictionary[StringName, int] = {}
## Its own: the enemies draw from the one of everybody.
var _chance: RandomNumberGenerator = RandomNumberGenerator.new()
var _level: float = 0.0
var _speed: float = 0.0
var _at: Vector3 = Vector3.ZERO
## It was there in the last frame: when a run ends it has already gone.
var _was_here: bool = false
var _sad_in: float = INF


func _ready() -> void:
	_voice.unit_size = REACH
	_fins.unit_size = FINS_REACH
	_fins.max_db = FINS_DB
	add_child(_voice)
	add_child(_fins)
	audio.count(_voice)
	audio.follow(_fins)
	companion.greeted.connect(say.bind(&"hello"))
	companion.mood_changed.connect(func(mood: StringName) -> void:
		if MOODS.has(mood):
			say(MOODS[mood]))
	companion.warned.connect(func(at: Vector3, _kind: StringName) -> void:
		say(&"near" if at.distance_to(session.player.global_position) < NEAR else &"far"))
	companion.showed.connect(func(_what: StringName) -> void: say(&"here"))
	companion.fetched.connect(say.bind(&"proud"))
	companion.bond_grew.connect(func(_to: int) -> void: say(&"happy"))
	session.game_over.connect(func(_score: int, _best: int) -> void:
		if _was_here:
			_sad_in = SAD_AFTER)
	session.restarted.connect(stop_all)


func _process(delta: float) -> void:
	var real: float = RealTime.of(delta)
	_clock += real
	_was_here = companion.is_here()
	if _was_here:
		var at: Vector3 = companion.global_position
		_speed = lerpf(_speed, minf(at.distance_to(_at) / maxf(delta, 0.001), FAST), 1.0 - exp(-6.0 * delta))
		_at = at
		_voice.global_position = at
		_fins.global_position = at
	if _sad_in < INF:
		_sad_in -= real
		if _sad_in <= 0.0:
			_sad_in = INF
			say(&"sad")
	_beat(real)


## what: one of CALLS. Returns if it is heard: not so soon after another one, nor if it is not the moment.
func say(what: StringName) -> bool:
	var call: Dictionary = CALLS[what]
	if _clock - _said_at < GAP or _clock - _last.get(what, -INF) < call["again"]:
		return false
	if call["chat"] and (not session.enemies.is_empty() or audio.speech.is_talking or audio.is_hushed()):
		return false
	var variants: Array = call["of"]
	# Any but the one of the last time.
	var next: int = (_variant.get(what, _chance.randi() % variants.size()) + 1 + _chance.randi() % (variants.size() - 1)) % variants.size()
	var stream: AudioStreamWAV = SoundBank.sound(variants[next])
	if stream == null:
		return false
	_variant[what] = next
	_last[what] = _clock
	_said_at = _clock
	if companion.is_here():
		_voice.global_position = companion.global_position
	_voice.stream = stream
	_voice.volume_db = call["db"]
	_voice.max_db = call["db"]
	_voice.pitch_scale = _chance.randf_range(1.0 - SPREAD, 1.0 + SPREAD) * AudioDirector.tempo()
	_voice.play()
	audio.is_fuller = true
	return true


func stop_all() -> void:
	_voice.stop()
	_fins.stop()
	_level = 0.0
	_sad_in = INF


## The sound of its fins, the faster it flies the higher.
func _beat(real: float) -> void:
	var is_wanted: bool = _was_here and not audio.is_hushed()
	_level = move_toward(_level, 1.0 if is_wanted else 0.0, FINS_RATE * real)
	if _level < LEAST:
		if _fins.playing:
			_fins.stop()
		return
	if not _fins.playing:
		_fins.stream = SoundBank.sound(FINS)
		if _fins.stream == null:
			return
		_fins.volume_db = AudioMix.SILENCE_DB
		_fins.play()
		audio.is_fuller = true
	AudioMix.set_volume(_fins, FINS_DB + linear_to_db(_level))
	_fins.pitch_scale = lerpf(FINS_PITCH.x, FINS_PITCH.y, _speed / FAST) * AudioDirector.tempo()

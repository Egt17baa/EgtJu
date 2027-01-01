class_name MusicDirector
extends Node
## Plays the moods of Score. Each layer has a player of its own, and a change of mood is
## only a change of their volumes: the ones that come in start on the beat of what was
## playing, and the ones that leave stop once they cannot be heard.

## While someone talks, and how fast it goes down and comes back, in dB per second.
const DUCK_DB: float = -5.0
## The effects step aside too for a voice with words: less in a fight, where they tell what is coming.
const EFFECTS_DUCK_DB: float = -5.0
const FIGHT_DUCK_DB: float = -3.0
const DUCK_RATE: float = 18.0
const RETURN_RATE: float = 6.0
## After the player's end: far, as from under water.
const FALLEN_HZ: float = 380.0
const FALLEN_DB: float = -7.0
const ATTACK_SECONDS: float = 0.06
## Of a layer that goes on in another mood, in dB per second.
const VOLUME_RATE: float = 8.0
## Of the filter, in octaves per second.
const FILTER_RATE: float = 3.0

var mood: StringName = &"silence"
## Lowers and muffles it all.
var is_fallen: bool = false
var is_talking: bool = false
## And with words.
var is_voiced: bool = false
var is_fighting: bool = false

var _players: Dictionary[StringName, AudioStreamPlayer] = {}
## Of each layer, from 0 to 1 of its own volume.
var _levels: Dictionary[StringName, float] = {}
## Its own volume, in dB, which moves to the one of the latest mix that had it.
var _volumes: Dictionary[StringName, float] = {}
## Asked for, but waiting for the beat.
var _next: StringName = &""
var _wait: float = 0.0
var _duck: float = 0.0
var _effects_duck: float = 0.0
var _cutoff: float = AudioMix.OPEN_HZ
## In the background. What is held says that it does not play, so nothing may be started.
var _is_held: bool = false


func _ready() -> void:
	for layer: StringName in Score.LAYERS:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = String(layer)
		player.bus = AudioMix.MUSIC
		player.pitch_scale = Score.LAYERS[layer].get("speed", 1.0)
		add_child(player)
		_players[layer] = player
		_levels[layer] = 0.0


func _process(delta: float) -> void:
	if _is_held:
		return
	var real: float = RealTime.of(delta)
	if not _next.is_empty():
		_wait -= real
		if _wait <= 0.0:
			_enter(_next)
	_mix(real)
	var goal: float = (DUCK_DB if is_talking else 0.0) + (FALLEN_DB if is_fallen else 0.0)
	_duck = move_toward(_duck, goal, (DUCK_RATE if goal < _duck else RETURN_RATE) * real)
	AudioMix.set_duck(_duck)
	var aside: float = (FIGHT_DUCK_DB if is_fighting else EFFECTS_DUCK_DB) if is_voiced else 0.0
	_effects_duck = move_toward(_effects_duck, aside, (DUCK_RATE if aside < _effects_duck else RETURN_RATE) * real)
	AudioMix.set_effects_duck(_effects_duck)
	var open: float = FALLEN_HZ if is_fallen else Score.MOODS[mood].get("cutoff", _cutoff) as float
	_cutoff *= pow(2.0, clampf(log(open / _cutoff) / log(2.0), -FILTER_RATE * real, FILTER_RATE * real))
	AudioMix.set_cutoff(_cutoff)


## Goes to a mood of Score, now or on the next beat.
func change(to: StringName) -> void:
	if to == (mood if _next.is_empty() else _next):
		return
	_next = &""
	if to == mood:
		return
	_wait = _until_beat() if Score.MOODS[to].get("waits", false) else 0.0
	if _wait > 0.0:
		_next = to
	else:
		_enter(to)


## The layers that can be heard, for the tests.
func playing() -> Array[StringName]:
	var found: Array[StringName] = []
	for layer: StringName in _players:
		if _players[layer].playing:
			found.append(layer)
	return found


## Stops in the background, even where the game does not pause: in the menu.
func hold(is_held: bool) -> void:
	_is_held = is_held
	for layer: StringName in _players:
		# Back to a pause, it is the pause that holds it.
		_players[layer].stream_paused = is_held or not can_process()


func _enter(to: StringName) -> void:
	_next = &""
	mood = to
	if playing().is_empty():
		# There is nothing to hear the filter move on.
		_cutoff = Score.MOODS[to].get("cutoff", _cutoff)


func _mix(real: float) -> void:
	var wanted: Dictionary = Score.MOODS[mood]["mix"]
	var leaving: float = real / (Score.MOODS[mood]["fade"] as float)
	# What comes in on the beat comes with its blow.
	var coming: float = real / ATTACK_SECONDS if Score.MOODS[mood].get("waits", false) else leaving
	for layer: StringName in wanted:
		if not _players[layer].playing:
			_start(layer, wanted[layer])
	for layer: StringName in _players:
		var player: AudioStreamPlayer = _players[layer]
		if not player.playing:
			continue
		_levels[layer] = move_toward(_levels[layer], 1.0, coming) if wanted.has(layer) \
				else move_toward(_levels[layer], 0.0, leaving)
		if _levels[layer] <= 0.0 and not wanted.has(layer):
			player.stop()
			continue
		# Two moods can share a layer at different volumes.
		_volumes[layer] = move_toward(_volumes[layer], wanted.get(layer, _volumes[layer]), VOLUME_RATE * real)
		# The sum of two that cross stays as loud as each one.
		AudioMix.set_volume(player, _volumes[layer] + linear_to_db(maxf(sin(_levels[layer] * PI / 2.0), 0.001)))


func _start(layer: StringName, volume_db: float) -> void:
	var about: Dictionary = Score.LAYERS[layer]
	var stream: AudioStream = SoundBank.stream(about["stream"])
	if stream == null:
		# It is still being loaded.
		return
	_players[layer].stream = stream
	_levels[layer] = 0.0
	_volumes[layer] = volume_db
	_players[layer].volume_db = AudioMix.SILENCE_DB
	_players[layer].play(_place_with(about.get("with", [])))


## The point of the bar where the first of those that is playing is now.
func _place_with(others: Array) -> float:
	for other: StringName in others:
		if _players[other].playing:
			return fmod(_position(_players[other]), Score.LAYERS[other]["bar"])
	return 0.0


## In seconds. Nothing if what is playing has no rhythm.
func _until_beat() -> float:
	for layer: StringName in _players:
		var bar: float = Score.LAYERS[layer].get("bar", 0.0)
		if bar > 0.0 and _players[layer].playing and _levels[layer] > 0.3:
			var beat: float = bar / float(Score.LAYERS[layer]["beats"])
			return beat - fmod(_position(_players[layer]), beat)
	return 0.0


## What has been mixed may be a bit behind.
func _position(player: AudioStreamPlayer) -> float:
	return player.get_playback_position() + AudioServer.get_time_since_last_mix()

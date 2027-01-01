class_name Speech
extends Node
## What the characters say. Each line of the story has its recording, in the language of the settings, from
## VoiceBank. For the ones that have none there is a voice with no words: a short sound of each character on
## some of the vowels of what is being written, with a melody that follows the sentence. It listens to the boxes
## of the story and of the combats: only one speaks at a time, and only while its line is on the screen.

## sound: in the bank. gap: least time between two, in seconds. pitch, and how far each
## vowel takes it away, in semitones. tune: how much a sentence goes down as it ends.
const VOICES: Dictionary[StringName, Dictionary] = {
	&"eco": {"sound": &"voice_eco", "db": -17.0, "gap": 0.13, "pitch": 1.0, "vowels": 2.0, "tune": 2.0},
	&"ibarra": {"sound": &"voice_ibarra", "db": -17.0, "gap": 0.1, "pitch": 1.0, "vowels": 1.5, "tune": 3.0},
	# The rest of the recordings are of people too: one is low and slow, one never stops, one is
	# young and jumps, and one hardly rises.
	&"berrocal": {"sound": &"voice_ibarra", "db": -16.0, "gap": 0.14, "pitch": 0.68, "vowels": 1.0, "tune": 3.5},
	&"odile": {"sound": &"voice_ibarra", "db": -16.5, "gap": 0.11, "pitch": 0.86, "vowels": 2.4, "tune": 1.0},
	&"lito": {"sound": &"voice_ibarra", "db": -18.0, "gap": 0.08, "pitch": 1.34, "vowels": 3.0, "tune": -1.0},
	&"nela": {"sound": &"voice_ibarra", "db": -18.0, "gap": 0.12, "pitch": 1.14, "vowels": 1.0, "tune": 2.0},
	&"log": {"sound": &"voice_log", "db": -25.0, "gap": 0.09, "pitch": 1.0, "vowels": 0.0, "tune": 0.0},
	&"sentinel": {"sound": &"voice_sentinel", "db": -20.0, "gap": 0.12, "pitch": 1.0, "vowels": 3.0, "tune": -2.0},
	&"guardian": {"sound": &"voice_guardian", "db": -14.5, "gap": 0.19, "pitch": 1.0, "vowels": 1.0, "tune": 2.0},
	&"vega": {"sound": &"voice_vega", "db": -24.0, "gap": 0.16, "pitch": 1.0, "vowels": 0.0, "tune": 0.0},
	&"vega_4": {"sound": &"voice_vega_4", "db": -23.0, "gap": 0.13, "pitch": 1.0, "vowels": 1.0, "tune": 0.0},
}
## Who sounds like someone else. Nothing may tell them apart: whoever hears it knows.
const SAME_AS: Dictionary[StringName, StringName] = {&"voice": &"eco"}
## In semitones out of the range of each voice.
const VOWELS: Dictionary[String, float] = {"a": 0.0, "e": 0.6, "i": 1.0, "o": -0.6, "u": -1.0,
		"á": 0.5, "é": 1.0, "í": 1.3, "ó": 0.0, "ú": -0.4}
## A question goes up at its end by this much.
const QUESTION: float = 5.0
const QUESTION_LETTERS: int = 9
const SPREAD: float = 0.25
## Quieter in the middle of a fight, where they come on top of everything else.
const BARK_DB: float = -2.0
const PLAYERS: int = 4
## Of a recording that is cut.
const FADE_SECONDS: float = 0.04
## Through where each one is heard. The rest, as they are.
const BUSES: Dictionary[StringName, StringName] = {&"eco": AudioMix.RADIO, &"sentinel": AudioMix.METAL, &"guardian": AudioMix.GIANT,
		&"log": AudioMix.TAPE, &"ibarra": AudioMix.TAPE, &"berrocal": AudioMix.TAPE, &"odile": AudioMix.TAPE, &"lito": AudioMix.TAPE, &"nela": AudioMix.TAPE}
## The reactor, where ECO is.
const HER_PLACE: StringName = &"reactor"
## Where the recordings come down a cable.
const CABLE_PLACE: StringName = &"beach"

## Someone is saying something.
var is_talking: bool = false
## Whose voice comes from behind something thick.
var muffled: Array[StringName] = []

## The line on the screen has its recording, also once it is over.
var is_voiced: bool = false
## Of the game: where they are. Null if it does not matter.
var session: GameSession

var _players: Array[AudioStreamPlayer] = []
## The one of the recordings, and the line that it says: the box, the text and the volume.
var _voice: AudioStreamPlayer = AudioStreamPlayer.new()
var _box: Control
var _line: String = ""
var _voice_db: float = 0.0
## What waits until the one before is silent: they never sound together.
var _waiting: AudioStream
var _waiting_bus: StringName = AudioMix.VOICE
var _waiting_speed: float = 1.0
var _next: int = 0
var _wait: float = 0.0
## Since the last letter.
var _quiet_time: float = INF
var _boxes: Array[Control] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = randi()
	for i: int in PLAYERS:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.bus = AudioMix.VOICE
		add_child(player)
		_players.append(player)
	add_child(_voice)


func _process(delta: float) -> void:
	var real: float = RealTime.of(delta)
	_wait -= real
	_quiet_time += real
	_follow(real)
	is_talking = _quiet_time < 0.8 or is_heard() or _boxes.any(func(box: Control) -> bool: return box.call(&"has_text"))


## Something with line_shown() and is_showing(), as DialogueBox, and typed() and has_text() if it writes.
func listen(box: Control, volume_db: float = 0.0) -> void:
	box.connect(&"line_shown", _on_line_shown.bind(box))
	if box.has_signal(&"typed"):
		_boxes.append(box)
		box.connect(&"typed", _on_typed.bind(volume_db, box))


static func profile(speaker: StringName) -> Dictionary:
	return VOICES.get(SAME_AS.get(speaker, speaker), {})


## In semitones, without chance: where the voice is at that letter.
static func melody(speaker: StringName, text: String, index: int) -> float:
	var voice: Dictionary = profile(speaker)
	var place: float = float(index) / maxf(text.length(), 1.0)
	var tone: float = VOWELS.get(text[index].to_lower(), 0.0) * voice["vowels"] - place * voice["tune"]
	var mark: int = text.find("?", index)
	if mark != -1 and mark - index <= QUESTION_LETTERS and voice["vowels"] > 0.0:
		tone += QUESTION * (1.0 - float(mark - index) / QUESTION_LETTERS)
	return tone


func _on_typed(speaker: StringName, text: String, index: int, volume_db: float, box: Control) -> void:
	_quiet_time = 0.0
	if box == _box and is_voiced:
		return
	var voice: Dictionary = profile(speaker)
	if _wait > 0.0 or voice.is_empty() or text[index].to_lower() not in VOWELS:
		return
	var stream: AudioStreamWAV = SoundBank.sound(voice["sound"])
	if stream == null:
		return
	_wait = voice["gap"]
	var player: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % PLAYERS
	player.stream = stream
	player.bus = AudioMix.MUFFLED if speaker in muffled else AudioMix.VOICE
	player.volume_db = voice["db"] + volume_db
	player.pitch_scale = voice["pitch"] * pow(2.0, (melody(speaker, text, index) + _rng.randf_range(-SPREAD, SPREAD)) / 12.0)
	player.play()


## Whether there are words in the air.
func is_heard() -> bool:
	return _voice.playing or _waiting != null


## Where that voice is heard now.
func bus_of(speaker: StringName) -> StringName:
	var who: StringName = SAME_AS.get(speaker, speaker)
	if who in muffled:
		return AudioMix.COVERED
	var bus: StringName = BUSES.get(who, AudioMix.VOICE)
	if session != null and bus == AudioMix.RADIO and session.is_at(HER_PLACE):
		return AudioMix.NEAR
	if session != null and bus == AudioMix.TAPE and session.is_at(CABLE_PLACE):
		return AudioMix.CABLE
	if session != null and who == &"ibarra" and session.is_at(HER_PLACE):
		# By then it is no recording: Ibarra talks from the ship.
		return AudioMix.RADIO
	return bus


## The line of a box, in place of whatever was being said.
func _on_line_shown(speaker: StringName, text: String, box: Control) -> void:
	_box = box
	_line = text
	_waiting = VoiceBank.load_line(speaker, text)
	_waiting_bus = bus_of(speaker)
	_waiting_speed = VoiceBank.speed(speaker)
	is_voiced = _waiting != null
	if not _voice.playing:
		_start()


func _start() -> void:
	_voice.stream = _waiting
	_waiting = null
	_voice_db = 0.0
	if _voice.stream != null:
		_voice.volume_db = 0.0
		_voice.bus = _waiting_bus
		_voice.pitch_scale = _waiting_speed
		_voice.play()


## Once its line has gone, or there is another, it goes away at once, but without a click.
func _follow(real: float) -> void:
	if is_voiced and not _box.call(&"is_showing", _line):
		is_voiced = false
		_waiting = null
	if _waiting != null and not _voice.playing:
		# What it was fading ended by itself.
		_start()
		return
	if is_voiced and _waiting == null or not _voice.playing:
		return
	_voice_db += AudioMix.SILENCE_DB * real / FADE_SECONDS
	if _voice_db > AudioMix.SILENCE_DB:
		_voice.volume_db = _voice_db
		return
	_voice.stop()
	_start()

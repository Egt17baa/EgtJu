class_name Speech
extends Node
## The voices, which have no words: a short sound of each character on some of the vowels
## of what is being written, with a melody that follows the sentence. It listens to the
## boxes of the story and of the combats.

## sound: in the bank. gap: least time between two, in seconds. pitch, and how far each
## vowel takes it away, in semitones. tune: how much a sentence goes down as it ends.
const VOICES: Dictionary[StringName, Dictionary] = {
	&"eco": {"sound": &"voice_eco", "db": -14.0, "gap": 0.13, "pitch": 1.0, "vowels": 2.0, "tune": 2.0},
	&"ibarra": {"sound": &"voice_ibarra", "db": -17.0, "gap": 0.1, "pitch": 1.0, "vowels": 1.5, "tune": 3.0},
	&"log": {"sound": &"voice_log", "db": -25.0, "gap": 0.09, "pitch": 1.0, "vowels": 0.0, "tune": 0.0},
	&"sentinel": {"sound": &"voice_sentinel", "db": -20.0, "gap": 0.12, "pitch": 1.0, "vowels": 3.0, "tune": -2.0},
	&"guardian": {"sound": &"voice_guardian", "db": -13.0, "gap": 0.19, "pitch": 1.0, "vowels": 1.0, "tune": 2.0},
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

## Someone is saying something.
var is_talking: bool = false

var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _wait: float = 0.0
## Since the last letter.
var _quiet_time: float = INF
var _boxes: Array[Control] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	for i: int in PLAYERS:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.bus = AudioMix.VOICE
		add_child(player)
		_players.append(player)


func _process(delta: float) -> void:
	var real: float = delta / Engine.time_scale
	_wait -= real
	_quiet_time += real
	is_talking = _quiet_time < 0.8 or _boxes.any(func(box: Control) -> bool: return box.is_visible_in_tree())


## Something with the signal typed() of DialogueBox, which is only visible while it is
## being read.
func listen(box: Control, volume_db: float = 0.0) -> void:
	_boxes.append(box)
	box.connect(&"typed", _on_typed.bind(volume_db))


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


func _on_typed(speaker: StringName, text: String, index: int, volume_db: float) -> void:
	_quiet_time = 0.0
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
	player.volume_db = voice["db"] + volume_db
	player.pitch_scale = voice["pitch"] * pow(2.0, (melody(speaker, text, index) + _rng.randf_range(-SPREAD, SPREAD)) / 12.0)
	player.play()

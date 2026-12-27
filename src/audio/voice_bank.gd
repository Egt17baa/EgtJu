class_name VoiceBank
extends RefCounted
## The recorded lines of the story, by who says them and what they say, in the language of the
## settings. Only the one that is going to be heard is loaded. How long each one lasts is known
## without loading any, so that the texts can wait for them: tools/list_voices.py writes it.

const FOLDER: String = "res://assets/voices/%s/%s.ogg"
const LENGTHS: String = "res://data/voice_lengths.json"
## What is left after the last word, before anything else is said.
const REST: float = 0.35
## Lower, and slower with it.
const SPEEDS: Dictionary[StringName, float] = {&"guardian": 0.9}
## Silences after each of these, in letters: the text waits where the voice does.
const PAUSES: Dictionary[String, float] = {".": 6.0, "?": 6.0, "!": 5.0, ",": 3.0, ":": 4.0, "—": 2.0}

static var _lengths: Dictionary = {}


## text: as it is read, in the language of now.
static func id_of(speaker: StringName, text: String) -> String:
	return "%s_%s" % [speaker, text.md5_text().left(8)]


## text: as in the story. How long it is heard; 0 if nobody has recorded it.
static func seconds(speaker: StringName, text: String) -> float:
	if _lengths.is_empty():
		# Whoever makes a version of their own may have left the recordings out.
		_lengths = Texts.read(LENGTHS) if FileAccess.file_exists(LENGTHS) else {"": {}}
	var length: float = (_lengths.get(Texts.language(), {}) as Dictionary).get(id_of(speaker, Texts.of(text)), 0.0)
	return length / speed(speaker)


static func speed(speaker: StringName) -> float:
	return SPEEDS.get(speaker, 1.0)


## How long a line has to stay, if it says so by itself: until its voice is over, and a bit more.
static func stay(speaker: StringName, text: String) -> float:
	var length: float = seconds(speaker, text)
	return length + REST if length > 0.0 else 0.0


## Null if nobody has recorded it, or it cannot be loaded.
static func load_line(speaker: StringName, text: String) -> AudioStream:
	if seconds(speaker, text) <= 0.0:
		return null
	var path: String = FOLDER % [Texts.language(), id_of(speaker, Texts.of(text))]
	return ResourceLoader.load(path, "AudioStream", ResourceLoader.CACHE_MODE_IGNORE) as AudioStream \
			if ResourceLoader.exists(path) else null


## When each letter of what is read comes, in seconds: at the pace of a voice that lasts so long, and the
## last one with its end.
static func pace(text: String, length: float) -> PackedFloat32Array:
	var places: PackedFloat32Array = []
	var place: float = 0.0
	for i: int in text.length():
		place += 1.0
		places.append(place)
		if i < text.length() - 1 and text[i + 1] not in PAUSES:
			place += PAUSES.get(text[i], 0.0)
	for i: int in places.size():
		places[i] *= length / place
	return places

class_name Texts
extends RefCounted
## All that can be read, in the language of the settings. The texts of the interface have a key
## in data/texts_*.json. The ones of the story are their own key, as they are in Spanish: the
## English story has the same shape, and gives the other half.
##
## The engine does the rest: a Label or a Button whose text is a key shows its text, and changes
## with the language at once. What is put together or measured by code needs of(), and has to be
## put together again on NOTIFICATION_TRANSLATION_CHANGED.

const LANGUAGES: Array[String] = ["es", "en"]
const PATH: String = "res://data/texts_%s.json"
const STORY_PATH: String = "res://data/campaign_%s.json"

static var _are_loaded: bool = false


static func language() -> String:
	return TranslationServer.get_locale()


static func speak(wanted: String) -> void:
	if not _are_loaded:
		_are_loaded = true
		_load()
	# The engine tells everybody, even if nothing has changed.
	if wanted != language():
		TranslationServer.set_locale(wanted)


## The text of a key, with its {names} filled in.
static func of(key: String, values: Dictionary = {}) -> String:
	var text: String = TranslationServer.translate(key) if not key.is_empty() else ""
	return text if values.is_empty() else text.format(values)


## A number as it is written: with a comma in Spanish.
static func number(value: float) -> String:
	return String.num(snappedf(value, 0.01), 2).trim_suffix(".0").replace(".", of("common.decimal_mark"))


## The texts of a file, by their key.
static func read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


## Every text of one side with its own of the other, into `found`. Both have the same shape: a test
## says so. What is the same in both is left out.
static func pair(one: Variant, other: Variant, found: Dictionary[String, String]) -> void:
	if one is Dictionary:
		for key: String in one as Dictionary:
			pair(one[key], other[key], found)
	elif one is Array:
		for i: int in (one as Array).size():
			pair(one[i], other[i], found)
	elif one is String and one != other:
		found[one] = other


static func _load() -> void:
	var story: Dictionary = read(STORY_PATH % LANGUAGES[0])
	for one: String in LANGUAGES:
		var texts: Translation = Translation.new()
		texts.locale = one
		var file: Dictionary = read(PATH % one)
		for key: String in file:
			texts.add_message(key, file[key])
		if one != LANGUAGES[0]:
			var told: Dictionary[String, String] = {}
			pair(story, read(STORY_PATH % one), told)
			for key: String in told:
				texts.add_message(key, told[key])
		TranslationServer.add_translation(texts)

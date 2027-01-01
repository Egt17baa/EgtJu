class_name DialogueScript
extends RefCounted
## The story: its steps in order, and the visible texts that go with them. It comes
## from a file of the package, which the tests check, so it is trusted here. The texts are
## always the Spanish ones, whatever the language: they are the keys of Texts.

const PATH: String = "res://data/campaign_es.json"
## Texts with these names are ids, and become StringName. The rest are to be read. A place is
## the name of a point of its level, or x and z.
const ID_FIELDS: Array[String] = ["id", "type", "level", "speaker", "at", "boss", "ending",
		"if", "shot", "act", "ends", "order", "load", "area", "point", "start", "place", "look", "aside",
		"to", "from", "line", "goal", "limit", "home", "flowers", "places", "via", "nexo"]
## JSON does not tell whole numbers apart. All are whole except these.
const DECIMAL_FIELDS: Array[String] = ["seconds", "warning", "radius", "pull", "strikes", "dims", "speed", "held",
		"start", "place", "look", "aside", "to", "from", "line", "goal", "limit", "home", "flowers", "places", "via"]

## Each with its id, type, chapter (from 1) and whatever its type needs.
var steps: Array[Dictionary] = []

var _chapters: Array[Dictionary] = []
var _speakers: Dictionary = {}
var _upgrades: Dictionary = {}


static func load_default() -> DialogueScript:
	return from_data(JSON.parse_string(FileAccess.get_file_as_string(PATH)) as Dictionary)


## Of what comes from a file: StoryCheck says if it is right.
static func from_data(data: Dictionary) -> DialogueScript:
	var script: DialogueScript = DialogueScript.new()
	script._speakers = data["speakers"]
	script._upgrades = data["upgrades"]
	script._chapters.assign(_typed(data["chapters"], "chapters"))
	for i: int in script._chapters.size():
		for step: Dictionary in script._chapters[i]["steps"] as Array:
			step["chapter"] = i + 1
			script.steps.append(step)
	return script


func chapter_title(chapter: int) -> String:
	return _chapters[chapter - 1]["title"]


func chapter_level(chapter: int) -> StringName:
	return _chapters[chapter - 1]["level"]


func speaker_name(speaker: StringName) -> String:
	return _speakers[String(speaker)]


func upgrade_name(id: StringName) -> String:
	return _upgrades[String(id)]["name"]


func upgrade_text(id: StringName, is_endless: bool = false) -> String:
	var texts: Dictionary = _upgrades[String(id)]
	return texts.get("endless", texts["text"]) if is_endless else texts["text"]


## How to do a goal of the training with some controls. "touch" and "desktop" are always
## there. With one hand, "one_hand" is for any of them: "one_finger", "keys_left" and
## "keys_right". "touch_swapped" only is where the sides matter, and "keys", for any of both sets, comes from them.
## In the language of the settings.
static func hint(goal: Dictionary, controls: String) -> String:
	if goal.has(controls):
		return Texts.of(goal[controls])
	if controls == "keys" and goal.has("keys_left"):
		return _either(Texts.of(goal["keys_left"]), Texts.of(goal["keys_right"]))
	return Texts.of(goal["touch"] if controls == "touch_swapped" else goal["one_hand"])


## "Pulsa espacio" and "Pulsa Intro" are "Pulsa espacio o Intro".
static func _either(one: String, other: String) -> String:
	var words: PackedStringArray = one.split(" ")
	var others: PackedStringArray = other.split(" ")
	var same: int = 0
	while same < mini(words.size(), others.size()) and words[same] == others[same]:
		same += 1
	var rest: String = " ".join(others.slice(same))
	return Texts.of("common.either", {"one": one, "other": rest if same > 0 else rest.left(1).to_lower() + rest.substr(1)})


## A copy with ids and numbers of their own types. `field` is the name of the value.
static func _typed(value: Variant, field: String) -> Variant:
	if value is Dictionary:
		var fields: Dictionary = {}
		for key: String in value as Dictionary:
			fields[key] = _typed(value[key], key)
		return fields
	if value is Array:
		return (value as Array).map(func(item: Variant) -> Variant: return _typed(item, field))
	if value is String and field in ID_FIELDS:
		return StringName(value as String)
	if value is float or value is int:
		return float(value) if field in DECIMAL_FIELDS else int(value)
	return value

extends TestCase
## Checks the package's own texts, and the format that the campaign relies on.

const MAX_LENGTH: int = 89
## Characters per second that anyone can read, and the least time for any text.
const READING_SPEED: float = 13.0
const MIN_READING: float = 4.0
const TYPES: Array[String] = ["cutscene", "dialogue", "tutorial", "combat", "upgrade", "choice", "credits"]
const GOALS: Array[String] = ["move", "look", "absorb", "shield", "launch"]
const LEVELS: Array[String] = ["dock", "cargo_deck", "reactor"]
## The most enemies alive at once, for a phone.
const MAX_WAVE: int = 8
## Fields that every step of a type has besides id and type, and the optional ones.
const FIELDS: Dictionary[String, Array] = {
	"cutscene": [["shots"], ["ending"]],
	"dialogue": [["lines"], []],
	"tutorial": [["goals"], []],
	"combat": [["waves", "warning", "barks"], ["boss"]],
	"upgrade": [["lines"], []],
	"choice": [["prompt", "options"], []],
	"credits": [["title", "lines"], []],
}


func test_no_text_is_empty_too_long_or_untidy() -> void:
	var texts: Dictionary[String, String] = {}
	_collect_texts(_raw(), "", texts)
	check(texts.size() > 100, "found the texts")
	for path: String in texts:
		var text: String = texts[path]
		check(not text.strip_edges().is_empty(), "%s is empty" % path)
		check(text.length() <= MAX_LENGTH, "%s has %d characters: %s" % [path, text.length(), text])
		check(text == text.strip_edges() and not text.contains("  ") and not text.contains("\n"),
				"%s has stray spaces" % path)


func test_every_step_has_exactly_the_agreed_fields() -> void:
	var seen: Dictionary[String, bool] = {}
	var speakers: Dictionary = _raw()["speakers"]
	for chapter: Dictionary in _raw()["chapters"] as Array:
		for step: Dictionary in chapter["steps"] as Array:
			var id: String = step["id"]
			check(id.is_valid_ascii_identifier() and not seen.has(id), "%s is a valid, unique id" % id)
			seen[id] = true
			var type: String = step["type"]
			check(type in TYPES, "%s has a known type" % id)
			_check_fields(step, ["id", "type"] + (FIELDS[type][0] as Array), FIELDS[type][1], id)
			for line: Dictionary in step.get("lines", []) as Array:
				_check_fields(line, ["speaker", "text"], [], id)
				check(speakers.has(line["speaker"]), "%s: known speaker" % id)
			for shot: Dictionary in step.get("shots", []) as Array:
				check(float(shot["seconds"]) >= 2.0 and float(shot["seconds"]) <= 8.0, "%s: shot length" % id)
				check(shot.has("speaker") == shot.has("text"), "%s: a subtitle has a speaker" % id)
				_check_fields(shot, ["id", "seconds"], ["speaker", "text", "ending"], id)
				check(not shot.has("speaker") or speakers.has(shot["speaker"]), "%s: known speaker" % id)


func test_there_is_time_to_read_every_shot() -> void:
	for step: Dictionary in _steps("cutscene"):
		for shot: Dictionary in step["shots"] as Array:
			if shot.has("text"):
				var text: String = shot["text"]
				check(float(shot["seconds"]) >= maxf(MIN_READING, text.length() / READING_SPEED),
						"%s: %s s for %s" % [step["id"], shot["seconds"], text])
	check(float(_steps("cutscene").back()["shots"].back()["seconds"]) >= 5.0, "the last line stays")


func test_the_tutorial_teaches_everything_in_order() -> void:
	var goals: Array[String] = []
	for step: Dictionary in _steps("tutorial"):
		for goal: Dictionary in step["goals"] as Array:
			_check_fields(goal, ["id", "amount", "intro", "text", "touch", "desktop", "done"],
					["touch_swapped", "one_hand", "one_finger", "keys_left", "keys_right"], "goal")
			for controls: String in ["touch", "desktop", "touch_swapped", "one_finger", "keys_left", "keys_right"]:
				if controls in ["one_finger", "keys_left", "keys_right"]:
					check(goal.has(controls) or goal.has("one_hand"), "%s with %s" % [goal["id"], controls])
				var hint: String = DialogueScript.hint(goal, controls)
				check(not hint.is_empty(), "%s with %s" % [goal["id"], controls])
				if controls in ["one_finger", "keys_left", "keys_right"]:
					for word: String in ["ABSORBER", "LANZAR", "ratón", "clic", "stick", "pulgar", "Mantén"]:
						check(not hint.contains(word), "%s with %s: %s" % [goal["id"], controls, hint])
			check(float(goal["amount"]) > 0.0, "something to do")
			goals.append(goal["id"])
	check_eq(goals, GOALS)


func test_combats_have_enemies_and_barks_that_can_happen() -> void:
	for step: Dictionary in _steps("combat"):
		var id: String = step["id"]
		var waves: Array = step["waves"]
		check(waves.is_empty() == step.has("boss"), "%s: waves or a boss" % id)
		check(float(step["warning"]) >= 1.0, "%s: never less warning than normal" % id)
		var moments: Array[String] = ["start", "cleared"]
		for i: int in range(2, waves.size() + 1):
			moments.append("wave_%d" % i)
		if step.has("boss"):
			check_eq(step["boss"], "guardian")
			moments.append_array(["phase_2", "phase_3"] as Array[String])
		for wave: Dictionary in waves:
			_check_fields(wave, ["walkers", "drones"], [], id)
			var count: float = float(wave["walkers"]) + float(wave["drones"])
			check(count >= 1.0 and count <= MAX_WAVE, "%s: enemies in a wave" % id)
		for bark: Dictionary in step["barks"] as Array:
			_check_fields(bark, ["at", "speaker", "text"], [], id)
			check(bark["at"] in moments, "%s: %s happens" % [id, bark["at"]])
	var first: Dictionary = _steps("combat")[0]
	check_eq(first["waves"].size(), 1)
	check_eq(int(first["waves"][0]["walkers"]) + int(first["waves"][0]["drones"]), 1, "just one robot at first")


func test_the_story_has_three_chapters_three_upgrades_and_two_endings() -> void:
	var levels: Array[String] = []
	for chapter: Dictionary in _raw()["chapters"] as Array:
		_check_fields(chapter, ["title", "level", "steps"], [], "chapter")
		levels.append(chapter["level"])
	check_eq(levels, LEVELS)
	check_eq(_steps("upgrade").size(), 3)
	check_eq(_steps("credits").size(), 1)
	var choices: Array[Dictionary] = _steps("choice")
	check_eq(choices.size(), 1)
	var endings: Array[String] = []
	for option: Dictionary in choices[0]["options"] as Array:
		_check_fields(option, ["id", "title", "text"], [], "option")
		var shown: int = 0
		for step: Dictionary in _steps("cutscene"):
			shown += int(step.get("ending", "") == option["id"])
		check_eq(shown, 1, "scenes of the ending %s" % option["id"])
		endings.append(option["id"])
	check_eq(endings, ["close", "release"] as Array[String])


func test_the_epilogue_repeats_the_first_words_of_the_voice() -> void:
	var epilogue: Dictionary = _steps("cutscene").back()
	check_eq(epilogue["id"], "epilogue")
	check_eq(_steps("").back()["id"], "epilogue", "after the credits")
	var phrase: String = "Digamos que soy el asistente de la estación."
	check((_steps("dialogue")[0]["lines"][0]["text"] as String).ends_with(phrase), "the opening")
	for ending: String in ["close", "release"] as Array[String]:
		var seconds: float = 0.0
		var is_repeated: bool = false
		var answers: Array = []
		for shot: Dictionary in epilogue["shots"] as Array:
			check(shot.get("ending", "close") in ["close", "release"], "a known ending")
			if shot.get("ending", ending) != ending:
				continue
			seconds += float(shot["seconds"])
			is_repeated = is_repeated or (shot.get("text", "") as String).ends_with(phrase)
			if shot.get("speaker", "") == "vega_4":
				answers.append(shot["id"])
		# First it is heard from the glove. Who is seen from behind is not VEGA-4.
		check_eq(answers, ["glove_in_cage" if ending == "close" else "glove_glow", "vega_back"])
		check(seconds >= 20.0 and seconds <= 36.0, "%s lasts %d s" % [ending, seconds])
		check(is_repeated, "%s mirrors the opening" % ending)


func test_every_upgrade_has_its_texts() -> void:
	var texts: Dictionary = _raw()["upgrades"]
	check_eq(texts.size(), UpgradeModel.IDS.size())
	for id: StringName in UpgradeModel.IDS:
		check(texts.has(String(id)), "texts of %s" % id)
		_check_fields(texts.get(String(id), {}), ["name", "text"], [], id)


func test_loading_gives_typed_steps() -> void:
	var script: DialogueScript = DialogueScript.load_default()
	check_eq(script.steps.size(), _steps("").size())
	for step: Dictionary in script.steps:
		check(step["id"] is StringName and step["type"] is StringName and step["chapter"] is int, "typed step")
	var combat: Dictionary = script.steps.filter(
			func(step: Dictionary) -> bool: return step["type"] == &"combat")[0]
	check(combat["waves"][0]["walkers"] is int, "whole numbers")
	check(combat["warning"] is float, "warning is a factor")
	check(combat["barks"][0]["at"] is StringName and combat["barks"][0]["text"] is String, "ids and texts")
	check(script.steps[0]["shots"][0]["seconds"] is float, "seconds")
	check_eq(script.chapter_title(1), "Despertar")
	check_eq(script.chapter_level(3), &"reactor")
	check_eq(script.speaker_name(&"eco"), "ECO")
	check(not script.upgrade_name(&"blast").is_empty() and not script.upgrade_text(&"blast").is_empty(), "upgrade")


func _raw() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DialogueScript.PATH))
	return parsed if parsed is Dictionary else {}


## The steps of a type, or all of them.
func _steps(type: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for chapter: Dictionary in _raw()["chapters"] as Array:
		for step: Dictionary in chapter["steps"] as Array:
			if type.is_empty() or step["type"] == type:
				found.append(step)
	return found


func _collect_texts(value: Variant, path: String, into: Dictionary[String, String]) -> void:
	if value is Dictionary:
		for key: String in value as Dictionary:
			_collect_texts(value[key], "%s/%s" % [path, key], into)
	elif value is Array:
		for i: int in (value as Array).size():
			_collect_texts(value[i], "%s/%d" % [path, i], into)
	elif value is String:
		into[path] = value


func _check_fields(d: Dictionary, required: Array, optional: Array, where: String) -> void:
	for key: String in required:
		check(d.has(key), "%s lacks %s" % [where, key])
	for key: String in d:
		check(key in required or key in optional, "%s has an unknown field %s" % [where, key])

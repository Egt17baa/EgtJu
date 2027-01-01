extends TestCase
## Checks the package's own texts, and the format that the campaign relies on.

const MAX_LENGTH: int = 89
## Characters per second that anyone can read, and the least time for any text.
const READING_SPEED: float = 13.0
const MIN_READING: float = 4.0
const GOALS: Array[String] = ["move", "look", "absorb", "shield", "launch"]
const LEVELS: Array[String] = ["dock", "hangar", "cargo_deck", "plaza", "beach", "cargo_deck", "reactor"]
## The most enemies alive at once, for a phone.
const MAX_WAVE: int = 8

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


## The fields, the names and the types are the business of StoryCheck: see test_story_check.gd.
func test_the_shots_are_neither_too_short_nor_too_long() -> void:
	for step: Dictionary in _steps("cutscene"):
		for shot: Dictionary in step["shots"] as Array:
			check(float(shot["seconds"]) >= 2.0 and float(shot["seconds"]) <= 8.0, "%s: shot length" % step["id"])


func test_there_is_time_to_read_every_shot() -> void:
	for step: Dictionary in _steps("cutscene"):
		for shot: Dictionary in step["shots"] as Array:
			if shot.has("text"):
				var text: String = shot["text"]
				check(float(shot["seconds"]) >= maxf(MIN_READING, text.length() / READING_SPEED),
						"%s: %s s for %s" % [step["id"], shot["seconds"], text])
	check(float(_steps("cutscene").back()["shots"].back()["seconds"]) >= 5.0, "the last line stays")


## They leave by themselves, and are read while walking or fighting.
func test_every_bark_can_be_read_in_time() -> void:
	var count: int = 0
	for step: Dictionary in _steps(""):
		var barks: Array = (step.get("barks", []) as Array).duplicate()
		for mark: Dictionary in step.get("marks", []) as Array:
			barks.append_array(mark["barks"])
		for bark: Dictionary in barks:
			var text: String = bark["text"]
			var speed: float = text.length() / BarkBox.seconds_for(bark["speaker"], text)
			check(speed <= READING_SPEED, "%s: %.1f letters per second in %s" % [step["id"], speed, text])
			count += 1
	check(count >= 48, "all of them: %d" % count)


func test_the_tutorial_teaches_everything_in_order() -> void:
	var goals: Array[String] = []
	for step: Dictionary in _steps("tutorial"):
		for goal: Dictionary in step["goals"] as Array:
			_check_fields(goal, ["id", "amount", "intro", "text", "touch", "desktop", "done"],
					["touch_swapped", "one_hand", "one_finger", "keys_left", "keys_right"], "goal")
			for controls: String in ["touch", "desktop", "touch_swapped", "one_finger", "keys_left", "keys_right", "keys"]:
				if controls in ["one_finger", "keys_left", "keys_right"]:
					check(goal.has(controls) or goal.has("one_hand"), "%s with %s" % [goal["id"], controls])
				var hint: String = DialogueScript.hint(goal, controls)
				check(not hint.is_empty(), "%s with %s" % [goal["id"], controls])
				if controls in ["one_finger", "keys_left", "keys_right", "keys"]:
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
			_check_fields(bark, ["at", "speaker", "text"], ["if"], id)
			check(bark["at"] in moments, "%s: %s happens" % [id, bark["at"]])
	var first: Dictionary = _steps("combat")[0]
	check_eq(first["waves"].size(), 1)
	check_eq(int(first["waves"][0]["walkers"]) + int(first["waves"][0]["drones"]), 1, "just one robot at first")


func test_the_story_has_seven_chapters_five_upgrades_and_two_endings() -> void:
	var levels: Array[String] = []
	for chapter: Dictionary in _raw()["chapters"] as Array:
		levels.append(chapter["level"])
	check_eq(levels, LEVELS)
	check_eq(_steps("upgrade").size(), 5)
	check_eq(_steps("credits").size(), 1)
	var choices: Array[Dictionary] = _steps("choice")
	check_eq(choices.size(), 1)
	var endings: Array[String] = []
	for option: Dictionary in choices[0]["options"] as Array:
		var shown: Array[String] = []
		for step: Dictionary in _steps(""):
			if step.get("ending", "") == option["id"]:
				shown.append(step["type"])
		# Without the glove they walk to their window; they open the locks, and the cage opens before they run.
		check_eq(shown, ["marks", "cutscene", "marks", "cutscene"] if option["id"] == "close" else ["marks", "cutscene", "marks", "cutscene"])
		endings.append(option["id"])
	check_eq(endings, ["close", "release"] as Array[String])


## They are how a game of before goes on: none may be missing, nor come in another order.
func test_the_steps_of_before_are_still_there() -> void:
	var old: Array[String] = ["wake", "hello", "training", "contact", "dock_first", "farewell", "farewell_after", "first_log",
		"leave_dock", "deck_arrival", "cargo_1", "upgrade_1", "second_log", "cargo_2", "suspicion", "suspicion_after", "third_log",
		"upgrade_2", "truce", "admission", "cargo_3", "upgrade_3", "truth", "confession", "core_arrival", "guardian_talk", "guardian",
		"guardian_falls", "last_talk", "final_choice", "close_shift", "ending_close", "cage_opened", "release_run", "ending_release",
		"credits", "epilogue"]
	var now: Array[String] = []
	for step: Dictionary in _steps(""):
		if step["id"] in old:
			now.append(step["id"])
	check_eq(now, old)


func test_the_epilogue_repeats_the_first_words_of_the_voice() -> void:
	var epilogue: Dictionary = _steps("cutscene").back()
	check_eq(epilogue["id"], "epilogue")
	check_eq(_steps("").back()["id"], "epilogue", "after the credits")
	var phrase: String = "Digamos que soy la asistente de la estación."
	check((_steps("dialogue")[0]["lines"][0]["text"] as String).ends_with(phrase), "the opening")
	for ending: String in ["close", "release"] as Array[String]:
		for answer: String in ["truce/listen", "truce/fire", ""] as Array[String]:
			_check_epilogue(epilogue["shots"], ending, answer, phrase)


## What each one sees. Without an answer, in a game of 0.2.0, it is as clear.
func _check_epilogue(shots: Array, ending: String, answer: String, phrase: String) -> void:
	var seconds: float = 0.0
	var is_repeated: bool = false
	var answers: Array = []
	var ids: Array = []
	for shot: Dictionary in shots:
		check(shot.get("ending", "close") in ["close", "release"], "a known ending")
		if shot.get("ending", ending) != ending or shot.get("if", answer) != answer:
			continue
		ids.append(shot["id"])
		seconds += float(shot["seconds"])
		is_repeated = is_repeated or (shot.get("text", "") as String).ends_with(phrase)
		if shot.get("speaker", "") == "vega_4":
			answers.append(shot["id"])
	# First it is heard from the glove. Who is seen from behind is not VEGA-4.
	check_eq(answers, ["glove_in_cage" if ending == "close" else "glove_glow", "vega_back"])
	check(seconds >= 20.0 and seconds <= 40.0, "%s lasts %.1f s" % [ending, seconds])
	check(is_repeated, "%s mirrors the opening" % ending)
	check_eq("sentinel_visits" in ids, ending == "close" and answer == "truce/listen", "%s: it only comes if it is alive" % answer)
	if ending == "close":
		check("reactor_dark" in ids and ids.find("reactor_dark") < ids.find("glove_in_cage"), "it is what puts the core out")


func test_every_condition_is_a_real_answer_and_every_answer_matters() -> void:
	var questions: Dictionary[StringName, Array] = CampaignModel.new().questions()
	var used: Dictionary[String, int] = {}
	var asked: Array[String] = []
	for step: Dictionary in _steps(""):
		_collect_conditions(step, asked, used)
		if questions.has(StringName(step["id"])):
			asked.append(step["id"])
	check_eq(asked, ["farewell", "seat", "suspicion", "truce", "name"] as Array[String])
	for question: StringName in questions:
		check_eq(questions[question].size(), 2)
		for option: StringName in questions[question]:
			check(used.get("%s/%s" % [question, option], 0) >= 3, "%s/%s comes back later" % [question, option])
			used.erase("%s/%s" % [question, option])
	check_eq(used.keys(), [], "conditions that are never true")


func _collect_conditions(value: Variant, asked: Array[String], into: Dictionary[String, int]) -> void:
	if value is Array:
		for item: Variant in value as Array:
			_collect_conditions(item, asked, into)
	elif value is Dictionary:
		for key: String in value as Dictionary:
			if key == "if":
				into[value[key]] = into.get(value[key], 0) + 1
				check((value[key] as String).get_slice("/", 0) in asked, "%s was asked before" % value[key])
			else:
				_collect_conditions(value[key], asked, into)


func test_the_truce_says_something_in_each_moment() -> void:
	var truces: Array[Dictionary] = _steps("truce")
	check_eq(truces.size(), 1)
	var count: Dictionary[String, int] = {}
	for bark: Dictionary in truces[0]["barks"] as Array:
		count[bark["at"]] = count.get(bark["at"], 0) + 1
	check_eq(count, {"start": 4, "hit": 1, "listen": 1, "fire": 1})


## The circles have to be seen, and to be entered without aiming.
func test_every_circle_is_wide_enough() -> void:
	var count: int = 0
	for step: Dictionary in _steps(""):
		for circle: Dictionary in ([step] if step.has("radius") else step.get("marks", [])) as Array:
			check(float(circle["radius"]) >= 2.0 and float(circle.get("dims", 0.0)) <= 1.0, "%s: sizes" % step["id"])
			count += 1
		for mark: Dictionary in step.get("marks", []) as Array:
			if mark.has("ends"):
				check_eq(mark["ends"], "launch")
				for controls: String in ["touch", "desktop", "one_finger", "keys_left", "keys_right"]:
					check(mark.has(controls), "%s: how, with %s" % [step["id"], controls])
	check(count >= 30, "all of them: %d" % count)


## What is asked of the player in a walk has to be read before the first circle.
func test_the_walks_say_what_to_do() -> void:
	for step: Dictionary in _steps("marks"):
		check(step.has("strikes") == (step["id"] in ["close_shift", "release_run"]), "%s: a walk is calm" % step["id"])
		check(step.has("text") == (step.get("order", "") == "any"), "%s: one text or one for each" % step["id"])


## Nexo is not in the way of what is said, and it is not where they have to be alone.
func test_every_step_has_a_sensible_manner_for_nexo() -> void:
	const TALK: Array[String] = ["dialogue", "choice", "upgrade", "credits"]
	const ALONE: Array[String] = ["roof_chairs", "roof_plate", "name", "roof_salute", "roof_1", "leap_back_1", "roof_2", "leap_back_2", "roof_3",
			"truth", "last_talk", "final_choice"]
	var stage: CompanionStage = CompanionStage.new()
	var scenes: Dictionary = stage.get("_shots")
	var played: Dictionary[String, bool] = {}
	var count: int = 0
	for step: Dictionary in _steps(""):
		var manner: String = step.get("nexo", "")
		count += int(not manner.is_empty())
		check(manner in ["", "present", "still", "away"], "%s: %s" % [step["id"], manner])
		if step["type"] in TALK or step["id"] in ALONE:
			check(manner in ["", "away"], "%s is theirs" % step["id"])
		if step["id"] in ALONE and step["type"] not in TALK and not step.has("shots") and not step.has("shot"):
			check_eq(manner, "away", step["id"])
		var shots: Array = step.get("shots", [{"id": step["shot"]}] if step.has("shot") else [])
		if shots.is_empty():
			continue
		var seen: Array = shots.map(func(shot: Dictionary) -> String: return "%s/%s" % [step["id"], shot["id"]] if scenes.has("%s/%s" % [step["id"], shot["id"]]) else shot["id"]) \
				.filter(func(shot: String) -> bool: return scenes.has(shot))
		if manner == "still":
			check(not seen.is_empty(), "%s: in none of its shots" % step["id"])
			for shot: String in seen:
				played[shot] = true
	check_eq(played.size(), scenes.size(), "a scene without its shot: %s" % [scenes.keys().filter(func(shot: String) -> bool: return not played.has(shot))])
	for id: StringName in CompanionStage.SCENES + CompanionStage.TRUST.keys():
		check(_steps("").any(func(step: Dictionary) -> bool: return step["id"] == id), id)
	check(count > 20, "%d" % count)
	stage.free()


## It can be taken out in the settings.
func test_nothing_that_is_said_counts_on_nexo() -> void:
	var texts: Dictionary[String, String] = {}
	_collect_texts(_raw(), "", texts)
	for path: String in texts:
		check(not texts[path].to_lower().contains("nexo"), path)


func test_every_upgrade_has_its_texts() -> void:
	var texts: Dictionary = _raw()["upgrades"]
	check_eq(texts.size(), UpgradeModel.IDS.size())
	for id: StringName in UpgradeModel.IDS:
		check(texts.has(String(id)), "texts of %s" % id)
		for field: String in ["name", "text"]:
			check((texts.get(String(id), {}) as Dictionary).has(field), "%s of %s" % [field, id])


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
	var truce: Dictionary = script.steps.filter(func(step: Dictionary) -> bool: return step["type"] == &"truce")[0]
	check_eq(truce["start"], [0.6, -5.0], "places are not rounded")
	var marks: Dictionary = script.steps.filter(func(step: Dictionary) -> bool: return step["id"] == &"close_shift")[0]
	check_eq(marks["marks"][0]["place"], [-13.5, 1.5])
	check(marks["marks"][0]["dims"] is float and marks["marks"].back()["ends"] is StringName, "nor the rest")
	check_eq(script.chapter_title(1), "Despertar")
	check_eq(script.chapter_level(7), &"reactor")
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


## Both sets of keys at once, from what is said to each hand.
func test_only_the_keyboard_is_told_about_both_sets() -> void:
	check_eq(DialogueScript.hint({"keys_left": "Pulsa espacio", "keys_right": "Pulsa Intro"}, "keys"), "Pulsa espacio o Intro")
	check_eq(DialogueScript.hint({"keys_left": "Teclas WASD", "keys_right": "Flechas"}, "keys"), "Teclas WASD o flechas")
	check_eq(DialogueScript.hint({"one_hand": "Acércate"}, "keys"), "Acércate")
	check_eq(DialogueScript.hint({"one_hand": "Acércate", "keys": "Otra cosa"}, "keys"), "Otra cosa")

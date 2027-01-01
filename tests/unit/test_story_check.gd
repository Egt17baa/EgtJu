extends TestCase
## What is wrong in the data of the story is told with words, before anybody plays it.


func test_the_story_of_the_package_is_right() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DialogueScript.PATH))
	check_eq("\n".join(StoryCheck.problems(data)), "")


func test_a_story_with_every_kind_of_step_is_right() -> void:
	check_eq("\n".join(StoryCheck.problems(TestStory.data())), "")


## Each one with a single thing wrong, and what has to be said of it.
func test_each_mistake_is_told() -> void:
	var cases: Array[Array] = [
		["walk", func(step: Dictionary) -> void: step.erase("hint"), "walk lacks 'hint'"],
		["walk", func(step: Dictionary) -> void: step["hints"] = "a", "walk has an unknown field 'hints'"],
		["walk", func(step: Dictionary) -> void: step["hint"] = 3, "walk: 'hint' is not a text"],
		["walk", func(step: Dictionary) -> void: step["hint"] = "", "walk: 'hint' is empty"],
		["walk", func(step: Dictionary) -> void: step["text"] = "Go", "walk: 'text' is only for order any"],
		["walk", func(step: Dictionary) -> void: step["order"] = "some", "walk: 'order' cannot be 'some'"],
		["walk", func(step: Dictionary) -> void: step["marks"] = [], "walk: 'marks' is empty"],
		["walk", func(step: Dictionary) -> void: (step["marks"][0] as Dictionary).erase("text"), "walk: mark 1 lacks 'text'"],
		["walk", func(step: Dictionary) -> void: step["marks"][1]["place"] = "nowhere", "walk: mark 2: there is no point 'nowhere' in hangar"],
		["walk", func(step: Dictionary) -> void: step["marks"][1]["place"] = [1.0], "walk: mark 2: 'place' is not a name nor x and z"],
		["walk", func(step: Dictionary) -> void: step["marks"][0]["drips"] = "a lot", "walk: mark 1: 'drips' is neither true nor false"],
		["walk", func(step: Dictionary) -> void: step["marks"][0]["radius"] = 0.0, "walk: mark 1: 'radius' has to be more than 0"],
		["walk", func(step: Dictionary) -> void: step["marks"][0]["barks"][0]["at"] = "later", "walk: mark 1: a bark at 'later', which never happens"],
		["walk", func(step: Dictionary) -> void: step["marks"][0]["barks"][0]["speaker"] = "nobody", "walk: mark 1: a bark of an unknown speaker 'nobody'"],
		["walk", func(step: Dictionary) -> void: step["marks"][0]["acts"] = [{"at": "stay", "act": "dance"}], "walk: mark 1: there is no act 'dance' in hangar"],
		["walk", func(step: Dictionary) -> void: step["barks"] = [{"at": "done", "speaker": "eco", "text": "a"}], "walk: a bark at 'done', which never happens"],
		["any", func(step: Dictionary) -> void: step.erase("text"), "any lacks 'text'"],
		["pull", func(step: Dictionary) -> void: step.erase("load"), "pull lacks 'load'"],
		["pull", func(step: Dictionary) -> void: step["load"] = "piano", "pull: there is no load 'piano' in hangar"],
		["pull", func(step: Dictionary) -> void: step["speed"] = "fast", "pull: 'speed' is not a number"],
		["line", func(step: Dictionary) -> void: step.erase("limit"), "line lacks 'limit'"],
		["bees", func(step: Dictionary) -> void: step["flowers"] = [], "bees: 'flowers' is empty"],
		["bees", func(step: Dictionary) -> void: step["guards"] = {"after": 9, "places": []}, "bees: the guards come after a group that there is not"],
		["bees", func(step: Dictionary) -> void: step["barks"].append({"at": "group_7", "speaker": "eco", "text": "a"}), "bees: a bark at 'group_7', which never happens"],
		["jump", func(step: Dictionary) -> void: step["jumps"][0].erase("to"), "jump: jump 1 lacks 'to'"],
		["jump", func(step: Dictionary) -> void: step["jumps"][0]["held"] = 3.0, "jump: only the last jump can be held"],
		["jump", func(step: Dictionary) -> void: step["barks"] = [], "jump has an unknown field 'barks'"],
		["fight", func(step: Dictionary) -> void: step["area"] = "moon", "fight: there is no area 'moon' in beach"],
		["fight", func(step: Dictionary) -> void: step["stand"] = "moon", "fight: there is no point 'moon' in beach"],
		["fight", func(step: Dictionary) -> void:
			step["stand"] = [1.0, 2.0]
			step.erase("from"), "fight: 'stand' is only for where somebody waits"],
		["fight", func(step: Dictionary) -> void: step["from"] = ["guard_1", "guard_2", "guard_3"], "fight: 3 enemies wait and the first wave has 2"],
		["fight", func(step: Dictionary) -> void: step["acts"] = [{"at": "wave_9", "act": "salute"}], "fight: an act at 'wave_9', which never happens"],
		["scene", func(step: Dictionary) -> void: step["shots"][0]["point"] = "sofa", "scene: there is nothing called 'sofa' to point at"],
		["asked", func(step: Dictionary) -> void: step["options"] = [], "asked: 'options' is empty"],
		["walk", func(step: Dictionary) -> void: step["type"] = "dance", "walk: there is no type 'dance'"],
		["any", func(step: Dictionary) -> void: step["id"] = "walk", "walk is twice"],
		["any", func(step: Dictionary) -> void: step["marks"][0]["barks"][0]["if"] = "asked/maybe", "any: nobody answers 'asked/maybe' before"],
		["walk", func(step: Dictionary) -> void: step["marks"][0]["barks"][0]["if"] = "asked/yes", "walk: nobody answers 'asked/yes' before"],
		["walk", func(step: Dictionary) -> void: step["level"] = "attic", "walk: there is no level 'attic'"],
		["walk", func(step: Dictionary) -> void: step["nexo"] = "dance", "walk: 'nexo' cannot be 'dance'"],
		["walk", func(step: Dictionary) -> void:
			step["nexo"] = "still"
			step["marks"][0]["barks"][0]["nexo"] = 1, "walk: mark 1: 'nexo' is neither true nor false"],
		["walk", func(step: Dictionary) -> void:
			step["nexo"] = "away"
			step["marks"][0]["barks"][0]["nexo"] = true, "walk: mark 1: something is for Nexo, which is away"],
		["scene", func(step: Dictionary) -> void: step["shots"][0]["nexo"] = true, "scene: shot 1: something is for Nexo, which is away"],
		["walk", func(step: Dictionary) -> void: step["ending"] = "sleep", "walk: there is no ending 'sleep'"],
	]
	for about: Array in cases:
		var data: Dictionary = TestStory.data()
		(about[1] as Callable).call(TestStory.step(data, about[0]))
		var found: PackedStringArray = StoryCheck.problems(data)
		check(found.has(about[2] as String), "expected «%s», got:\n%s" % [about[2], "\n".join(found)])


## Only said with it.
func test_a_line_can_be_for_nexo() -> void:
	var data: Dictionary = TestStory.data()
	var step: Dictionary = TestStory.step(data, "walk")
	step["nexo"] = "still"
	step["marks"][0]["barks"][0]["nexo"] = true
	check_eq("\n".join(StoryCheck.problems(data)), "")


func test_a_file_that_is_not_a_story() -> void:
	check(not StoryCheck.problems({}).is_empty(), "told, and nothing breaks")
	check(not StoryCheck.problems({"chapters": 3, "speakers": []}).is_empty(), "nor with other types")
	check(not StoryCheck.problems({"speakers": {}, "upgrades": {}, "chapters": [{"title": "a", "level": "dock", "steps": [7]}]}).is_empty(),
			"nor with something else in place of a step")


func test_names_become_ids_and_pairs_stay_numbers() -> void:
	var story: DialogueScript = DialogueScript.from_data(TestStory.data())
	var steps: Dictionary[StringName, Dictionary] = {}
	for step: Dictionary in story.steps:
		steps[step["id"]] = step
	var walk: Dictionary = steps[&"walk"]
	check(walk["marks"][0]["place"] is StringName and walk["marks"][0]["look"] is StringName, "a name")
	check(steps[&"any"]["order"] is StringName and steps[&"pull"]["load"] is StringName, "and the rest of ids")
	check(steps[&"pull"]["speed"] is float and steps[&"jump"]["jumps"][1]["held"] is float, "with decimals")
	check(steps[&"bees"]["flowers"][0] is StringName and steps[&"bees"]["guards"]["places"][0] is StringName, "in lists")
	check(steps[&"bees"]["guards"]["after"] is int, "a count")
	check(steps[&"line"]["line"] is StringName and steps[&"line"]["back_text"] is String, "a text is a text")
	check(steps[&"fight"]["from"][0] is StringName and steps[&"fight"]["area"] is StringName, "of a combat")
	check(steps[&"scene"]["shots"][0]["point"] is StringName, "and of a shot")
	check_eq(steps[&"pairs"]["marks"][0]["place"], [2.5, -4.0], "x and z are not rounded")

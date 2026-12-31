extends TestCase


func test_starts_at_the_beginning() -> void:
	_check_at_the_start(CampaignModel.new())


func test_the_steps_come_in_the_order_of_the_story() -> void:
	var types: Array[StringName] = []
	var chapters: Array[int] = []
	var model: CampaignModel = CampaignModel.new()
	while model.current()["type"] != &"choice":
		types.append(model.current()["type"])
		chapters.append(model.chapter)
		check_eq(model.chapter, model.current()["chapter"])
		var before: int = model.step
		_advance(model)
		check_eq(model.step, before + 1)
	var sorted: Array[int] = chapters.duplicate()
	sorted.sort()
	check_eq(chapters, sorted, "chapters in order")
	check_eq(types[0], &"cutscene")
	check(types.find(&"tutorial") < types.find(&"combat"), "first learn, then fight")
	check_eq(types.count(&"combat"), 15)
	# One upgrade in each place where they fight for long, and one for each fight of the cargo deck.
	var rewards: Array[int] = []
	for i: int in types.size():
		if types[i] == &"upgrade":
			rewards.append(chapters[i])
			check(types.slice(0, i).rfind(&"combat") > types.slice(0, i).rfind(&"upgrade"), "an upgrade comes after a fight")
	check_eq(rewards, [2, 3, 3, 3, 4] as Array[int])


func test_only_a_valid_choice_gets_past_the_choice() -> void:
	var model: CampaignModel = CampaignModel.new()
	model.choose(&"close")
	_check_at_the_start(model)
	_go_to_type(model, &"choice")
	var at: int = model.step
	model.advance()
	model.choose(&"nothing")
	model.choose(&"")
	check_eq(model.step, at)
	check_eq(model.ending, &"")


func test_a_question_waits_for_one_of_its_answers() -> void:
	var questions: Dictionary[StringName, Array] = CampaignModel.new().questions()
	check_eq(questions, {&"farewell": [&"stay", &"go"], &"seat": [&"together", &"alone"], &"suspicion": [&"tell", &"hide"],
			&"truce": [&"listen", &"fire"], &"name": [&"same", &"other"]})
	var model: CampaignModel = CampaignModel.new()
	model.answer(&"stay")
	_check_at_the_start(model)
	for question: StringName in questions:
		while model.current()["id"] != question:
			_advance(model)
		var at: int = model.step
		model.advance()
		model.choose(&"close")
		for wrong: StringName in [&"", &"close", &"nothing"] as Array[StringName]:
			model.answer(wrong)
		check_eq(model.step, at, "%s waits" % question)
		check(not model.answers.has(question), "nothing answered")
		check(model.is_at_checkpoint(), "closing there does not lose the combat before it")
		model.answer(questions[question][1])
		check_eq(model.step, at + 1)
		check_eq(model.answers[question], questions[question][1])
	check_eq(model.endings(), [&"close", &"release"] as Array[StringName], "the answers are not endings")


func test_only_what_goes_with_the_answers_is_shown() -> void:
	var model: CampaignModel = CampaignModel.new()
	var items: Array = [{"id": 0}, {"id": 1, "if": &"farewell/stay"}, {"id": 2, "if": &"farewell/go"},
			{"id": 3, "ending": &"close"}, {"id": 4, "ending": &"close", "if": &"farewell/stay"},
			{"id": 5, "ending": &"release", "if": &"farewell/stay"}]
	var ids: Callable = func() -> Array:
		return model.shown(items).map(func(item: Dictionary) -> int: return item["id"])
	check_eq(ids.call(), [0], "without an answer, no variant")
	model.answers[&"farewell"] = &"stay"
	check_eq(ids.call(), [0, 1])
	model.ending = &"close"
	check_eq(ids.call(), [0, 1, 3, 4])
	model.answers[&"farewell"] = &"go"
	check_eq(ids.call(), [0, 2, 3])
	check_eq(items.size(), 6, "the script is not touched")


func test_restoring_forgets_what_was_answered_later() -> void:
	var all: Dictionary[StringName, StringName] = {&"farewell": &"go", &"suspicion": &"tell", &"truce": &"fire"}
	var expected: Dictionary[StringName, int] = {&"wake": 0, &"dock_first": 0, &"deck_arrival": 1, &"cargo_2": 1,
			&"upgrade_2": 2, &"cargo_3": 3, &"guardian": 3, &"final_choice": 3, &"close_shift": 3, &"epilogue": 3}
	for step: StringName in expected:
		var model: CampaignModel = CampaignModel.new()
		check(model.restore({"step": step}, &"close", all), "restored")
		check_eq(model.answers.size(), expected[step], step)
	var model: CampaignModel = CampaignModel.new()
	model.restore({"step": &"cargo_3"}, &"", {&"farewell": &"fire", &"suspicion": &"hide", &"nothing": &"go"})
	check_eq(model.answers, {&"suspicion": &"hide"}, "only what can be answered")
	model.restore({"step": &"cargo_3"})
	check_eq(model.answers, {}, "a game of 0.2.0 has none")


## The other ending has its own checkpoint in between.
func test_no_step_goes_back_to_the_other_ending() -> void:
	for ending: StringName in [&"close", &"release"] as Array[StringName]:
		var model: CampaignModel = CampaignModel.new()
		_go_to_type(model, &"choice")
		model.choose(ending)
		while model.current()["type"] != &"credits":
			var other: CampaignModel = CampaignModel.new()
			check(other.restore(model.checkpoint(), ending), "restores")
			check(other.current()["id"] == &"final_choice" or other.current()["ending"] == ending,
					"%s goes back to %s" % [model.current()["id"], other.current()["id"]])
			model.advance()


func test_each_ending_shows_only_its_own_scene() -> void:
	for ending: StringName in [&"close", &"release"] as Array[StringName]:
		var model: CampaignModel = CampaignModel.new()
		_go_to_type(model, &"choice")
		model.choose(ending)
		check_eq(model.ending, ending)
		check_eq(model.current()["ending"], ending)
		var other: StringName = &"release" if ending == &"close" else &"close"
		model.choose(other)
		check_eq(model.ending, ending, "there is no going back")
		var own: Array[StringName] = []
		while model.current()["type"] != &"credits":
			own.append(model.current()["id"])
			model.advance()
		check_eq(own, ([&"close_shift", &"ending_close", &"close_walk", &"close_ship"] if ending == &"close"
				else [&"open_locks", &"cage_opened", &"release_run", &"ending_release"]) as Array)
		check_eq(model.current()["type"], &"credits")
		check(not model.is_finished, "the credits are part of it")
		model.advance()
		check_eq(model.current()["id"], &"epilogue")
		check(not model.is_finished, "so is the epilogue")
		model.advance()
		check(model.is_finished, "finished")
		check_eq(model.current(), {})
		check_eq(model.chapter, 7)
		check_eq(model.checkpoint(), {})
		model.advance()
		check(model.is_finished, "still finished")


func test_checkpoints_are_where_closing_the_app_would_hurt() -> void:
	var model: CampaignModel = CampaignModel.new()
	var chapter: int = 0
	var latest: StringName = &""
	var count: int = 0
	var was_credits: bool = false
	while not model.is_finished:
		var step: Dictionary = model.current()
		var expected: bool = model.chapter != chapter \
				or step["type"] in ([&"combat", &"upgrade", &"choice", &"marks", &"ask", &"truce", &"tow", &"hover", &"ride", &"tether", &"swarm", &"leap"] as Array[StringName]) or was_credits
		chapter = model.chapter
		was_credits = step["type"] == &"credits"
		check_eq(model.is_at_checkpoint(), expected, step["id"])
		if expected:
			latest = step["id"]
			count += 1
		if was_credits:
			# What was to be seen is still to come.
			latest = &"epilogue"
		check_eq(model.checkpoint(), {"step": latest})
		var other: CampaignModel = CampaignModel.new()
		check(other.restore(model.checkpoint(), &"close"), "restores %s" % latest)
		check_eq(other.current()["id"], latest)
		check_eq(other.chapter, model.chapter)
		check_eq(other.ending, &"close" if latest in ([&"close_shift", &"close_walk", &"epilogue"] as Array[StringName]) else &"",
				"only once chosen")
		_advance(model)
	check_eq(count, 59, "seven chapters, their fights, walks, questions and the rest")


## The ones that a game of 0.4 can have saved. Whatever is new and comes later is seen; the rest is not.
func test_a_game_of_before_goes_on_where_it_was() -> void:
	const NEW: Dictionary[StringName, Array] = {
		&"wake": [&"hangar_search", &"plaza_uncover", &"leap_out", &"round"],
		&"dock_first": [&"hangar_search", &"plaza_uncover", &"leap_out", &"round"],
		&"farewell": [&"hangar_search", &"plaza_uncover", &"leap_out", &"round"],
		&"deck_arrival": [&"plaza_uncover", &"leap_out", &"round"],
		&"cargo_1": [&"plaza_uncover", &"leap_out", &"round"],
		&"upgrade_1": [&"plaza_uncover", &"leap_out", &"round"],
		&"suspicion": [&"plaza_uncover", &"leap_out", &"round"],
		&"upgrade_3": [&"plaza_uncover", &"leap_out", &"round"],
		&"core_arrival": [&"round"],
		&"guardian": [],
		&"final_choice": [],
	}
	for id: StringName in NEW:
		var model: CampaignModel = CampaignModel.new()
		check(model.restore({"step": id}), "%s is a checkpoint" % id)
		check_eq(model.current()["id"], id)
		var seen: Array[StringName] = []
		while model.current()["type"] != &"credits":
			seen.append(model.current()["id"])
			_advance(model)
		for one: StringName in NEW[&"wake"]:
			check_eq(one in seen, one in NEW[id], "%s: %s" % [id, one])
	for id: StringName in [&"close_shift", &"release_run", &"epilogue"] as Array[StringName]:
		check(CampaignModel.new().restore({"step": id}, &"release" if id == &"release_run" else &"close"), "%s too" % id)


func test_restoring_goes_back_from_a_finished_campaign() -> void:
	var model: CampaignModel = CampaignModel.new()
	_go_to_type(model, &"combat")
	var saved: Dictionary = model.checkpoint()
	while not model.is_finished:
		_advance(model)
	check(model.restore(saved), "restored")
	check_eq(model.current()["type"], &"combat")
	check(not model.is_finished, "not finished")
	check_eq(model.ending, &"")


func test_an_invalid_checkpoint_goes_back_to_the_start() -> void:
	var elsewhere: CampaignModel = CampaignModel.new()
	elsewhere.advance()
	var not_a_checkpoint: StringName = elsewhere.current()["id"]
	var first: StringName = CampaignModel.new().current()["id"]
	for bad: Dictionary in [{}, {"step": ""}, {"step": "nowhere"}, {"step": not_a_checkpoint}, {"step": 0},
			{"step": NAN}, {"step": null}, {"step": []}, {"step": {}}, {"step": first, "more": 1},
			{"other": first}] as Array[Dictionary]:
		var model: CampaignModel = CampaignModel.new()
		_go_to_type(model, &"combat")
		check(not model.restore(bad), "rejects %s" % bad)
		_check_at_the_start(model)
	check(CampaignModel.new().restore({"step": String(first)}), "a String will do")


func _check_at_the_start(model: CampaignModel) -> void:
	check_eq(model.chapter, 1)
	check_eq(model.step, 0)
	check_eq(model.ending, &"")
	check_eq(model.answers, {})
	check(not model.is_finished, "not finished")
	check(model.is_at_checkpoint(), "the start is a checkpoint")


func _go_to_type(model: CampaignModel, type: StringName) -> void:
	while model.current()["type"] != type:
		_advance(model)


func _advance(model: CampaignModel) -> void:
	if model.current()["type"] == &"choice":
		model.choose(&"close")
	elif model.questions().has(model.current()["id"]):
		model.answer(model.questions()[model.current()["id"]][0])
	else:
		model.advance()


# ---- The steps that are walked

func _short() -> CampaignModel:
	return CampaignModel.new(DialogueScript.from_data(TestStory.data()))


func test_a_game_goes_on_from_whatever_is_walked() -> void:
	for id: StringName in [&"walk", &"pull", &"line", &"south", &"asked", &"after", &"any", &"bees", &"silence", &"jump",
			&"fight", &"pairs"] as Array[StringName]:
		var model: CampaignModel = _short()
		check(model.restore({"step": id}, &"", {&"asked": &"yes"}), "%s: a checkpoint" % id)
		check_eq(model.current().get("id"), id)
		check_eq(model.checkpoint(), {"step": id})


func test_what_has_already_happened_in_the_chapter() -> void:
	var model: CampaignModel = _short()
	check_eq(model.acts_before(), [] as Array[StringName], "nothing yet")
	model.restore({"step": &"pull"})
	check_eq(model.acts_before(), [&"container_placed", &"engine_half"] as Array[StringName], "of a step and of its marks")
	model.restore({"step": &"after"})
	check_eq(model.acts_before(), [&"container_placed", &"engine_half", &"container_placed", &"engine_torn", &"ship_ready"]
			as Array[StringName], "of all the steps")
	model.restore({"step": &"any"})
	check_eq(model.acts_before(), [] as Array[StringName], "another chapter, another place")
	model.restore({"step": &"bees"})
	check_eq(model.acts_before(), [&"uncover", &"open_41"] as Array[StringName], "and of a scene")


## What depends on an answer that was another one has not happened, nor does pointing leave anything behind.
func test_only_what_this_game_has_seen_has_happened() -> void:
	var told: Dictionary = TestStory.data()
	TestStory.step(told, "scene")["shots"] = [{"id": "house_41", "seconds": 1.0, "act": "point"},
			{"id": "house_41", "seconds": 1.0, "act": "open_41", "if": "asked/yes"},
			{"id": "house_41", "seconds": 1.0, "act": "dawn", "if": "asked/no"}]
	var model: CampaignModel = CampaignModel.new(DialogueScript.from_data(told))
	model.restore({"step": &"bees"}, &"", {&"asked": &"yes"})
	check_eq(model.acts_before(), [&"uncover", &"open_41"] as Array[StringName])
	model.restore({"step": &"bees"})
	check_eq(model.acts_before(), [&"uncover"] as Array[StringName], "without an answer, neither")


func test_the_steps_that_led_here() -> void:
	var model: CampaignModel = _short()
	model.restore({"step": &"line"})
	check_eq(model.before().map(func(step: Dictionary) -> StringName: return step["id"]), [&"pull", &"walk"], "the latest one first")
	model.restore({"step": &"any"})
	check_eq(model.before(), [] as Array[Dictionary], "only of this chapter")

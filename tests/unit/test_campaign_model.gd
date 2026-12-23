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
	check_eq(types.count(&"combat"), 5)
	# Every fight of the second chapter is rewarded before the next one, and only those.
	var fights: int = 0
	for i: int in types.size():
		if types[i] == &"combat" and chapters[i] == 2:
			check_eq(fights, 0, "the last one was rewarded")
			fights += 1
		elif types[i] == &"upgrade":
			check_eq(chapters[i], 2)
			check_eq(fights, 1, "an upgrade for a fight")
			fights -= 1
	check_eq(fights, 0, "the last one too")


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
	check_eq(questions, {&"farewell": [&"stay", &"go"], &"suspicion": [&"tell", &"hide"],
			&"truce": [&"listen", &"fire"]})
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
		check_eq(model.is_at_checkpoint(), model.current()["type"] == &"ask", "closing there does not lose the combat before it")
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
		check_eq(own, ([&"close_shift", &"ending_close"] if ending == &"close"
				else [&"cage_opened", &"release_run", &"ending_release"]) as Array)
		check_eq(model.current()["type"], &"credits")
		check(not model.is_finished, "the credits are part of it")
		model.advance()
		check_eq(model.current()["id"], &"epilogue")
		check(not model.is_finished, "so is the epilogue")
		model.advance()
		check(model.is_finished, "finished")
		check_eq(model.current(), {})
		check_eq(model.chapter, 3)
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
				or step["type"] in ([&"combat", &"upgrade", &"choice", &"marks", &"ask"] as Array[StringName]) or was_credits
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
		check_eq(other.ending, &"close" if latest in ([&"close_shift", &"epilogue"] as Array[StringName]) else &"",
				"only once chosen")
		_advance(model)
	check_eq(count, 16, "three chapters, five fights, three upgrades, two questions, the choice, its shift and the epilogue")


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

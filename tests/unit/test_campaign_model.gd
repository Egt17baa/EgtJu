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
		model.advance()
		check_eq(model.step, before + 1)
	var sorted: Array[int] = chapters.duplicate()
	sorted.sort()
	check_eq(chapters, sorted, "chapters in order")
	check_eq(types[0], &"cutscene")
	check(types.find(&"tutorial") < types.find(&"combat"), "first learn, then fight")
	check_eq(types.count(&"combat"), 5)
	# Every fight of the second chapter is rewarded, and only those.
	var last: StringName = &""
	for i: int in types.size():
		if types[i] == &"upgrade":
			check_eq(last, &"combat", "an upgrade follows a fight")
			check_eq(chapters[i], 2)
		last = types[i]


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
		model.advance()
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
				or step["type"] in ([&"combat", &"upgrade", &"choice"] as Array[StringName]) or was_credits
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
		check_eq(other.ending, &"close" if latest == &"epilogue" else &"", "only once chosen")
		_advance(model)
	check_eq(count, 13, "three chapters, five fights, three upgrades, the choice and the epilogue")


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
	check(not model.is_finished, "not finished")
	check(model.is_at_checkpoint(), "the start is a checkpoint")


func _go_to_type(model: CampaignModel, type: StringName) -> void:
	while model.current()["type"] != type:
		model.advance()


func _advance(model: CampaignModel) -> void:
	if model.current()["type"] == &"choice":
		model.choose(&"close")
	else:
		model.advance()

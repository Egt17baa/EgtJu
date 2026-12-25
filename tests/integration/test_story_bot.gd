extends TestCase
## What tools/smoke_test.sh needs from the game to reach the three rooms.

var _path: String = "user://test_story_bot_%d.cfg" % OS.get_process_id()


func test_with_story_the_bot_goes_on_with_the_saved_one() -> void:
	for step: StringName in [&"dock_first", &"cargo_1", &"guardian"] as Array[StringName]:
		var main: Node = await _start(step, true)
		var campaign: CampaignDirector = main.get("campaign")
		check_eq(campaign.model.current()["id"], step)
		check_eq(main.get("mode"), 2, "in the story")
		main.free()
	DirAccess.remove_absolute(_path)


func test_without_it_the_bot_plays_the_endless_mode() -> void:
	var main: Node = await _start(&"cargo_1", false)
	check_eq(main.get("mode"), 1, "endless")
	main.free()
	# There is nothing to go on with.
	main = await _start(&"", true)
	check_eq(main.get("mode"), 1, "endless too")
	main.free()


func _start(step: StringName, plays_story: bool) -> Node:
	var data: CampaignData = CampaignData.new()
	data.path = _path
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)
	if not step.is_empty():
		var model: CampaignModel = CampaignModel.new()
		model.restore({"step": step})
		data.record(model, UpgradeModel.new())
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.set("campaign_path", _path)
	main.set("bot_plays_story", plays_story)
	tree.root.add_child(main)
	(main.get("_input_source") as Node).free()
	var bot: BotInput = BotInput.new()
	bot.player = main.get_node("World/Player")
	bot.vortex = main.get_node("World/Vortex")
	bot.session = main.get_node("World/GameSession")
	main.set("_input_source", bot)
	main.get_node("World").add_child(bot)
	while not main.get("is_loaded"):
		await tree.physics_frame
	return main

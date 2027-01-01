extends TestCase
## What tools/smoke_test.sh needs from the game to reach each room.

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


## The gravity yard has no fight in the story.
func test_it_can_begin_in_a_place() -> void:
	for id: StringName in [&"yard", &"hangar"] as Array[StringName]:
		var main: Node = await _start(&"", false, id)
		var session: GameSession = main.get_node("World/GameSession")
		check_eq(main.get("mode"), 1, "endless")
		check(session.is_at(id), "in the %s" % id)
		main.free()


## tools/play_campaign.gd: who gets on top of something from a column can walk off it, and is not stuck at once.
func test_the_bot_of_the_story_is_only_lost_where_nobody_comes_back_from() -> void:
	const TICK: float = 1.0 / 60.0
	var main: Node = await _start(&"", false, &"hangar")
	var bot: Node = (load("res://tools/play_campaign.gd") as GDScript).new()
	var session: GameSession = main.get_node("World/GameSession")
	bot.set("_session", session)
	var room: Level = session.arena as Level
	var boxes: Array[Transform3D] = room.get("_boxes")
	var sizes: PackedVector3Array = room.get("_box_sizes")
	var tops: Array[Vector3] = []
	for i: int in boxes.size():
		var top: Vector3 = boxes[i].origin + Vector3.UP * (sizes[i].y / 2.0 + 0.05)
		if top.y > 0.5 and top.y < 4.0 and room.bounds.has_point(top) and not room.is_inside(top) and not bot.call("_is_in_a_nook", top):
			tops.append(top)
	check(not tops.is_empty(), "there is something to get on")
	for top: Vector3 in tops.slice(0, 3):
		for i: int in 19 * 60:
			check_eq(bot.call("_lost_at", top, TICK), "", "on top, %.1f s" % (i * TICK))
		check_eq(bot.call("_lost_at", room.player_start().origin, TICK), "", "and off it")
		for i: int in 19 * 60:
			check_eq(bot.call("_lost_at", top, TICK), "", "it begins again")
		for i: int in 2 * 60:
			bot.call("_lost_at", top, TICK)
		check_eq(bot.call("_lost_at", top, TICK), "on top of something", "but not for ever")
		bot.call("_lost_at", room.player_start().origin, TICK)
	for out: Vector3 in [Vector3(0.0, -0.6, 0.0), room.bounds.end + Vector3.RIGHT, room.bounds.position + Vector3.FORWARD] as Array[Vector3]:
		check_eq(bot.call("_lost_at", out, TICK), "out of the room", "at once, at %s" % out)
	(bot.get("_bot") as Node).free()
	(bot.get("_goals") as Node).free()
	bot.free()
	main.free()


func _start(step: StringName, plays_story: bool, place: StringName = &"") -> Node:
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
	main.set("bot_place", place)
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

extends TestCase
## Nexo in the story: there from the first fight on, or since a step says so, and out of the way of what is told.

const PATH: String = "user://test_companion_story_%d%s.cfg"

var _main: Node
var _campaign: CampaignDirector
var _session: GameSession
var _player: Player
var _friend: Companion
var _hud: Hud
var _settings: SettingsData
var _told: Array[String] = []


func test_it_comes_with_the_first_fight() -> void:
	await _setup()
	var first: int = _campaign.model.story.steps.find_custom(func(step: Dictionary) -> bool: return step["type"] == &"combat")
	for i: int in first:
		await _go_to(_campaign.model.story.steps[i]["id"])
		check(not _friend.is_here(), "not yet in %s" % _campaign.model.current()["id"])
	await _go_to(_campaign.model.story.steps[first]["id"])
	check(_friend.is_here() and _friend.may_fetch, "with the fight")
	check(_friend.global_position.distance_to(_player.vortex_center()) < 5.0, "next to them")
	check_eq(_friend.memory.runs, 1)
	_main.call("go_to_menu")
	check(not _friend.is_here(), "gone with the story")
	await _teardown()


## Each type of step, in its own place.
func test_it_is_out_of_the_way_of_what_is_told() -> void:
	await _setup()
	var seen: Array[StringName] = []
	for step: Dictionary in _campaign.model.story.steps:
		var type: StringName = step["type"]
		if type in seen or step["chapter"] == 1 or step.has("ending"):
			continue
		seen.append(type)
		await _go_to(step["id"])
		var manner: StringName = _friend.rules.manner(type)
		check_eq(_friend.manner, manner, step["id"])
		check_eq(_friend.is_here(), manner != CompanionRules.AWAY, step["id"])
		check_eq(_friend.may_fetch, type == &"combat", "%s: it brings nothing that somebody could need" % step["id"])
	check(seen.size() >= 9, "%s" % [seen])
	await _teardown()


func test_a_step_can_say_it() -> void:
	await _setup()
	var steps: Array[Dictionary] = _campaign.model.story.steps
	var second: int = steps.find_custom(func(step: Dictionary) -> bool: return step["chapter"] == 2 and step["type"] == &"marks")
	var combat: int = steps.find_custom(func(step: Dictionary) -> bool: return step["type"] == &"combat")
	steps[second]["nexo"] = &"still"
	await _go_to(steps[combat]["id"])
	check(not _friend.is_here(), "nobody has said yet that it comes")
	await _go_to(steps[second]["id"])
	check_eq([_friend.is_here(), _friend.manner], [true, &"still"], "it comes")
	_friend.set("_goal_of_now", Vector3.INF)
	_hear()
	await _ticks(300)
	check_eq(_told, [] as Array[String], "and does nothing else")
	await _go_to(steps[second + 1]["id"])
	check_eq(_friend.manner, _friend.rules.manner(steps[second + 1]["type"]), "from there on, as its type")
	await _teardown()


func test_it_shows_the_goal_to_who_wanders() -> void:
	await _setup()
	await _go_to(_first(&"tow", 2))
	check(_hud.goal.is_finite(), "there is somewhere to go")
	_hear()
	await _ticks(int(_friend.rules.of(&"show")["astray"] * 60.0) - 120)
	check(not _told.has("showed goal"), "not at once")
	await _ticks(240)
	check(_told.has("showed goal"), "%s" % [_told])
	check(_friend.global_position.distance_to(_player.vortex_center()) < 5.0, "from their side")
	await _teardown()


func test_it_does_not_talk_over_the_voices() -> void:
	await _setup()
	await _go_to(_first(&"combat", 2))
	_hud.barks.say(&"eco", "hud.wave")
	_friend.set("_say_in", 0.0)
	_friend.call("_say", "companion.way")
	check(not (_friend.get("_text") as Label3D).visible, "somebody is talking")
	_hud.barks.clear()
	_friend.call("_say", "companion.way")
	check((_friend.get("_text") as Label3D).visible, "now")
	_hud.barks.say(&"eco", "hud.wave")
	await _ticks(3)
	check(not (_friend.get("_text") as Label3D).visible, "and it is quiet as soon as they begin")
	await _teardown()


func test_after_a_lost_fight_it_is_there_again_and_remembers() -> void:
	await _setup()
	await _go_to(_first(&"combat", 2))
	var place: StringName = _friend.place
	_session.hurt_cause = GameSession.HurtCause.OVERLOAD
	_session.is_over = true
	_session.game_over.emit(0, 0)
	check(not _friend.is_here(), "it goes")
	_main.call("retry")
	await _ticks(30)
	check(_friend.is_here() and _friend.place == place, "it is there again")
	check_eq(_friend.memory.count(&"down", &"overload"), 1)
	_main.call("start_endless")
	await _until(func() -> bool: return _friend.is_here(), 400)
	check(_friend.manner == CompanionRules.PRESENT and _friend.may_fetch, "and in the other mode")
	check_eq(_friend.memory.count(&"down", &"overload"), 1, "with the same memory")
	await _teardown()


func _hear() -> void:
	_told.clear()
	_friend.showed.connect(func(what: StringName) -> void: _told.append("showed %s" % what))
	_friend.warned.connect(func(_at: Vector3, _kind: StringName) -> void: _told.append("warned"))
	_friend.fetched.connect(func() -> void: _told.append("fetched"))
	_friend.investigated.connect(func() -> void: _told.append("investigated"))


func _first(type: StringName, chapter: int) -> StringName:
	return _campaign.model.story.steps.filter(func(step: Dictionary) -> bool:
		return step["type"] == type and step["chapter"] == chapter)[0]["id"]


## As if it had been saved there.
func _go_to(id: StringName) -> void:
	var model: CampaignModel = CampaignModel.new(_campaign.model.story)
	while model.current()["id"] != id:
		var step: Dictionary = model.current()
		if step["type"] == &"choice":
			model.choose(&"close")
		elif step["type"] in CampaignModel.QUESTION_TYPES:
			model.answer(model.questions()[step["id"]][0])
		else:
			model.advance()
	_campaign.data.record(model, UpgradeModel.new())
	_main.call("continue_campaign")
	while _campaign.title.is_blocking():
		_campaign.title.skip()
		await tree.process_frame
	await _until(_session.is_settled, 300)
	await _ticks(2)


func _setup() -> void:
	_told.clear()
	TestLevel.enter()
	_settings = Settings.data
	Settings.data = SettingsData.new()
	Settings.data.hands_asked = true
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	for one: String in ["campaign", "station", "companion"] as Array[String]:
		_main.set("%s_path" % one, PATH % [OS.get_process_id(), one])
	_campaign = _main.get("campaign")
	_friend = _main.get("companion")
	_session = _main.get_node("World/GameSession")
	_session.record_path = PATH % [OS.get_process_id(), "record"]
	_player = _main.get_node("World/Player")
	_hud = _main.get_node("UI/Hud")
	tree.root.add_child(_main)
	await _until(func() -> bool: return _main.get("is_loaded"), 300)


func _teardown() -> void:
	tree.paused = false
	_campaign.leave()
	await tree.process_frame
	_main.free()
	Engine.time_scale = 1.0
	for level: String in ["reactor", "dock", "cargo_deck", "outside"] as Array[String]:
		for path: String in Level._paths(level):
			if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				Level._take(path)
	TestLevel.leave()
	Settings.data = _settings
	Settings.apply()
	Settings.set_process(false)
	for one: String in ["campaign", "station", "companion", "record"] as Array[String]:
		if FileAccess.file_exists(PATH % [OS.get_process_id(), one]):
			DirAccess.remove_absolute(PATH % [OS.get_process_id(), one])


func _until(condition: Callable, most: int) -> void:
	for i: int in most:
		if condition.call():
			return
		await tree.physics_frame
	check(false, "it never happened")


func _ticks(count: int) -> void:
	for i: int in count:
		await tree.physics_frame

extends ErrandCase
## The walks of the story: circles that are stepped on once, and that talk meanwhile.

# ---- To the end, with each hand

func test_a_walk_with_one_finger() -> void:
	await _play_whole(&"plaza_street", Stroll.new(), SettingsData.Hands.LEFT, true, 150.0)


func test_a_walk_with_the_keys_of_the_right_hand() -> void:
	await _play_whole(&"hangar_search", Stroll.new(), SettingsData.Hands.RIGHT, false, 120.0)


func test_the_round() -> void:
	await _play_whole(&"round", Stroll.new(), SettingsData.Hands.RIGHT, true, 120.0)


func test_the_walks_in_silence() -> void:
	for id: StringName in [&"door_walk", &"door_silence", &"close_walk"] as Array[StringName]:
		await _play_whole(id, Stroll.new(), SettingsData.Hands.LEFT, false, 60.0)


func test_the_rest_of_the_walks() -> void:
	for id: StringName in [&"hangar_lane", &"hangar_back", &"deck_door", &"plaza_uncover", &"plaza_house", &"plaza_dawn", &"plaza_water", &"plaza_out",
			&"roof_chairs", &"door_tag"] as Array[StringName]:
		await _play_whole(id, Stroll.new(), SettingsData.Hands.LEFT, true, 90.0)


## From the circle that says so until the end, however it ends.
func test_they_drip_only_while_they_carry_water() -> void:
	await _setup(&"plaza_water", Stroll.new())
	for is_left: bool in [true, false] as Array[bool]:
		_place_player()
		_ends = 0
		_errand.play(_step, true)
		await _follow(func() -> bool: return _errand.get("_index") == 1, 60.0)
		check(_level().get("_dripping") == null, "not yet")
		await _follow(func() -> bool: return _errand.get("_index") == 2, 60.0)
		check(_level().get("_dripping") == _player, "from the tree on")
		if is_left:
			_errand.stop()
		else:
			await _follow(func() -> bool: return _ends > 0, 60.0)
		check(_level().get("_dripping") == null, "and no more")
	_teardown()


# ---- The circles

func test_a_circle_is_stepped_on_once() -> void:
	await _setup(&"deck_door", Stroll.new())
	_errand.play(_step, true)
	await _ticks(3)
	var goal: GoalMark = _errand.get("_goal")
	check(goal.visible and _hud.goal.is_finite(), "it waits for them")
	var first: Dictionary = _step["marks"][0]
	_player.teleport(goal.position)
	await _ticks(4)
	check_eq(_hud.goal, Vector3.INF, "stepped on")
	# Away from it, and it goes on.
	_player.teleport(_session.arena.player_start().origin)
	var words: int = _shown(first["barks"]).size()
	await _until(func() -> bool: return _errand.get("_index") as int > 0 or _ends > 0, 60 * 60)
	check(_said.size() >= words, "all of it is heard from anywhere")
	_teardown()


func test_in_any_order_only_one_talks() -> void:
	await _setup(&"plaza_street", Stroll.new())
	_errand.play(_step, true)
	await _ticks(3)
	var goals: Array[GoalMark] = _errand.get("_goals")
	check_eq(goals.size(), (_step["marks"] as Array).size(), "all of them at once")
	var last: int = goals.size() - 1
	_player.teleport(goals[last].position)
	await _ticks(4)
	check_eq(_errand.get("_index"), last, "the one that they want")
	for i: int in last:
		check(goals[i].is_held, "the others wait")
	_player.teleport(goals[0].position)
	await _until(func() -> bool: return _errand.get("_index") as int == 0, 60 * 60)
	check((_errand.get("_is_done") as Array[bool])[last], "the first one ended")
	check_eq(_errand.get("_index"), 0, "and the one where they are now starts by itself")
	check(not goals[last].visible, "nobody goes back to it")
	_teardown()


func test_the_glove_works_unless_they_have_none() -> void:
	await _setup(&"hangar_search", Stroll.new())
	_errand.play(_step, true)
	check(_vortex.can_take and _vortex.can_launch, "it works")
	_errand.stop()
	_player.has_glove = false
	_errand.play(_step, true)
	check(not _vortex.can_take and not _vortex.can_launch, "there is none")
	_player.has_glove = true
	_teardown()


func test_whoever_watches_steps_aside() -> void:
	await _setup(&"plaza_out", Stroll.new())
	_errand.play(_step, true)
	var watchers: Array[Walker] = _errand.get("_watchers")
	check(not watchers.is_empty(), "there is one")
	check(_session.enemies.is_empty(), "and it is no enemy")
	var from: Vector3 = watchers[0].global_position
	await _follow(func() -> bool: return _ends > 0 or watchers[0].global_position.distance_to(from) > 3.0, 90.0)
	check(is_instance_valid(watchers[0]) and watchers[0].global_position.distance_to(from) > 3.0, "it lets them pass")
	_teardown()


## The same one plays all of them, one after another.
func test_one_walk_after_another() -> void:
	await _setup(&"plaza_uncover", Stroll.new())
	var story: DialogueScript = (_main.get("campaign") as CampaignDirector).model.story
	for id: StringName in [&"plaza_uncover", &"plaza_street", &"plaza_dawn"] as Array[StringName]:
		_step = story.steps[story.steps.find_custom(func(one: Dictionary) -> bool: return one["id"] == id)]
		_ends = 0
		_said.clear()
		_acts.clear()
		_errand.play(_step)
		await _follow(func() -> bool: return _ends > 0, 150.0)
		check_eq(_ends, 1, id)
		_check_done()
	_teardown()


# ---- It can be neither lost nor stuck

func test_whoever_stands_still() -> void:
	await _setup(&"plaza_street", Stroll.new())
	_errand.play(_step, true)
	await _stand(60.0)
	check(_errand.is_active() and _hud.goal.is_finite(), "it waits")
	await _follow(func() -> bool: return _ends > 0, 150.0)
	check_eq(_ends, 1)
	_teardown()


func test_whoever_wanders() -> void:
	for id: StringName in [&"hangar_search", &"plaza_street"] as Array[StringName]:
		await _setup(id, Stroll.new())
		_errand.play(_step, true)
		for turns: int in 2:
			await _wander(40.0, turns)
		await _follow(func() -> bool: return _ends > 0, 150.0)
		check_eq(_ends, 1, id)
		_check_done()
		_teardown()


func test_it_can_stop_at_any_tick() -> void:
	await _setup(&"plaza_out", Stroll.new())
	await _stop_anywhere(16, 300)
	_teardown()


func test_a_pause() -> void:
	await _setup(&"hangar_search", Stroll.new())
	_errand.play(_step, true)
	await _ticks(60)
	await _check_pause()
	_teardown()

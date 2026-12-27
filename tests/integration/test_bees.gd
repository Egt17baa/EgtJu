extends ErrandCase
## To lead the bees home.

## With everything said but what is dropped so that nothing piles up.
func _check_done() -> void:
	for bark: Dictionary in _shown(_step["barks"]):
		check(_said.count(bark["text"]) == 1 or (bark["speaker"] == &"eco" and not _said.has(bark["text"])), bark["text"])
	check(_said.size() >= _shown(_step["barks"]).size() - 2, "almost everything is said: %d" % _said.size())
	check_eq(_acts, [&"bees_home"] as Array[StringName])
	check_eq(_hurt, 0, "nothing hurts")


func _plaza() -> Plaza:
	return _session.arena as Plaza


## The beds that shine.
func _marked() -> Array[StringName]:
	var marks: Array[MeshInstance3D] = _plaza().get("_marks")
	var ids: Array[StringName] = []
	for i: int in marks.size():
		if marks[i].visible:
			ids.append(StringName("flowers_%d" % (i + 1)))
	return ids


func _flower(number: int) -> Vector3:
	return _level().point(StringName("flowers_%d" % number))


func test_with_one_finger() -> void:
	await _play_whole(&"bees", Bees.new(), SettingsData.Hands.LEFT, true, 180.0)


func test_with_the_keys_of_the_right_hand() -> void:
	await _play_whole(&"bees", Bees.new(), SettingsData.Hands.RIGHT, false, 180.0)


func test_each_group_comes_along() -> void:
	await _setup(&"bees", Bees.new())
	_errand.play(_step, true)
	var cloud: BeeCloud = _plaza().bees
	await _ticks(5)
	await _frames(5)
	var first: int = cloud.count()
	check(first > 0, "some of them come from the start")
	check(not _vortex.can_take, "the glove leads them, and nothing else")
	check_eq(_marked().size(), 6, "the beds shine")
	var last: int = first
	var taken: int = 0
	# In any order.
	for number: int in [5, 2, 6, 1, 4, 3] as Array[int]:
		_player.teleport(_flower(number) + Vector3(2.6, 0, 0))
		await _ticks(4)
		taken += 1
		check(cloud.count() > last, "more of them with %d" % number)
		check(StringName("flowers_%d" % number) not in _marked(), "that bed no longer shines")
		last = cloud.count()
	check((_hud.goal - _level().point(&"hive")).length() < 2.0, "and then, home")
	await _ticks(60 * 8)
	check(cloud.center().distance_to(_player.global_position) < 6.0, "they are with them")
	_teardown()


func test_they_all_go_in() -> void:
	await _setup(&"bees", Bees.new())
	_errand.play(_step, true)
	for number: int in range(1, 7):
		_player.teleport(_flower(number))
		await _ticks(4)
	_player.teleport(_level().point(&"hive"))
	var cloud: BeeCloud = _plaza().bees
	await _until(func() -> bool: return _acts.has(&"bees_home"), 600)
	check(cloud.is_inside(), "none is left")
	await _until(func() -> bool: return _ends > 0, 60 * 60)
	check_eq(_ends, 1)
	_teardown()


## Who runs from one to the next does not hear all of it one after another for a minute.
func test_the_words_do_not_pile_up() -> void:
	await _setup(&"bees", Bees.new())
	_errand.play(_step, true)
	for number: int in range(1, 7):
		_player.teleport(_flower(number))
		await _ticks(20)
		check(_hud.barks.waiting() <= Bees.MOST_WAITING + 2, "%d wait" % _hud.barks.waiting())
	_teardown()


func test_the_sentinels_follow_and_stay_away() -> void:
	await _setup(&"bees", Bees.new())
	_errand.play(_step, true)
	for number: int in [1, 2] as Array[int]:
		_player.teleport(_flower(number))
		await _ticks(4)
	var guards: Array[Walker] = _errand.get("_guards")
	check(guards.is_empty(), "not yet")
	_player.teleport(_flower(3))
	await _ticks(4)
	check_eq(guards.size(), (_step["guards"]["places"] as Array).size(), "after the third")
	check(_session.enemies.is_empty(), "and nobody is an enemy")
	await _ticks(60 * 12)
	for guard: Walker in guards:
		var gap: float = guard.global_position.distance_to(_player.global_position)
		check(gap > 3.5 and gap < 12.0, "behind them, at %.1f m" % gap)
	var hive: Vector3 = _level().point(&"hive")
	var closest: float = INF
	_player.teleport(hive)
	for i: int in 60 * 15:
		await _ticks(1)
		for guard: Walker in guards:
			if is_instance_valid(guard):
				closest = minf(closest, guard.global_position.distance_to(hive))
	check(closest > Bees.HIVE_DISTANCE - 1.0, "never close to the hive: %.1f" % closest)
	_teardown()


func test_whoever_stands_still() -> void:
	await _setup(&"bees", Bees.new())
	_errand.play(_step, true)
	await _stand(60.0)
	check(_errand.is_active() and _hud.goal.is_finite(), "they wait")
	await _follow(func() -> bool: return _ends > 0, 180.0)
	check_eq(_ends, 1)
	_teardown()


func test_whoever_wanders() -> void:
	await _setup(&"bees", Bees.new())
	_errand.play(_step, true)
	for turns: int in 2:
		await _wander(60.0, turns)
	await _follow(func() -> bool: return _ends > 0, 180.0)
	check_eq(_ends, 1)
	check_eq(_acts.count(&"bees_home"), 1)
	_teardown()


func test_it_can_stop_at_any_tick() -> void:
	await _setup(&"bees", Bees.new())
	await _stop_anywhere(14, 1800)
	check(_marked().is_empty(), "no bed shines")
	check((_errand.get("_guards") as Array).is_empty(), "nobody follows")
	_teardown()


func test_a_pause() -> void:
	await _setup(&"bees", Bees.new())
	_errand.play(_step, true)
	await _ticks(60)
	await _check_pause()
	_teardown()

extends ErrandCase
## The leaps from one slab to the next one.

func test_with_one_finger() -> void:
	await _play_whole(&"leap_out", Leap.new(), SettingsData.Hands.LEFT, true, 90.0)
	await _play_whole(&"leap_back_1", Leap.new(), SettingsData.Hands.RIGHT, true, 60.0)


func test_with_keys() -> void:
	await _play_whole(&"leap_back_2", Leap.new(), SettingsData.Hands.RIGHT, false, 60.0)
	await _play_whole(&"leap_home", Leap.new(), SettingsData.Hands.LEFT, false, 90.0)


func _phase() -> int:
	return _errand.get("_phase")


## In the air, over the first slab that this step leaves.
func _take_off() -> void:
	_errand.play(_step, true)
	_player.teleport(_level().point(_step["jumps"][_errand.get("_index")]["from"]))
	await _until(func() -> bool: return _phase() == Leap.Phase.FLYING, 200)


func test_the_circle_takes_a_second() -> void:
	await _setup(&"leap_out", Leap.new())
	_errand.play(_step, true)
	var from: Vector3 = _level().point(_step["jumps"][0]["from"])
	_player.teleport(from)
	await _ticks(40)
	check(_errand.get("_filled") as float > 0.5, "it fills up")
	_player.teleport(from + Vector3(0, 0, 4.5))
	await _ticks(3)
	check_eq(_errand.get("_filled"), 0.0, "nothing is left of it outside")
	check_eq(_phase(), Leap.Phase.WALKING)
	_player.teleport(from)
	await _ticks(50)
	check_eq(_phase(), Leap.Phase.WALKING, "from the beginning")
	await _ticks(20)
	check_eq(_phase(), Leap.Phase.FLYING, "a second is enough")
	_teardown()


## Whatever they press in the air, they come down in the circle, on their feet.
func test_they_always_land() -> void:
	await _setup(&"leap_out", Leap.new())
	var ways: Array[Vector2] = [Vector2.ZERO, Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]
	for i: int in ways.size():
		_errand.stop()
		await _take_off()
		var to: Vector3 = _level().point(_step["jumps"][0]["to"])
		var highest: float = 0.0
		var ticks: int = 0
		_walk(ways[i])
		while _phase() == Leap.Phase.FLYING and ticks < 60 * 12:
			await _ticks(1)
			ticks += 1
			highest = maxf(highest, _player.global_position.y)
			_player.look_yaw += 0.02
		_walk(Vector2.ZERO)
		var off: Vector3 = _player.global_position - to
		check(Vector2(off.x, off.z).length() <= Leap.RADIUS, "%s: in the circle, %.1f m off" % [ways[i], Vector2(off.x, off.z).length()])
		check(absf(off.y) < 0.3, "on the floor: %.2f" % off.y)
		check(highest > 3.0, "high: %.1f" % highest)
		check_near(ticks * TICK, _step["jumps"][0]["seconds"], 0.1, "in its time")
	_teardown()


func test_they_go_up_and_come_down_without_jerks() -> void:
	var last: float = 0.0
	var fastest: float = 0.0
	for i: int in 101:
		var height: float = Leap.rise(i / 100.0)
		check(height >= 0.0 and height <= 1.0, "within its height")
		fastest = maxf(fastest, absf(height - last))
		last = height
	check_near(Leap.rise(1.0), 0.0, 0.0001)
	check_near(Leap.rise(0.5), 1.0, 0.0001, "the highest in the middle")
	check(fastest < 0.09, "nobody is thrown: %.3f" % fastest)


func test_a_launch_pushes_them_the_other_way() -> void:
	await _setup(&"leap_out", Leap.new())
	var pieces: Array[Debris] = []
	for i: int in 3:
		pieces.append(_session.spawner.drop_at(Debris.Kind.CRATE, _player.global_position + Vector3(i, 1, 0)))
	_vortex.carry(pieces)
	await _take_off()
	await _ticks(40)
	var before: Vector3 = _errand.get("_aside")
	_player.look_yaw = PI / 2.0
	await _ticks(2)
	_vortex.call("_launch")
	await _ticks(40)
	var aside: Vector3 = _errand.get("_aside")
	check(aside.x - before.x > 0.6, "pushed to the right: %s" % aside)
	_teardown()


## Nothing holds them for a while: they go on going up, with no music, and something slows them down.
func test_nothing_holds_them() -> void:
	await _setup(&"leap_home", Leap.new())
	var floated: Array[bool] = []
	(_errand as Leap).floated.connect(func(is_on: bool) -> void: floated.append(is_on))
	_errand.play(_step, true)
	_errand.set("_index", 1)
	_errand.call("_wait_for_jump")
	_player.teleport(_level().point(&"back_4"))
	await _until(func() -> bool: return not floated.is_empty(), 60 * 10)
	check_eq(floated, [true] as Array[bool], "let go")
	check(not _vortex.model.item_ids().is_empty(), "with something to launch")
	var from: float = _player.global_position.y
	var speed: float = _errand.get("_climb_speed")
	await _ticks(30)
	check(_player.global_position.y > from + 0.4, "it goes on: %.1f m" % (_player.global_position.y - from))
	_vortex.call("_launch")
	await _ticks(2)
	check(_errand.get("_climb_speed") as float < speed * 0.6, "a launch slows it down")
	await _until(func() -> bool: return floated.size() > 1, 60 * 6)
	check_eq(floated, [true, false] as Array[bool], "and then it is held again")
	await _until(func() -> bool: return _ends > 0, 60 * 20)
	check(_player.global_position.y < 0.3, "back on the floor")
	_teardown()


func test_whoever_stands_still() -> void:
	await _setup(&"leap_out", Leap.new())
	_errand.play(_step, true)
	await _stand(30.0)
	check(_errand.is_active(), "it waits")
	await _follow(func() -> bool: return _ends > 0, 90.0)
	check_eq(_ends, 1)
	_teardown()


func test_whoever_wanders() -> void:
	for id: StringName in [&"leap_out", &"leap_home"] as Array[StringName]:
		await _setup(id, Leap.new())
		_errand.play(_step, true)
		for turns: int in 2:
			await _wander(40.0, turns)
		await _follow(func() -> bool: return _ends > 0, 90.0)
		check_eq(_ends, 1, "%s, at %s" % [id, _player.global_position])
		_teardown()


func test_it_can_stop_at_any_tick() -> void:
	for id: StringName in [&"leap_out", &"leap_home"] as Array[StringName]:
		await _setup(id, Leap.new())
		await _stop_anywhere(12, 700)
		_teardown()


func test_a_pause_in_the_air() -> void:
	await _setup(&"leap_out", Leap.new())
	await _take_off()
	await _ticks(60)
	check(_player.global_position.y > 1.0, "high")
	await _check_pause()
	_teardown()

extends ErrandCase
## The line that nobody crosses, and what happens to who does.

func test_with_one_finger() -> void:
	await _play_whole(&"hangar_line", Tether.new(), SettingsData.Hands.LEFT, true, 90.0)


func test_with_the_keys_of_the_right_hand() -> void:
	await _play_whole(&"hangar_line", Tether.new(), SettingsData.Hands.RIGHT, false, 90.0)


## The last words are cut: they are shown, and never whole for long.
func test_the_pull_grows_with_each_metre() -> void:
	await _setup(&"hangar_line", Tether.new())
	var line: Vector3 = _level().point(&"line")
	_player.teleport(line + Vector3(0, 0, 3))
	_errand.play(_step, false)
	await _ticks(30)
	check_eq(_player.drag, Vector3.ZERO, "nothing on this side")
	var last: float = 0.0
	var trembles: float = 0.0
	_walk_to(_level().point(&"lever"))
	for i: int in 60 * 12:
		await _ticks(1)
		if (_errand.get("_phase") as int) != Tether.Phase.GOING:
			break
		var part: float = _errand.call("_part")
		if part > 0.0:
			check(_player.drag.length() >= last - 0.05, "more each time: %.2f" % _player.drag.length())
			check(_player.drag.z >= 0.0, "back")
			last = _player.drag.length()
			trembles = maxf(trembles, _session.rumble)
	check(last > 4.0, "it pulls: %.1f" % last)
	check(trembles > 0.15, "and everything trembles")
	check(_player.global_position.z > _level().point(&"lever").z + 1.0, "nobody gets there: %s" % _player.global_position)
	_teardown()


func test_the_words_are_cut_in_the_middle() -> void:
	await _setup(&"hangar_line", Tether.new())
	_errand.play(_step, false)
	_player.teleport(_level().point(&"limit"))
	var last: String = _errand.get("_last_words")
	check(last.ends_with("—"), "they are written like that")
	await _until(func() -> bool: return _said.has(last), 900)
	check(_said.has(last), "they are heard, even by who runs")
	await _until(func() -> bool: return _acts.has(&"engine_torn"), 400)
	check_eq(_acts, [&"engine_torn"] as Array[StringName])
	check(not _hud.barks.is_busy(), "and then nothing")
	_teardown()


## It takes them home, whatever they do.
func test_it_takes_back_whoever_does_nothing() -> void:
	await _setup(&"hangar_line", Tether.new())
	_errand.play(_step, false)
	_player.teleport(_level().point(&"limit"))
	await _until(func() -> bool: return _acts.has(&"engine_torn"), 900)
	var ticks: int = 0
	while _ends == 0 and ticks < 60 * 40:
		await _ticks(1)
		ticks += 1
	check_eq(_ends, 1, "with nothing pressed, at %s" % _player.global_position)
	check(_player.global_position.distance_to(_level().point(&"line_home")) < 5.0, "home")
	_check_done()
	_check_clean()
	_teardown()


func test_nor_can_they_fight_it() -> void:
	await _setup(&"hangar_line", Tether.new())
	_errand.play(_step, false)
	_player.teleport(_level().point(&"limit"))
	await _until(func() -> bool: return _acts.has(&"engine_torn"), 900)
	var ticks: int = 0
	while _ends == 0 and ticks < 60 * 60:
		_walk_to(_level().point(&"lever"))
		await _ticks(6)
		ticks += 6
	_walk(Vector2.ZERO)
	check_eq(_ends, 1, "even running north all the time, at %s" % _player.global_position)
	_teardown()


## Twelve seconds after the line it gives way, wherever they are.
func test_whoever_stops_halfway() -> void:
	await _setup(&"hangar_line", Tether.new())
	_errand.play(_step, false)
	_player.teleport(_level().point(&"line") + Vector3(0, 0, -5))
	await _until(func() -> bool: return _acts.has(&"engine_torn"), 60 * 25)
	check(_acts.has(&"engine_torn"), "it happens anyway")
	await _until(func() -> bool: return _ends > 0, 60 * 40)
	check_eq(_ends, 1)
	_teardown()


## Behind something, at both sides of the way.
func test_from_any_corner_of_the_other_side() -> void:
	await _setup(&"hangar_line", Tether.new())
	for from: Vector3 in [Vector3(-22, 0, -28), Vector3(22, 0, -28), Vector3(-12, 0, -24), Vector3(10, 0, -26), Vector3(22, 0, -16)] as Array[Vector3]:
		_ends = 0
		_session.restart()
		await _ticks(3)
		_errand.play(_step, false)
		_player.teleport(from)
		await _until(func() -> bool: return _ends > 0, 60 * 60)
		check_eq(_ends, 1, "from %s, at %s" % [from, _player.global_position])
	_teardown()


func test_whoever_stands_still_on_this_side() -> void:
	await _setup(&"hangar_line", Tether.new())
	_errand.play(_step, true)
	await _stand(60.0)
	check(_errand.is_active() and _hud.goal.is_finite() and _acts.is_empty(), "it waits")
	await _wander(60.0, 1)
	await _follow(func() -> bool: return _ends > 0, 90.0)
	check_eq(_ends, 1)
	_check_done()
	_teardown()


func test_it_can_stop_at_any_tick() -> void:
	await _setup(&"hangar_line", Tether.new())
	await _stop_anywhere(16, 960)
	_teardown()


func test_a_pause() -> void:
	await _setup(&"hangar_line", Tether.new())
	_errand.play(_step, false)
	_player.teleport(_level().point(&"line") + Vector3(0, 0, -5))
	await _ticks(30)
	await _check_pause()
	_teardown()


# ---- In the rest of the steps of that place

func test_the_line_is_kept_all_the_time() -> void:
	await _setup(&"hangar_back", Stroll.new())
	var keeper: LineKeeper = LineKeeper.new()
	keeper.session = _session
	keeper.player = _player
	_main.add_child(keeper)
	keeper.watch()
	_errand.play(_step, true)
	_player.teleport(_level().point(&"line") + Vector3(0, 0, 1))
	_walk_to(_level().point(&"lever"))
	await _ticks(60 * 12)
	var over: float = _level().point(&"line").z - _player.global_position.z
	check(over > 1.0 and over < LineKeeper.REACH + 0.3, "softly, up to there: %.1f" % over)
	_walk(Vector2.ZERO)
	await _ticks(60 * 12)
	check(_player.global_position.z > _level().point(&"line").z - 0.6, "and back: %.1f" % _player.global_position.z)
	check(_session.rumble == 0.0, "nothing trembles")
	keeper.stop()
	check_eq(_player.tide, Vector3.ZERO)
	_teardown()

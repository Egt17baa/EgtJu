extends ErrandCase
## To take something heavy somewhere, behind them. The real hangar is played in test_errand_sounds and by the bot.

func _init() -> void:
	_is_plain = true


func test_with_one_finger() -> void:
	await _play_whole(&"tow_container", Tow.new(), SettingsData.Hands.LEFT, true, 120.0)
	await _play_whole(&"tow_engine_1", Tow.new(), SettingsData.Hands.RIGHT, true, 120.0)


func test_with_keys() -> void:
	await _play_whole(&"tow_engine_2", Tow.new(), SettingsData.Hands.RIGHT, false, 120.0)
	await _play_whole(&"tow_container", Tow.new(), SettingsData.Hands.LEFT, false, 120.0)


func _hook() -> Node3D:
	_errand.play(_step, true)
	var load: Node3D = _level().tow_load(_step["load"])
	_player.teleport(load.global_position + Vector3(0, 0, _errand.call("_hook_reach") - 0.1))
	await _ticks(3)
	return load


func test_it_is_tied_by_coming_close() -> void:
	await _setup(&"tow_container", Tow.new())
	_errand.play(_step, true)
	var load: Node3D = _level().tow_load(&"container")
	check(_hud.goal.distance_to(load.global_position) < 2.0, "the arrow goes to it")
	await _ticks(120)
	check(_vortex.can_take, "free until then")
	check(not (_errand.get("_thread") as Node3D).visible, "no thread yet")
	var from: Vector3 = load.global_position
	_player.teleport(from + Vector3(0, 0, 3.4))
	await _ticks(3)
	await _frames(2)
	check(not _vortex.can_take and not _vortex.can_launch, "the glove is busy")
	check((_errand.get("_thread") as Node3D).visible, "a thread of light")
	check(_hud.goal.distance_to(_level().point(&"container_to")) < 2.0, "and now to its place")
	_teardown()


## It is hard to start, and does not stop at once.
func test_it_weighs() -> void:
	await _setup(&"tow_container", Tow.new())
	var load: Node3D = await _hook()
	var from: Vector3 = load.global_position
	_walk_to(_player.global_position + Vector3(0, 0, 20))
	await _ticks(30)
	check(_flat_speed() < _step["speed"] * 0.8, "half a second later they hardly move: %.1f" % _flat_speed())
	await _ticks(170)
	var pace: float = _step["speed"]
	check_near(_flat_speed(), pace, 0.25, "and then, slowly")
	check(load.global_position.distance_to(from) > 2.0, "it comes behind")
	_walk(Vector2.ZERO)
	await _ticks(12)
	var at: Vector3 = load.global_position
	await _ticks(40)
	check(load.global_position.distance_to(at) > 0.15, "it does not stop at once")
	var gap: float = load.global_position.distance_to(_player.global_position)
	check(gap > 2.0 and gap < 6.5, "nor gets there: %.1f" % gap)
	await _ticks(120)
	at = load.global_position
	await _ticks(60)
	check(load.global_position.distance_to(at) < 0.02, "it rests")
	_teardown()


func _flat_speed() -> float:
	return Vector2(_player.velocity.x, _player.velocity.z).length()


## The place says how it lies there, and it gets there turning, never in one go.
func test_it_turns_into_its_place() -> void:
	for id: StringName in [&"tow_container", &"tow_engine_1", &"tow_engine_2"] as Array[StringName]:
		await _setup(id, Tow.new())
		_errand.play(_step, true)
		var load: Node3D = _level().tow_load(_step["load"])
		var yaws: Array[float] = [load.global_rotation.y]
		var look: Callable = func() -> void: yaws.append(load.global_rotation.y)
		tree.physics_frame.connect(look)
		await _follow(func() -> bool: return _ends > 0, 60.0)
		await _ticks(10)
		tree.physics_frame.disconnect(look)
		var most: float = 0.0
		for i: int in yaws.size() - 1:
			most = maxf(most, absf(angle_difference(yaws[i], yaws[i + 1])))
		var last: float = yaws.back()
		check(_ends == 1, "%s: done" % id)
		check(most < 0.12, "%s: %.0f degrees in one tick" % [id, rad_to_deg(most)])
		check_near(absf(angle_difference(last, _level().tow_turn(_step["load"], _step["to"]))), 0.0, 0.02, "%s: as the place says" % id)
		_teardown()


## What it leaves in its place is where the place itself would put it.
func test_it_ends_in_its_place() -> void:
	await _setup(&"tow_container", Tow.new())
	var load: Node3D = await _hook()
	var to: Vector3 = _level().point(&"container_to")
	_player.teleport(to)
	await _until(func() -> bool: return _acts.has(&"container_placed"), 600)
	check(load.global_position.distance_to(to) < 0.05, "in its place: %s" % load.global_position)
	check(_player.global_position.distance_to(to) > 2.0, "with nobody under it")
	_teardown()


func test_what_lies_in_its_way_goes_aside() -> void:
	await _setup(&"tow_container", Tow.new())
	var load: Node3D = await _hook()
	var piece: Debris = Debris.create(Debris.Kind.CRATE)
	piece.position = load.global_position + Vector3(0.3, 0.5, 5.0)
	_main.get_node("World/DebrisSpawner").add_child(piece)
	_walk_to(_player.global_position + Vector3(0, 0, 20))
	for i: int in 60 * 6:
		await _ticks(1)
		var away: Vector3 = load.global_basis.orthonormalized().inverse() * (piece.global_position - load.global_position)
		check(absf(away.x) > 0.7 or absf(away.z) > 1.9 or i < 5, "never inside: %s" % away)
	_teardown()


## The load has no body: it must not go over them, whatever they do.
func test_it_never_goes_over_them() -> void:
	await _setup(&"tow_container", Tow.new())
	var load: Node3D = await _hook()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3
	var inside: int = 0
	for i: int in 24:
		if i % 3 == 0:
			_walk_to(load.global_position)
		else:
			_player.look_yaw = rng.randf_range(-PI, PI)
			_walk(Vector2.UP)
		for tick: int in 70:
			await _ticks(1)
			var away: Vector3 = load.global_basis.orthonormalized().inverse() * (_player.global_position - load.global_position)
			inside += 1 if absf(away.x) < 1.0 and absf(away.z) < 2.3 else 0
	check(inside == 0, "they are never in it: %d ticks" % inside)
	_teardown()


func test_whoever_stands_still() -> void:
	await _setup(&"tow_engine_1", Tow.new())
	await _hook()
	await _stand(60.0)
	check(_errand.is_active() and _hud.goal.is_finite(), "it waits")
	await _follow(func() -> bool: return _ends > 0, 120.0)
	check_eq(_ends, 1)
	_check_done()
	_teardown()


func test_whoever_wanders_with_it() -> void:
	for id: StringName in [&"tow_container", &"tow_engine_2"] as Array[StringName]:
		await _setup(id, Tow.new())
		await _hook()
		var load: Node3D = _level().tow_load(_step["load"])
		for turns: int in 2:
			await _wander(40.0, turns)
			check(_ends > 0 or load.global_position.distance_to(_player.global_position) < 12.0, "it stays with them")
			check(_level().is_inside(load.global_position + Vector3.UP), "in the place")
		await _follow(func() -> bool: return _ends > 0, 120.0)
		check_eq(_ends, 1, "%s, from %s" % [id, _player.global_position])
		_check_done()
		_teardown()


## With what they tow between them and the circle, and walking straight to it: it is no wall.
func test_it_does_not_stop_who_goes_back_past_it() -> void:
	for at: Vector3 in [Vector3(-6, 0, 24), Vector3(6, 0, 26.6), Vector3(4, 0, 0)] as Array[Vector3]:
		for angle: float in [0.0, PI / 2.0, PI / 5.0] as Array[float]:
			await _setup(&"tow_container", Tow.new())
			var load: Node3D = await _hook()
			var name: String = "it is at %s, turned %.1f" % [at, angle]
			load.global_position = at
			load.global_rotation.y = angle
			var away: Vector3 = (_level().point(&"container_to")).direction_to(at)
			var behind: Vector3 = at + away * 3.0
			behind.z = minf(behind.z, 27.5)
			_player.teleport(behind)
			(_errand.get("_trail") as PackedVector3Array).clear()
			_errand.set("_trail", PackedVector3Array([at, behind]))
			_errand.set("_speed", 0.0)
			await _follow(func() -> bool: return _ends > 0, 45.0)
			check_eq(_ends, 1, "%s: they end at %s" % [name, _player.global_position])
			_teardown()


func test_it_can_stop_at_any_tick() -> void:
	await _setup(&"tow_container", Tow.new())
	await _stop_anywhere(16, 1200)
	check(not (_errand.get("_thread") as Node3D).visible, "no thread stays")
	_teardown()


func test_a_pause() -> void:
	await _setup(&"tow_container", Tow.new())
	var load: Node3D = await _hook()
	_walk_to(_player.global_position + Vector3(0, 0, 20))
	await _ticks(120)
	var at: Vector3 = load.global_position
	_session.set_paused(true)
	await _ticks(60)
	check_eq(load.global_position, at)
	_session.set_paused(false)
	await _check_pause()
	_teardown()

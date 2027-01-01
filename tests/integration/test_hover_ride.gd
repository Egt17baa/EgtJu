extends ErrandCase
## The engine that no longer weighs: carried through the air ahead of the glove, and flown with them on it.

func _init() -> void:
	_is_plain = true


func test_hover_with_one_finger_and_with_keys() -> void:
	await _play_whole(&"tow_engine_1", Hover.new(), SettingsData.Hands.LEFT, true, 60.0)
	await _play_whole(&"tow_engine_1", Hover.new(), SettingsData.Hands.RIGHT, false, 60.0)
	await _play_whole(&"tow_engine_1", Hover.new(), SettingsData.Hands.BOTH, false, 60.0)


func test_ride_with_one_finger_and_with_keys() -> void:
	await _play_whole(&"tow_engine_2", Ride.new(), SettingsData.Hands.LEFT, true, 60.0)
	await _play_whole(&"tow_engine_2", Ride.new(), SettingsData.Hands.RIGHT, false, 60.0)
	await _play_whole(&"tow_engine_2", Ride.new(), SettingsData.Hands.BOTH, false, 60.0)


## In the hall as it is, where it hangs in its column and ends in the ship.
func test_in_the_real_hangar() -> void:
	_is_plain = false
	await _play_whole(&"tow_engine_1", Hover.new(), SettingsData.Hands.LEFT, true, 60.0)
	await _play_whole(&"tow_engine_1", Hover.new(), SettingsData.Hands.RIGHT, false, 60.0)
	await _play_whole(&"tow_engine_2", Ride.new(), SettingsData.Hands.LEFT, true, 60.0)
	await _play_whole(&"tow_engine_2", Ride.new(), SettingsData.Hands.RIGHT, false, 60.0)
	_is_plain = true


func test_it_goes_where_they_look() -> void:
	_is_plain = false
	await _setup(&"tow_engine_1", Hover.new())
	_errand.play(_step, true)
	var engine: Node3D = _level().tow_load(&"engine")
	_player.teleport(Vector3(18.5, 0, 7.5))
	await _ticks(70)
	check(engine.global_position.y > 1.5, "off the floor: %.1f" % engine.global_position.y)
	check(not _vortex.can_take, "the glove is busy")
	# They turn: it goes round with some delay, and never through them.
	_player.teleport(Vector3(16, 0, 11))
	var most: float = 0.0
	for turn: float in [0.0, 1.5, 3.0, -1.5] as Array[float]:
		_player.look_yaw = turn
		var before: Vector3 = engine.global_position
		for i: int in 100:
			await _ticks(1)
			most = maxf(most, engine.global_position.distance_to(before) * 60.0)
			before = engine.global_position
	check(most < 14.0, "never in one go: %.1f m/s" % most)
	check(_ends == 0 and _errand.is_active(), "and it waits for them")
	_errand.stop()
	_check_clean()
	_teardown()
	_is_plain = true


## In the air it is as solid as on the floor, for the scrap and for what is launched.
func test_it_is_solid_in_the_air() -> void:
	_is_plain = false
	await _setup(&"tow_engine_1", Hover.new())
	_errand.play(_step, true)
	_player.teleport(Vector3(18.5, 0, 7.5))
	await _ticks(80)
	var body: MovingLoad = MovingLoad.active.filter(func(one: MovingLoad) -> bool: return one.get_parent() == _session.arena)[0]
	var worst: float = 0.0
	var pieces: Array[Debris] = []
	for i: int in 5:
		var piece: Debris = Debris.create(Debris.Kind.CRATE)
		piece.position = body.global_position + Vector3(0, 4.5 + i, 0)
		_main.get_node("World/DebrisSpawner").add_child(piece)
		pieces.append(piece)
	var thrown: Debris = Debris.create(Debris.Kind.CRATE)
	thrown.position = body.global_position + Vector3(0, 1.2, 9)
	_main.get_node("World/DebrisSpawner").add_child(thrown)
	thrown.capture(Vector3.UP)
	thrown.launch(thrown.global_transform, Vector3.FORWARD, 10.0)
	var hits: Array[int] = [0]
	thrown.impacted.connect(func(_piece: Debris, target: Node3D, _at: Vector3) -> void: hits[0] += 1 if target == body else 0)
	for i: int in 240:
		_player.look_yaw = sin(i * 0.03) * 1.2
		await _ticks(1)
		if not is_instance_valid(body):
			break
		for piece: Debris in pieces:
			if i > 20:
				worst = maxf(worst, body.depth(piece))
	check_eq(hits[0], 1, "what is launched at it stops there")
	check(worst < 0.2, "nothing goes through it: %.2f m" % worst)
	_teardown()
	_is_plain = true


## Whoever flies at everything there is, and never where they are told, is always over the hall and well.
func test_nobody_falls_nor_gets_lost_on_it() -> void:
	_is_plain = false
	await _setup(&"tow_engine_2", Ride.new())
	_errand.play(_step, true)
	_player.teleport(Vector3(1, 0, 5.5))
	await _until(func() -> bool: return (_errand as Ride).is_riding(), 200)
	check((_errand as Ride).is_riding(), "they are on it")
	for yaw: float in [0.0, -1.57, 3.14, 1.57, -0.8, 2.4] as Array[float]:
		_player.look_yaw = yaw
		_walk(Vector2.UP)
		for i: int in 120:
			await _ticks(1)
			if _ends > 0 or not (_errand as Ride).is_riding():
				break
			var at: Vector3 = _player.global_position
			check(at.y > 3.0 and at.y < 16.0 and absf(at.x) < 25.0 and at.z > -14.5 and at.z < 29.0, "over the hall: %s" % at)
	_walk(Vector2.ZERO)
	_errand.stop()
	await _ticks(60)
	check(not _player.is_carried and _player.is_on_floor(), "and on the floor if it is stopped")
	_teardown()
	_is_plain = true


## Straight to each circle, over the ships and whatever there is, as anybody would: what is not seen does not stop it.
func test_straight_over_the_ships() -> void:
	_is_plain = false
	for first: Vector3 in [Vector3(-14, 0, 2.5), Vector3(-19, 0, 14), Vector3(15, 0, 18)] as Array[Vector3]:
		await _setup(&"tow_engine_2", Ride.new())
		var ride: Ride = _errand as Ride
		_errand.play(_step, true)
		_player.teleport(Vector3(1, 0, 5.5))
		await _until(ride.is_riding, 200)
		var ticks: int = 0
		var ways: Array = ride.get("_ways")
		while ride.is_riding() and ticks < 900:
			var aim: Vector3 = first if ticks < 240 else ways[ride.get("_index")]
			_player.look_yaw = Assist.angles_to(_player.global_position, aim).x
			_walk(Vector2.UP)
			await _ticks(1)
			ticks += 1
		check(not ride.is_riding(), "by %s: in the ship in %d ticks, or at %s" % [first, ticks, _player.global_position])
		_walk(Vector2.ZERO)
		_errand.stop()
		_teardown()
	_is_plain = true


## If something is in its way for good, it goes through it in the end, and not only for a tick.
func test_nothing_holds_it_for_ever() -> void:
	await _setup(&"tow_engine_2", Ride.new())
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(1, 40, 40)
	shape.shape = box
	wall.add_child(shape)
	wall.collision_layer = Level.LAYER_WORLD
	wall.position = Vector3(8, 0, 0)
	_session.arena.add_child(wall)
	var thing: Node3D = Node3D.new()
	_session.arena.add_child(thing)
	var load: FloatingLoad = FloatingLoad.new(thing, AABB(Vector3(-1, 0, -1), Vector3(2, 2, 2)), _session.arena)
	for i: int in 540:
		load.move(Vector3(6, 0, 0), 3.0, NAN, 1.0 / 60.0)
		await _ticks(1)
	check(thing.global_position.x > 10.0, "past it: %s" % thing.global_position)
	load.free_body()
	thing.free()
	wall.free()
	_teardown()


func test_left_at_any_moment() -> void:
	await _setup(&"tow_engine_1", Hover.new())
	await _stop_anywhere(5, 420)
	_teardown()
	await _setup(&"tow_engine_2", Ride.new())
	await _stop_anywhere(5, 420)
	_teardown()

extends ErrandCase
## What a zone of gravity does to everybody, and that nothing of it is left. In the plain hangar.

var _keeper: GravityKeeper


func _init() -> void:
	_is_plain = true


func _open(kind: GravityField.Kind, at: Vector3, more: Dictionary = {}) -> GravityZone:
	await _setup(&"tow_container", Tow.new())
	for piece: Debris in Debris.active.duplicate() as Array[Debris]:
		piece.free()
	_keeper = _main.find_children("*", "GravityKeeper", true, false)[0]
	_keeper.close()
	var place: Dictionary = {"kind": kind, "at": at, "radius": 2.4, "height": 6.0}
	place.merge(more, true)
	return _keeper.add(place)


func _piece(at: Vector3) -> Debris:
	var piece: Debris = Debris.create(Debris.Kind.CRATE, 0)
	piece.position = at
	_main.get_node("World/DebrisSpawner").add_child(piece)
	return piece


func test_a_lift_takes_the_player_up_and_they_come_down() -> void:
	var zone: GravityZone = await _open(GravityField.Kind.LIFT, Vector3(0, 0, 12))
	_player.teleport(Vector3(0, 0, 12))
	await _ticks(150)
	check(absf(_player.global_position.y - zone.hold()) < 0.5, "held at %.1f" % _player.global_position.y)
	check(zone.covers(_player.global_position), "in it")
	# They steer, and get out of it by themselves.
	_player.look_yaw = 0.0
	_walk(Vector2.UP)
	var ticks: int = 0
	while zone.covers(_player.global_position) and ticks < 200:
		await _ticks(1)
		ticks += 1
	check(ticks < 90, "they get out of it in %d ticks" % ticks)
	await _ticks(80)
	_walk(Vector2.ZERO)
	check(_player.is_on_floor() and _player.global_position.y < 0.1, "and come down")
	_teardown()


## It lets go of them when it stops, and tells it before.
func test_its_beat() -> void:
	var zone: GravityZone = await _open(GravityField.Kind.LIFT, Vector3(0, 0, 12), {"on": 3.0, "off": 3.0})
	var told: Array[bool] = []
	var turned: Array[bool] = []
	zone.told.connect(func(_z: GravityZone, will_be_on: bool) -> void:
		told.append(will_be_on)
		check_eq(turned.size(), told.size() - 1, "before it happens"))
	zone.turned.connect(func(_z: GravityZone, is_on: bool) -> void: turned.append(is_on))
	_player.teleport(Vector3(0, 0, 12))
	await _ticks(170)
	check(_player.global_position.y > 3.0, "up: %.1f" % _player.global_position.y)
	await _ticks(100)
	check(_player.is_on_floor(), "and down")
	await _ticks(180)
	check(_player.global_position.y > 3.0, "and up again")
	check_eq(told.slice(0, 2), [false, true] as Array[bool])
	check_eq(turned.slice(0, 2), [false, true] as Array[bool])
	_teardown()


func test_the_light_ones_float_and_the_heavy_ones_do_not() -> void:
	var zone: GravityZone = await _open(GravityField.Kind.LIFT, Vector3(0, 0, 0), {"radius": 4.0})
	_player.teleport(Vector3(0, 0, 14))
	var fired: Array[int] = [0]
	_session.shot_fired.connect(func(_shot: Projectile) -> void: fired[0] += 1)
	var light: Array[Enemy] = [_session.spawn_enemy(&"walker", Vector3(0, 1.2, 1.5)), _session.spawn_enemy(&"drone", Vector3(1.5, 2.5, -1))]
	var heavy: Enemy = _session.spawn_enemy(&"escort", Vector3(-1.5, 1.4, -1))
	await _ticks(60)
	for one: Enemy in light:
		check(one.is_held(), "%s is held" % one.kind)
	# Each has a height of its own, from 2 m on; on the floor it is at 1.2.
	check(light[0].global_position.y > 1.7, "off the floor: %.1f" % light[0].global_position.y)
	check(not heavy.is_held() and heavy.global_position.y < 2.2, "the escort is not: %.1f" % heavy.global_position.y)
	await _ticks(120)
	check(not light[0].is_charging(), "it can do nothing")
	# Some seconds, and then it is let go, and not taken again at once.
	await _ticks(180)
	check(not light[0].is_held(), "not for ever")
	await _ticks(60)
	check(not light[0].is_held() and light[0].global_position.y < 1.6, "it walks again: %.1f" % light[0].global_position.y)
	check(zone.is_on, "although the zone goes on")
	_session.clear_enemies()
	_teardown()


## What lies around goes to it and hangs there, and the vortex takes it from it.
func test_the_store() -> void:
	await _open(GravityField.Kind.LIFT, Vector3(0, 0, 12))
	_player.teleport(Vector3(12, 0, -6))
	var pieces: Array[Debris] = []
	for i: int in 6:
		pieces.append(_piece(Vector3(0, 0.4, 12) + Vector3(1.2 + 0.8 * i, 0, 0).rotated(Vector3.UP, i * 1.1)))
	await _ticks(420)
	var up: int = pieces.filter(func(piece: Debris) -> bool: return piece.global_position.y > 1.0).size()
	check(up >= 5, "%d of 6 hang" % up)
	for piece: Debris in pieces:
		check(piece.linear_velocity.length() < 3.0, "calm: %.1f m/s" % piece.linear_velocity.length())
	_player.teleport(Vector3(0, 0, 17))
	_vortex.can_take = true
	var absorb: Callable = func() -> void: _player.intent.absorb = true
	for i: int in 120:
		absorb.call()
		_vortex.call("_pull", TICK)
		await _ticks(1)
	check(_vortex.model.item_ids().size() >= 4, "from the floor: %d" % _vortex.model.item_ids().size())
	_teardown()


func test_adrift() -> void:
	var zone: GravityZone = await _open(GravityField.Kind.ZERO, Vector3(0, 0, 8), {"radius": 8.0, "height": 5.0})
	_player.teleport(Vector3(0, 0, 14))
	_player.look_yaw = 0.0
	await _ticks(60)
	check(absf(_player.global_position.y - zone.hold()) < 0.5, "off the floor: %.1f" % _player.global_position.y)
	_walk(Vector2.UP)
	await _ticks(60)
	_walk(Vector2.ZERO)
	var from: Vector3 = _player.global_position
	await _ticks(40)
	check(_player.global_position.distance_to(from) > 1.5, "they go on when they let go: %.1f m" % _player.global_position.distance_to(from))
	await _ticks(120)
	check(_player.velocity.length() < 1.0, "and stop")
	_teardown()


func test_heavy() -> void:
	await _open(GravityField.Kind.HEAVY, Vector3(0, 0, 8), {"radius": 5.0, "height": 7.0})
	_player.teleport(Vector3(0, 0, 12.5))
	_player.look_yaw = 0.0
	_walk(Vector2.UP)
	await _ticks(40)
	var pace: float = _flat_speed()
	check(pace < Player.BASE_SPEED * 0.85 and pace > Player.BASE_SPEED * 0.7, "a little slower: %.1f" % pace)
	_walk(Vector2.ZERO)
	var inside: Debris = _piece(Vector3(2, 6, 8))
	var outside: Debris = _piece(Vector3(12, 6, 8))
	await _ticks(35)
	check(inside.global_position.y < outside.global_position.y - 1.0, "it falls harder")
	# What is launched down through it weighs more, once.
	var piece: Debris = _piece(Vector3(0, 6, 11))
	piece.capture(Vector3.UP)
	piece.launch(piece.global_transform, Vector3(0, -0.6, -1).normalized(), 10.0)
	await _ticks(5)
	check_near(piece.damage, 10.0 * GravityField.HEAVY_BLOW, 0.01)
	_teardown()


func _flat_speed() -> float:
	return Vector2(_player.velocity.x, _player.velocity.z).length()


## With them up in it, whatever ends it: a retry, another place or the menu.
func test_nothing_is_left() -> void:
	for way: String in ["close", "restart", "menu"] as Array[String]:
		await _open(GravityField.Kind.LIFT, Vector3(0, 0, 12))
		_player.teleport(Vector3(0, 0, 12))
		var walker: Enemy = _session.spawn_enemy(&"walker", Vector3(1, 1.2, 12))
		await _ticks(80)
		match way:
			"close":
				_keeper.close()
			"restart":
				_session.restart()
			"menu":
				_main.call("go_to_menu")
		await _ticks(2)
		check_eq(GravityZone.active.size(), 0, "%s: no zone" % way)
		check_eq(GravityView.count(), 0, "%s: nor its light" % way)
		await _ticks(100)
		check(is_nan(_player.lift) and _player.weight == 1.0 and _player.burden == 1.0 and _player.grip == 1.0, "%s: as always" % way)
		check(way == "menu" or _player.is_on_floor(), "%s: on the floor" % way)
		check(not is_instance_valid(walker) or not walker.is_held(), "%s: nobody is held" % way)
		_session.clear_enemies()
		_teardown()


## In the endless mode they leave free the generator and the doors, and a run that is tried again has them again.
func test_in_the_endless_mode() -> void:
	_is_plain = false
	await _setup(&"tow_container", Tow.new())
	var endless: EndlessDirector = _main.get("endless")
	for id: StringName in [&"hangar", &"cargo_deck", &"yard"] as Array[StringName]:
		var its_own: Array[Dictionary] = endless.places.filter(func(one: Dictionary) -> bool: return one["id"] == id)
		endless.places = its_own + endless.places.filter(func(one: Dictionary) -> bool: return one["id"] != id)
		var seen: int = 0
		for run: int in 4:
			_main.call("start_endless")
			_session.is_harmless = true
			await _until(func() -> bool: return not endless.station.place.is_empty() and endless.door.visible and endless.crossing == EndlessDirector.Crossing.NONE, 600)
			await _ticks(3)
			var machine: Vector3 = endless.station.generator.global_position
			seen += GravityZone.active.size()
			for zone: GravityZone in GravityZone.active:
				check(zone.flat_distance(machine) > zone.radius + Generator.RADIUS, "%s: away from the generator" % id)
				check(zone.flat_distance(endless.door.position) > zone.radius + EndlessDirector.DOOR_RADIUS, "%s: and from the door" % id)
				check(zone.flat_distance(_player.global_position) > zone.radius + 3.0, "%s: nobody appears in one" % id)
			for one: HangingLoad in HangingLoad.active:
				check(one.global_position.distance_to(machine) > HangingLoad.RADIUS + Generator.RADIUS, "%s: nor does anything hang over it" % id)
			endless.station.grid.feed(id, 1000.0)
			await _ticks(5)
			for zone: GravityZone in GravityZone.active:
				check(not endless.side_door.visible or zone.flat_distance(endless.side_door.position) > zone.radius + EndlessDirector.DOOR_RADIUS,
						"%s: nor on the second door" % id)
			for one: HangingLoad in HangingLoad.active:
				check(not endless.call("_is_clear_of_gravity", one.global_position), "%s: nor under what hangs" % id)
		check(seen >= 8, "%s: there are %d in 4 runs" % [id, seen])
	_main.call("go_to_menu")
	await _ticks(3)
	check_eq(GravityZone.active.size() + HangingLoad.active.size() + GravityView.count(), 0, "nothing in the menu")
	_teardown()
	_is_plain = true

extends ErrandCase
## The cargo that hangs over the hall, for whoever cuts its beam. In the real hangar.

func _begin() -> HangingLoad:
	await _setup(&"tow_container", Tow.new())
	for piece: Debris in Debris.active.duplicate() as Array[Debris]:
		piece.free()
	var one: HangingLoad = HangingLoad.new(_level().hanging_view())
	one.session = _session
	one.position = Vector3(-6.5, 0, 12)
	_session.add_child(one)
	await _ticks(3)
	return one


func _throw_at(one: HangingLoad) -> void:
	var piece: Debris = Debris.create(Debris.Kind.CRATE)
	piece.position = one.aim_node().global_position + Vector3(9, 0.5, 0)
	_main.get_node("World/DebrisSpawner").add_child(piece)
	_vortex.launched.emit(piece)
	piece.capture(Vector3.UP)
	piece.launch(piece.global_transform, Vector3.LEFT, 10.0)


func test_it_comes_down_on_whoever_is_under_it() -> void:
	var one: HangingLoad = await _begin()
	_player.teleport(Vector3(6, 0, 20))
	var under: Enemy = _session.spawn_enemy(&"walker", Vector3(-6.0, 1.2, 12.5))
	var away: Enemy = _session.spawn_enemy(&"walker", Vector3(3, 1.2, -5))
	under.can_fire = false
	away.can_fire = false
	await _ticks(20)
	check(_session.hanging_over(under) == one and _session.hanging_over(away) == null, "it is known who is under it")
	check(one.aim_node() in _session.call("_targets"), "the glove finds it")
	_throw_at(one)
	await _ticks(70)
	check(not is_instance_valid(under) or under not in _session.enemies, "it does not get up")
	check(away in _session.enemies and away.health == away.max_health, "nobody else")
	check(one.aim_node() not in _session.call("_targets"), "not while it is down")
	await _ticks(260)
	check(one.state == HangingLoad.State.HANGING, "and it goes up again")
	_session.clear_enemies()
	one.free()
	_teardown()


func test_the_player_slides_out_unhurt() -> void:
	var one: HangingLoad = await _begin()
	_session.is_harmless = false
	_player.teleport(Vector3(-6.5, 0, 12))
	var health: float = _session.health.current
	await _ticks(5)
	one.drop()
	await _ticks(60)
	check_eq(_session.health.current, health, "unhurt")
	var at: Vector3 = one.global_transform.affine_inverse() * _player.global_position
	check(absf(at.x) > 1.3 or absf(at.z) > 2.2, "out of it: %s" % at)
	check(_player.global_position.y < 0.3 and _player.is_on_floor(), "on the floor")
	one.free()
	_teardown()


func test_the_hall_has_them_in_its_steps() -> void:
	await _setup(&"tow_container", Tow.new())
	check_eq(_level().hanging(&"hangar_1").size(), 3)
	check_eq(_level().hanging(&"").size(), 3)
	check_eq(_level().hanging(&"hangar_line").size(), 0, "nothing hangs where the story is dark")
	check_eq(_level().gravity(&"hangar_line").size(), 0)
	check_eq(_level().gravity(&"hangar_1").size(), 3)
	check_eq(_level().gravity(&"hangar_2").size(), 5)
	for step: StringName in [&"hangar_1", &"hangar_2", &""] as Array[StringName]:
		for zone: Dictionary in _level().gravity(step):
			var at: Vector3 = zone["at"]
			check(_level().can_reach(Vector2(at.x, at.z)), "%s: %s can be walked to" % [step, at])
	_teardown()

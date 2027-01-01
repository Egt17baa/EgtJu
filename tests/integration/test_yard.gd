extends StationCase
## The gravity yard, in the whole game: its tide, what its columns take one up to, and who else gets there.

const LEDGE: Vector3 = Vector3(16.6, 4.3, 3.0)


func _keeper() -> GravityKeeper:
	return _main.get("gravity")


## Its tide, just as it begins to warn.
func _warn() -> Tide:
	await _until(func() -> bool: return is_instance_valid(_keeper().tide) and _endless.crossing == EndlessDirector.Crossing.NONE, 300)
	var tide: Tide = _keeper().tide
	tide.phase = Tide.Phase.LOW
	tide.time = 1000.0
	await _ticks(2)
	check_eq(tide.phase, Tide.Phase.WARNING, "it warns")
	return tide


func _piece(at: Vector3) -> Debris:
	var piece: Debris = Debris.create(Debris.Kind.CRATE, 0)
	piece.position = at
	_session.spawner.add_child(piece)
	return piece


func test_the_tide_takes_everybody_up_and_lets_them_fall() -> void:
	await _setup(&"yard")
	var drone: Enemy = _session.spawn_enemy(&"drone", Vector3(4, 1.2, -9))
	var escort: Enemy = _session.spawn_enemy(&"escort", Vector3(-5, 1.4, -9))
	drone.can_fire = false
	escort.can_fire = false
	var at: Vector3 = Vector3(4.0, 0.05, 5.6)
	_player.teleport(at)
	var piece: Debris = _piece(Vector3(6.4, 0.6, 3.6))
	var tide: Tide = await _warn()
	await _ticks(int(Tide.WARNING_SECONDS * 60.0) - 20)
	check(_player.is_on_floor() and not drone.is_held(), "the warning does nothing")
	check(tide.warning() > 0.8, "and grows: %.2f" % tide.warning())
	await _ticks(20 + 130)
	check(_player.global_position.y > 3.0, "the player goes up: %.1f" % _player.global_position.y)
	check(drone.is_held() and not escort.is_held(), "the light one, and not the heavy one")
	check(piece.global_position.y > 1.0, "scrap: %.1f" % piece.global_position.y)
	check(absf(_player.global_position.x - at.x) < 0.5, "straight up")
	await _until(func() -> bool: return tide.phase == Tide.Phase.LOW, 300)
	await _ticks(100)
	check(_player.is_on_floor() and _player.global_position.y < 0.1, "and down again")
	check(not is_finite(_player.lift) and _player.weight == 1.0, "nothing of it is left")
	check_eq(drone.health, drone.max_health, "without the generator it hurts nobody")
	await _teardown()


func test_the_middle_and_what_is_fed_or_crossed_hold_them() -> void:
	await _setup(&"yard")
	for at: Vector3 in [Vector3(0, 0.05, 2.0), _machine().global_position + Vector3(0, 0.05, 2.0), _endless.door.position + Vector3(0.5, 0.05, 0)] as Array[Vector3]:
		var tide: Tide = await _warn()
		tide.time = 1000.0
		var highest: float = 0.0
		for i: int in 120:
			# Not to be taken by the door.
			if i % 20 == 0:
				_player.teleport(at)
				_endless.door.progress = 0.0
			await _ticks(1)
			highest = maxf(highest, _player.global_position.y)
		check_eq(tide.phase, Tide.Phase.HIGH, "it goes on")
		check(highest < 0.5, "%s: still on the floor: %.2f" % [at, highest])
	await _teardown()


func test_with_its_generator_it_comes_more_often_and_hurts_them() -> void:
	await _setup(&"yard")
	var drone: Enemy = _session.spawn_enemy(&"drone", Vector3(4, 1.2, -9))
	drone.can_fire = false
	_power()
	check_near(Tide.powered, 13.0)
	var tide: Tide = await _warn()
	tide.time = 1000.0
	await _ticks(2)
	drone.global_position = Vector3(4, 3, -9)
	await _until(func() -> bool: return tide.phase == Tide.Phase.LOW, 400)
	check_near(drone.health, drone.max_health - 26.0, 0.1, "it falls hard")
	check(is_instance_valid(drone) and not drone.is_plain_blow, "and that is all")
	await _until(func() -> bool: return tide.phase == Tide.Phase.WARNING, 14 * 60)
	_station.grid.advance(&"yard", 100.0)
	check_eq([Tide.powered, Tide.blow], [0.0, 0.0], "with it goes all of that")
	await _teardown()


func test_none_of_it_is_left_outside() -> void:
	for how: String in ["retry", "go_to_menu", "start_campaign", "crossing"]:
		await _setup(&"yard")
		_calm_enemy()
		_power()
		var tide: Tide = await _warn()
		tide.time = 1000.0
		await _ticks(60)
		if how == "crossing":
			await _cross()
			check(not _session.is_at(&"yard"), "somewhere else")
		else:
			_main.call(how)
			await _ticks(5)
		check_eq([Tide.powered, Tide.blow], [0.0, 0.0], how)
		check(not is_instance_valid(tide) or how == "retry", "%s: it is gone" % how)
		check_eq(_player.grip, 1.0, how)
		await _teardown()


## Wherever its door and its generator are, all of its columns work.
func test_nothing_takes_a_column_away() -> void:
	for i: int in 6:
		await _setup(&"yard")
		await _until(func() -> bool: return is_instance_valid(_keeper().tide), 300)
		check_eq(_keeper().zones.size(), Yard.GRAVITY_ZONES.size(), "with its door at %s and its generator at %s" % [_endless.door.position, _machine().global_position])
		await _teardown()


## By themselves, with what anybody has: walk into the column and steer.
func test_a_column_takes_one_to_each_height() -> void:
	await _setup(&"yard")
	await _until(func() -> bool: return is_instance_valid(_keeper().tide), 300)
	_keeper().tide.set_physics_process(false)
	for way: Array in [[Vector3(12.2, 0, 3.4), Vector3(17.6, Yard.GALLERY, 2.0)], [Vector3(-12.2, 0, 3.4), Vector3(-17.6, Yard.GALLERY, 2.0)],
			[Vector3(0, 0, 10.8), Yard.ISLANDS[0]], [Vector3(0, 0, 10.8), Yard.ISLANDS[1]],
			[Vector3(12.0, 0, -5.4), Yard.ISLANDS[2]], [Vector3(-12.0, 0, -5.4), Yard.ISLANDS[3]]] as Array[Array]:
		var from: Vector3 = way[0]
		var to: Vector3 = way[1]
		_player.teleport(from + Vector3.UP * 0.05)
		# Until it is on, and has them up there.
		await _until(func() -> bool: return _player.global_position.y > to.y + 0.2, 900)
		var there: Vector3 = to - _player.global_position
		_player.look_yaw = atan2(-there.x, -there.z)
		HandPlayer._key(KEY_W, true)
		for i: int in 150:
			if Vector2(to.x - _player.global_position.x, to.z - _player.global_position.z).length() < 1.2:
				break
			await _ticks(1)
		HandPlayer._key(KEY_W, false)
		await _ticks(60)
		check(_player.is_on_floor() and absf(_player.global_position.y - to.y) < 0.15, "%s: on it: %s" % [to, _player.global_position])
	await _teardown()


## In its place, its floor is known up there and nobody else counts with it.
func test_the_galleries_are_floor_only_for_who_is_there() -> void:
	await _setup(&"yard")
	await _until(func() -> bool: return is_instance_valid(_keeper().tide), 300)
	_keeper().tide.set_physics_process(false)
	var ground: WalkGrid = _session.ground()
	check(ground.high_places.size() > 60, "there is room: %d" % ground.high_places.size())
	check(Array(ground.high_places).all(func(at: Vector3) -> bool: return absf(at.y - Yard.GALLERY) < 0.1), "at their height")
	check(Array(ground.free_places).all(func(at: Vector3) -> bool: return absf(at.y) < 0.1), "and the rest is below")
	check_near(ground.height_at(LEDGE), Yard.GALLERY, 0.05)
	check_near(ground.height_at(Vector3(0, 0, 0)), 0.0)
	check(ground.is_high(Vector3(17.6, 5.4, 0)) and not ground.is_high(Vector3(17.6, 0.5, 0)) and not ground.is_high(Vector3(0, 5, 0)), "who is up")
	_player.teleport(Vector3(6.6, 0.05, 2.0))
	var walker: Enemy = _session.spawn_enemy(&"walker", Vector3(17.6, 9.0, 0))
	walker.can_fire = false
	var least: float = INF
	var went: float = 0.0
	var last: Vector3 = Vector3.INF
	for i: int in 900:
		await _ticks(1)
		if i > 200:
			least = minf(least, walker.global_position.y)
			went += last.distance_to(walker.global_position) if last.is_finite() else 0.0
			last = walker.global_position
	check(least > Yard.GALLERY + 0.5, "it stays there: %.1f" % least)
	check(went > 4.0, "and walks: %.1f m" % went)
	await _teardown()


func test_some_arrive_on_the_galleries() -> void:
	await _setup(&"yard")
	var high: int = 0
	for i: int in 60:
		var enemy: Enemy = _session.spawn_enemy(&"walker" if i % 2 == 0 else &"hunter")
		var is_up: bool = Yard.is_over_gallery(enemy.position)
		check(not is_up or i % 2 == 0, "only who can shoot from there")
		high += int(is_up)
		if i % 6 == 5:
			_session.clear_enemies()
	check(high >= 4 and high <= 20, "%d of 30" % high)
	await _teardown()


func test_what_is_told() -> void:
	await _setup(&"yard")
	check(_endless.get("_waiting").has(&"yard") or _hud.is_announcing(), "its tide, once")
	for id: StringName in EndlessDirector.WONDERS:
		for text: String in EndlessDirector.WONDERS[id] as Array:
			check(Texts.of(text) != text, text)
	await _teardown()


## Its fish, its robots and its water cost little, and Low has only the water.
func test_its_life_is_cheap() -> void:
	var yard: Yard = Place.create(&"yard") as Yard
	tree.root.add_child(yard)
	await tree.physics_frame
	var parts: Array[Node] = yard.life.find_children("*", "MultiMeshInstance3D", true, false)
	check(parts.size() <= 4, "%d draws" % parts.size())
	var triangles: int = 0
	for part: MultiMeshInstance3D in parts:
		@warning_ignore("integer_division")
		triangles += part.multimesh.mesh.get_faces().size() / 3 * part.multimesh.instance_count
	check(triangles < 30000, "%d triangles" % triangles)
	yard.apply_quality(SettingsData.Quality.LOW)
	check_eq(parts.filter(func(part: MultiMeshInstance3D) -> bool: return part.visible).size(), 1)
	yard.free()


## Whoever is up there can take what lies there, and so can who stands on an island.
func test_what_rests_up_there_can_be_taken() -> void:
	await _setup(&"yard")
	var place: Place = _session.arena
	check(place.is_inside(Vector3(17.6, Yard.GALLERY + 0.4, 0)), "on a gallery")
	check(not place.is_inside(Vector3(17.6, 1.0, 0)), "not within its stone")
	for island: Vector3 in Yard.ISLANDS:
		check(place.is_inside(island + Vector3.UP * 0.4), "on %s" % island)
	check(not place.is_inside(Vector3(19.5, 1.0, 19.5)), "a corner that is cut")
	await _teardown()


## Back in a place whose generator still runs, the second door opens before there is any gravity: it keeps away from both.
func test_no_zone_nor_load_is_on_a_door() -> void:
	for place: StringName in [&"yard", &"hangar"] as Array[StringName]:
		await _setup(place)
		_power()
		await _until(func() -> bool: return _endless.side_door.visible and not _keeper().zones.is_empty(), 300)
		var level: Level = _session.arena as Level
		var spots: Array[Vector3] = []
		for zone: Dictionary in level.gravity(&""):
			spots.append(zone["at"])
		for load: Transform3D in level.hanging(&""):
			spots.append(load.origin)
		for spot: Vector3 in spots:
			for mark: GoalMark in [_endless.door, _endless.side_door] as Array[GoalMark]:
				var was: Vector3 = mark.position
				mark.position = spot
				_keeper()._forget()
				await _ticks(2)
				check(_gap(mark.position) >= EndlessDirector.DOOR_RADIUS, "%s: %s, %.1f m away" % [place, spot, _gap(mark.position)])
				mark.position = was
		await _teardown()


## How far the nearest zone or load is, from its edge.
func _gap(at: Vector3) -> float:
	var near: float = INF
	for zone: GravityZone in _keeper().zones:
		near = minf(near, zone.flat_distance(at) - zone.radius)
	for load: HangingLoad in _keeper().loads:
		near = minf(near, _flat(load.global_position, at) - HangingLoad.RADIUS)
	return near


## Round and round between three places that run: always two doors, and always where one can walk to.
func test_both_doors_are_always_open() -> void:
	await _setup(&"yard")
	var keep: Array[StringName] = [&"yard", &"hangar", &"reactor"]
	_endless.places = _endless.places.filter(func(one: Dictionary) -> bool: return one["id"] in keep)
	for i: int in 9:
		for place: StringName in keep:
			_station.grid.feed(place, 1000.0)
		await _ticks(5)
		for mark: GoalMark in [_endless.door, _endless.side_door] as Array[GoalMark]:
			var title: String = "%s, %s" % [_station.place, "first" if mark == _endless.door else "second"]
			check(mark.visible, "%s: open" % title)
			check(_gap(mark.position) >= EndlessDirector.DOOR_RADIUS, "%s: free" % title)
			check((_session.arena as Level).can_reach(Vector2(mark.position.x, mark.position.z)), "%s: it can be walked to" % title)
		await _cross()
	await _teardown()


## As the crew of the hangar.
func test_its_life_is_slower_in_the_comfort_mode() -> void:
	var was: SettingsData = Settings.data
	var gone: Array[Array] = []
	for is_calm: bool in [false, true] as Array[bool]:
		Settings.data = SettingsData.new()
		Settings.data.comfort = is_calm
		var life: YardLife = YardLife.new()
		tree.root.add_child(life)
		life.set_process(false)
		var from: float = ((life.get("_robots") as Array)[0] as YardLife.Robot).along
		for i: int in 30:
			life._process(1.0 / 30.0)
		gone.append([life.get("_time"), life.get("_clock"), ((life.get("_robots") as Array)[0] as YardLife.Robot).along - from])
		life.free()
	Settings.data = was
	for i: int in 3:
		check_near(gone[1][i], gone[0][i] * HangarCrew.CALM_PACE, 0.001, ["the fish", "the water", "the gardeners"][i])

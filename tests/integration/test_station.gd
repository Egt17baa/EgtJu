extends StationCase
## The living station, in the whole game: generators that are fed with scrap, what each one makes
## work, and that nothing of it is left anywhere else.


func test_each_place_has_one_out_of_the_way() -> void:
	await _setup()
	for stop: int in EndlessDirector.PLACES.size():
		for i: int in 4:
			if i > 0:
				_main.call("retry") if stop == 0 else _endless.call("_settle")
				await _until(func() -> bool: return not _station.place.is_empty(), 300)
			_check_the_spot("%s %d" % [_station.place, i])
		await _cross()
	await _teardown()


func test_whoever_stands_in_its_circle_feeds_it() -> void:
	await _setup()
	var enemy: Enemy = _calm_enemy()
	_load([Debris.Kind.CRATE, Debris.Kind.CAR, Debris.Kind.BARREL, Debris.Kind.CARGO])
	await _ticks(30)
	check_eq(_station.grid.charge(&"reactor"), 0.0, "not from afar")
	_stand_there()
	await _ticks(2)
	check_eq(_fed, [20.0] as Array[float], "the heaviest first")
	await _ticks(15)
	check_eq(_fed, [20.0, 12.0] as Array[float], "one each quarter of a second")
	await _ticks(60)
	check_eq(_fed, [20.0, 12.0, 6.0, 3.0] as Array[float])
	check_near(_station.grid.charge(&"reactor"), 41.0 / PowerGrid.FULL)
	check_near(_machine().get("_charge"), 41.0 / PowerGrid.FULL, 0.001, "and it is seen")
	check_eq(_vortex.model.load_mass(), 0.0, "it was their shield")
	check(_heard.has("fed %.2f" % (41.0 / PowerGrid.FULL)), "%s" % [_heard])
	check(is_instance_valid(enemy), "the fight goes on")
	await _teardown()


func test_a_piece_launched_at_it_feeds_it_too() -> void:
	await _setup()
	var at: Vector3 = _machine().global_position
	var piece: Debris = Debris.create(Debris.Kind.CAR)
	_session.spawner.add_child(piece)
	_machine().fed.emit(piece, at)
	check_near(_station.grid.charge(&"reactor"), 20.0 / PowerGrid.FULL)
	check_eq(_fed, [20.0] as Array[float])
	_station.grid.feed(&"reactor", 1000.0)
	piece = Debris.create(Debris.Kind.CAR)
	_session.spawner.add_child(piece)
	_machine().fed.emit(piece, at)
	check_eq(_fed.size(), 1, "full, it bounces")
	piece.queue_free()
	await _teardown()


func test_it_runs_only_while_they_fight_and_waits_for_them() -> void:
	await _setup()
	_power()
	check(_station.is_on and _heard.has("powered reactor"), "%s" % [_heard])
	check_eq(_station.memory.restored(&"reactor"), 1, "remembered")
	_session.clear_enemies()
	_session.director.set("_to_spawn", 0)
	await _ticks(100)
	check_eq(_station.grid.charge(&"reactor"), 1.0, "not in the break")
	_calm_enemy()
	await _ticks(60)
	check_near(_station.grid.charge(&"reactor"), 1.0 - 1.0 / 45.0, 0.003)
	await _cross()
	var left: float = _station.grid.charge(&"reactor")
	check(not _station.is_on and _heard.has("unpowered reactor"), "left behind")
	check_eq(_station.place, &"cargo_deck")
	check_near(_station.grid.need(&"cargo_deck"), PowerGrid.FULL * 0.85, 0.01, "and it helps")
	_calm_enemy()
	await _ticks(120)
	check_eq(_station.grid.charge(&"reactor"), left, "it stands still")
	_heard.clear()
	for i: int in EndlessDirector.PLACES.size() - 1:
		await _cross()
	check(_station.place == &"reactor" and _station.is_on, "back, it goes on")
	check_eq(_heard, ["powered reactor"] as Array[String])
	check_eq(_station.memory.restored(&"reactor"), 1, "but that is not once more")
	_station.grid.advance(&"reactor", 100.0)
	check(not _station.is_on and _heard.has("unpowered reactor"), "until it runs out")
	await _teardown()


func test_the_reactor_strikes_the_nearest_that_it_sees() -> void:
	await _setup()
	var at: Vector3 = _machine().global_position
	var inwards: Vector3 = (Station.middle_of(_session.ground()) - at).normalized()
	var far: Enemy = _session.spawn_enemy(&"drone", at + inwards * 9.0 + Vector3.UP * 3.0)
	var near: Enemy = _session.spawn_enemy(&"drone", at + inwards * 5.0 + Vector3.UP * 3.0)
	for enemy: Enemy in [far, near] as Array[Enemy]:
		enemy.set_physics_process(false)
	await _ticks(2)
	_power()
	await _ticks(2)
	check_near(near.health, near.max_health - 14.0, 0.01)
	check_eq(far.health, far.max_health)
	check(_heard.has("arc"), "it is told")
	await _ticks(80)
	check_near(near.health, near.max_health - 14.0, 0.01, "not before its time")
	await _ticks(12)
	check_near(near.health, near.max_health - 28.0, 0.01)
	# The boss has weak points: not for this.
	near.queue_free()
	far.queue_free()
	_session.enemies.clear()
	var boss: Miniboss = _session.spawn_enemy(&"miniboss", at + inwards * 6.0 + Vector3.UP * 2.0)
	boss.set_physics_process(false)
	var weak: Array[int] = [0]
	boss.weak_hit.connect(func(_enemy: Enemy, _at: Vector3) -> void: weak[0] += 1)
	for plates: int in [boss.plates_left(), 0] as Array[int]:
		boss.set("_plates", plates)
		var before: float = boss.health
		_station.set("_beat", 0.0)
		await _ticks(2)
		check(before - boss.health > 0.0 and before - boss.health < 14.0, "%d plates: it lost %.1f" % [plates, before - boss.health])
		check_eq(boss.plates_left(), plates, "none falls")
	check_eq(weak[0], 0)
	await _teardown()


func test_the_deck_brings_scrap_near_and_hurts_nobody() -> void:
	await _setup()
	await _cross()
	_session.is_harmless = false
	var enemy: Enemy = _calm_enemy()
	_player.teleport(Station.middle_of(_session.ground()))
	_power()
	var health: float = _session.health.current
	await _ticks(2)
	check_eq(_heard.count("delivered"), 3)
	await _ticks(100)
	check_eq(_heard.count("delivered"), 3, "not before its time")
	check_eq(_session.health.current, health)
	check_eq(enemy.health, enemy.max_health)
	check(Debris.active.size() <= DebrisSpawner.MAX_COUNT + 1, "no more than there can be: %d" % Debris.active.size())
	await _teardown()


func test_in_the_hangar_only_the_enemies_weigh_more() -> void:
	await _setup()
	await _cross()
	await _cross()
	_calm_enemy()
	_power()
	check_near(Enemy.pace, 0.7)
	check_eq(_player.base_speed, Player.BASE_SPEED)
	# The same steps with it and without it.
	var ways: Array[float] = []
	for pace: float in [1.0, 0.7] as Array[float]:
		Enemy.pace = pace
		var drone: Drone = _session.spawn_enemy(&"drone", Station.middle_of(_session.ground()) + Vector3.UP * 4.0)
		drone.set_physics_process(false)
		drone.velocity = Vector3(6.0, 2.0, 0.0)
		var from: Vector3 = drone.global_position
		drone.call("_advance")
		ways.append(drone.global_position.x - from.x)
		check_near(drone.global_position.y - from.y, 2.0 / 60.0, 0.001, "they fall as always")
		check_near(drone.velocity.x, 6.0, 0.001, "and keep their speed for later")
	check_near(ways[1], ways[0] * 0.7, 0.001)
	_station.grid.advance(&"hangar", 100.0)
	check_eq(Enemy.pace, 1.0)
	await _teardown()


func test_the_plaza_heals_only_in_a_fight() -> void:
	await _setup()
	await _cross_until(&"plaza")
	_session.health.current = 40.0
	_calm_enemy()
	_power()
	await _ticks(60)
	check_near(_session.health.current, 41.0, 0.1)
	_session.clear_enemies()
	_session.director.set("_to_spawn", 0)
	# Nor those that followed them from the place before.
	(_session.director.get("_returning") as Array).clear()
	var health: float = _session.health.current
	await _ticks(60)
	check_eq(_session.health.current, health)
	await _teardown()


func test_the_beach_pushes_away_enemies_and_shots() -> void:
	await _setup()
	await _cross_until(&"beach")
	var at: Vector3 = _player.vortex_center()
	var near: Enemy = _session.spawn_enemy(&"drone", at + Vector3(4, 1, 0))
	var far: Enemy = _session.spawn_enemy(&"drone", at + Vector3(0, 1, 14))
	for enemy: Enemy in [near, far] as Array[Enemy]:
		enemy.set_physics_process(false)
	var shot: Projectile = _session.fire(at + Vector3(0, 0, -5), Vector3(0, 0, 1))
	_power()
	await _ticks(1)
	check(near.velocity.x > 10.0, "away: %s" % near.velocity)
	check_eq(far.velocity, Vector3.ZERO)
	check(shot.direction.z < -0.9, "back: %s" % shot.direction)
	check_eq(_heard.count("pulse"), 1)
	await _teardown()


func test_no_blackout_where_it_runs() -> void:
	await _setup()
	_power()
	_session.director.wave = 4
	_session.director.begin_wave()
	_session.director.event = &"blackout"
	_calm_enemy()
	_session.wave_started.emit(4)
	await _ticks(5)
	check_eq([_endless.events.current, _session.director.event], [&"", &""])
	check(_session.arena.blackout < 0.1, "the lamps stay")
	check_eq(_station.facts.count(&"blackout_held", &"reactor"), 1)
	# One that has begun ends as soon as it runs.
	_station.grid.advance(&"reactor", 100.0)
	_session.director.event = &"blackout"
	_session.wave_started.emit(4)
	await _ticks(90)
	check_near(_session.arena.blackout, 1.0, 0.01, "without it there is one")
	_power()
	await _ticks(90)
	check_near(_session.arena.blackout, 0.0)
	await _teardown()


func test_a_second_door_while_it_runs_and_the_first_one_always() -> void:
	await _setup()
	check(_endless.door.visible and not _endless.side_door.visible, "one")
	var first: Vector3 = _endless.door.position
	_calm_enemy()
	_power()
	check(_endless.door.visible and _endless.side_door.visible, "two")
	check(_endless.side_place not in [&"", &"reactor", &"cargo_deck"], "%s" % _endless.side_place)
	check(first.distance_to(_endless.side_door.position) >= EndlessDirector.SIDE_DOOR_DISTANCE, "apart")
	check(_endless.side_door.position.distance_to(_machine().global_position) > 3.0, "nor on the generator")
	_station.grid.advance(&"reactor", 100.0)
	check(_endless.door.visible and not _endless.side_door.visible, "one again")
	check_eq(_endless.door.position, first, "the same")
	_power()
	var to: StringName = _endless.side_place
	await _cross(_endless.side_door)
	check(_session.is_at(to) and _station.place == to, "there")
	check(_endless.door.visible, "with its way out")
	# From there, in order.
	var order: Array = EndlessDirector.PLACES.map(func(one: Dictionary) -> StringName: return one["id"])
	await _cross()
	check(_session.is_at(order[(order.find(to) + 1) % order.size()]), "%s after %s" % [_station.place, to])
	await _teardown()


## Coming back to one that still runs, both are there, and none over the circle of the machine.
func test_back_in_a_place_that_runs_there_are_two_doors() -> void:
	await _setup()
	await _cross()
	check_eq(_station.place, &"cargo_deck")
	_calm_enemy()
	_power()
	var places: int = EndlessDirector.PLACES.size()
	for i: int in places:
		await _cross()
	check_eq(_station.place, &"cargo_deck", "back")
	check(_station.is_on, "it was still running")
	check(_endless.door.visible and _endless.side_door.visible, "both")
	var least: float = Generator.RADIUS + EndlessDirector.DOOR_RADIUS
	for i: int in 20:
		_endless.call("_open_the_side_door")
		check(_flat(_endless.side_door.position, _machine().global_position) > least, "%d: whoever feeds it is not taken away" % i)
	await _teardown()


func test_the_arc_reaches_who_is_next_to_it_and_leaves_who_is_covered() -> void:
	await _setup()
	var at: Vector3 = _machine().global_position
	var inwards: Vector3 = (Station.middle_of(_session.ground()) - at).normalized()
	var near: Enemy = _session.spawn_enemy(&"hunter", at + inwards * 1.9 + Vector3.UP)
	near.set_physics_process(false)
	await _ticks(2)
	_power()
	await _ticks(2)
	check(near.health < near.max_health, "its own body does not hide them")
	_session.clear_enemies()
	await _ticks(2)
	var escort: Enemy = _session.spawn_enemy(&"escort", at + inwards * 6.0 + Vector3.UP)
	near = _session.spawn_enemy(&"walker", at + inwards * 5.0 + Vector3.UP)
	var free: Enemy = _session.spawn_enemy(&"drone", at + inwards * 14.0 + Vector3.UP * 3.0)
	for enemy: Enemy in [escort, near, free] as Array[Enemy]:
		enemy.set_physics_process(false)
	# Its dome, up towards the machine.
	escort.set("_covered", [escort, near] as Array[Enemy])
	escort.set("_front", -inwards)
	escort.set("state", Walker.State.WALKING)
	check(Escort.cover_of(_session.enemies, near, at + Vector3.UP * 3.0) != null, "covered")
	await _ticks(100)
	check(free.health < free.max_health, "farther, but nothing covers it")
	await _teardown()


## With only two places both doors would be the same.
func test_without_a_third_place_there_is_no_second_door() -> void:
	await _setup()
	_endless.places = EndlessDirector.PLACES.slice(0, 2)
	_power()
	check(_station.is_on and _endless.door.visible and not _endless.side_door.visible, "only the first")
	await _teardown()


func test_nothing_of_it_is_left_however_it_ends() -> void:
	for how: String in ["over", "retry", "go_to_menu", "start_campaign", "crossing"]:
		await _setup()
		await _cross()
		await _cross()
		var ground: WalkGrid = _session.ground()
		_calm_enemy()
		_power()
		check(Enemy.pace < 1.0, "it works")
		await _ticks(70)
		check_near(_station.get("_light"), 1.0, 0.001, "with its lamps")
		if how == "over":
			_session.is_harmless = false
			_session.call("_hurt", 900.0, GameSession.HurtCause.SHOT, Vector3.ZERO)
			check(_session.is_over, "over")
		elif how == "crossing":
			await _go_in(_endless.door)
			await _until(func() -> bool: return _endless.crossing == EndlessDirector.Crossing.DARK, 900)
			await _until(func() -> bool: return _station.place != &"hangar", 60)
		else:
			_main.call(how)
		check_eq(Enemy.pace, 1.0, how)
		check(not _station.is_on and not _endless.side_door.visible, how)
		check_eq(_heard.count("unpowered hangar"), 1, how)
		if how != "over":
			check(ground.free_places.size() > 0 and ground.get("_whole").is_empty(), "%s: the floor is whole" % how)
			check_eq(_station.get("_light"), 0.0, how)
		else:
			# In slow motion.
			await _until(func() -> bool: return _station.get("_light") == 0.0, 400)
		if how in ["go_to_menu", "start_campaign"]:
			await _ticks(60)
			check(_station.place.is_empty() and not _machine().visible, "%s: no generator" % how)
			check(_session.ground().get("_whole").is_empty(), "%s: all the floor" % how)
		if how == "retry":
			check_eq(_station.grid.to_data(), {}, "empty again")
		await _teardown()


## Nothing works, nothing is seen, and nobody is slower: as if it did not exist.
func test_the_story_never_has_any_of_it() -> void:
	await _setup()
	_power()
	_main.call("start_campaign")
	var campaign: CampaignDirector = _main.get("campaign")
	_heard.clear()
	for i: int in 12:
		var step: Dictionary = campaign.model.current()
		check(_station.place.is_empty() and not _station.is_on and not _machine().visible, "%s" % step["id"])
		check(not _endless.door.visible and not _endless.side_door.visible, "%s: no doors" % step["id"])
		check_eq(Enemy.pace, 1.0)
		await _ticks(20)
		campaign.model.advance()
		if not campaign.model.is_finished:
			_session.go_to(campaign.model.story.chapter_level(campaign.model.chapter))
	check_eq(_heard, [] as Array[String])
	check_eq(_station.facts.latest(&"entered"), {}, "nor does it remember being there")
	await _teardown()


func test_it_is_told_once_in_each_run_and_place() -> void:
	await _setup()
	var told: Array[String] = []
	await _until(func() -> bool:
		_note_what_is_told(told)
		return told.has("endless.defence"), 900)
	await _cross()
	await _until(func() -> bool:
		_note_what_is_told(told)
		return told.has("endless.supply"), 900)
	_endless.call("_settle")
	await _until(func() -> bool: return not _station.place.is_empty(), 60)
	check_eq(_endless.get("_waiting"), [] as Array[StringName], "not twice")
	_main.call("retry")
	await _until(func() -> bool: return not _endless.get("_waiting").is_empty(), 300)
	check_eq(_endless.get("_waiting"), [&"defence"] as Array[StringName], "again in another run")
	await _teardown()


func test_the_bot_feeds_it() -> void:
	await _setup()
	var bot: BotInput = BotInput.new()
	bot.player = _player
	bot.vortex = _vortex
	bot.session = _session
	bot.station = _station
	(_main.get("_input_source") as Node).free()
	_main.set("_input_source", bot)
	_main.get_node("World").add_child(bot)
	_main.set("_assist", Assist.new())
	await _until(func() -> bool: return _station.facts.count(&"powered") > 0, 60 * 120)
	check_eq(_station.memory.restored(&"reactor"), 1)
	await _teardown()


func _note_what_is_told(told: Array[String]) -> void:
	for label: Node in _hud.find_children("*", "Label", true, false):
		if (label as Label).text.begins_with("endless.") and (label as Label).text not in told:
			told.append((label as Label).text)


func _check_the_spot(what: String) -> void:
	var at: Vector3 = _machine().global_position
	var ground: WalkGrid = _session.ground()
	var start: Vector3 = _session.arena.player_start().origin
	check(_machine().visible, "%s: there" % what)
	check(_flat(at, start) >= 7.0, "%s: %.1f from the start" % [what, _flat(at, start)])
	check(_flat(at, Station.middle_of(ground)) >= 5.0, "%s: %.1f from the middle" % [what, _flat(at, Station.middle_of(ground))])
	for door: Vector3 in _session.arena.doors() + [_endless.door.position]:
		check(_flat(at, door) >= 4.0, "%s: %.1f from a door" % [what, _flat(at, door)])
	check(not ground.is_free(at), "%s: nobody walks through it" % what)
	# Into its circle, and to the way out, with it there.
	var way: PackedVector3Array = ground.path(start, at)
	check(not way.is_empty() and _flat(way[-1], at) < 3.6, "%s: it can be reached" % what)
	way = ground.path(start, _endless.door.position)
	check(not way.is_empty() and _flat(way[-1], _endless.door.position) < 1.5, "%s: and the door" % what)
	var whole: int = ground.get("_whole").size()
	check(whole - ground.free_places.size() < 24, "%s: it leaves nothing apart: %d of %d" % [what, ground.free_places.size(), whole])

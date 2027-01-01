extends StationCase
## The companion, in the whole game: what it does with what happens, that its memory changes it, and that nothing of it is left.

var _friend: Companion
var _told: Array[String] = []


func test_it_goes_by_the_shoulder_of_the_player() -> void:
	await _start()
	_friend.set("_sights_left", 0)
	check_eq([_friend.is_here(), _friend.mood], [true, &"calm"])
	check(_friend.find_children("*", "CollisionObject3D", true, false).is_empty(), "nothing can touch it")
	check(_friend.body is NexoModel and _friend.body.is_visible_in_tree(), "its own body is seen")
	for turn: float in [0.0, 2.0, 4.0] as Array[float]:
		_player.look_yaw = turn
		await _ticks(60)
		var at: Vector3 = _local(_friend.global_position)
		check(at.x < -0.4 and at.length() < 5.0, "on the left, near: %s" % at)
	_player.teleport(_session.ground().farthest(_player.global_position) + Vector3.UP * 0.1)
	check(_friend.global_position.distance_to(_player.vortex_center()) < 4.0, "at once with them")
	await _stop()


## Along the walls of the place, round and round.
func test_it_goes_through_no_wall() -> void:
	await _start()
	var from: Vector3 = _player.vortex_center()
	var hidden: int = 0
	var most: int = 0
	for i: int in 600:
		if i % 60 == 0:
			var places: PackedVector3Array = _session.ground().free_places
			_player.teleport(places[(i * 7919) % places.size()] + Vector3.UP * 0.1)
		_player.look_yaw += 0.03
		await _ticks(1)
		from = _player.vortex_center()
		check(_free(_friend.global_position), "inside of something at %s" % _friend.global_position)
		hidden = 0 if _session.ground().sees(from, _friend.global_position) else hidden + 1
		most = maxi(most, hidden)
	check(most < 130, "behind something for %d ticks" % most)
	await _stop()


func test_it_warns_of_who_is_out_of_sight() -> void:
	await _start()
	var seen: Enemy = _put_enemy(&"drone", Vector3(0.0, 3.0, -7.0))
	seen.set("_is_charging", true)
	await _ticks(40)
	check_eq(_told, [] as Array[String], "that one is seen")
	var behind: Enemy = _put_enemy(&"drone", Vector3(4.0, 3.0, 7.0))
	var worse: Enemy = _put_enemy(&"walker", Vector3(-4.0, 1.5, 7.0))
	for enemy: Enemy in [behind, worse] as Array[Enemy]:
		enemy.set("_is_charging", true)
		enemy.charging_started.emit(enemy, 1.0)
	await _ticks(2)
	check_eq(_told, ["warned walker", "mood alert"] as Array[String], "at once, of the worst")
	check_eq(_friend.mood, &"alert")
	await _ticks(40)
	check(_local(_friend.global_position).x < 0.0, "on its side")
	worse.set("_is_charging", false)
	_session.enemies.erase(worse)
	worse.queue_free()
	await _ticks(230)
	check(_told.has("warned drone"), "then the other one: %s" % [_told])
	check(_local(_friend.global_position).x > CameraRig.SHOULDER + 1.0, "on its side: %s" % _local(_friend.global_position))
	await _stop()


func test_it_warns_before_the_enemy_begins() -> void:
	await _start()
	var behind: Enemy = _put_enemy(&"drone", Vector3(4.0, 3.0, 7.0))
	behind.sees_player = true
	behind.set("_reload", -5.0)
	check(behind.warns_in() > _friend.rules.of(&"warn")["lead"], "it rests: %.1f" % behind.warns_in())
	await _ticks(40)
	check_eq(_told, [] as Array[String])
	behind.set("_reload", 100.0)
	await _ticks(40)
	check_eq(_told, ["warned drone", "mood alert"] as Array[String], "and it is not aiming yet")
	await _ticks(280)
	check(_friend.mood != &"alert", "but it does not go on for ever")
	await _stop()


## What a column holds up cannot attack, until it lets it go.
func test_it_does_not_warn_of_who_is_held_up() -> void:
	await _start()
	var behind: Enemy = _put_enemy(&"drone", Vector3(4.0, 3.0, 7.0))
	behind.hold_up(3.0)
	check(behind.is_held(), "it is up there")
	behind.sees_player = true
	behind.set("_reload", 100.0)
	check_eq(behind.warns_in(), INF)
	await _ticks(60)
	check_eq(_told, [] as Array[String])
	behind.set("_lifted", 0.0)
	await _ticks(40)
	check_eq(_told, ["warned drone", "mood alert"] as Array[String], "let go")
	behind.hold_up(3.0)
	await _ticks(130)
	check(_friend.mood != &"alert", "held again")
	behind.set("_lifted", 0.0)
	await _ticks(40)
	check_eq(_friend.mood, &"alert", "and let go again")
	await _stop()


func test_it_does_not_go_on_warning_of_many() -> void:
	await _start()
	var many: Array[Enemy] = []
	for i: int in 5:
		many.append(_put_enemy(&"drone", Vector3(3.0 * i - 6.0, 3.0, 8.0)))
	for i: int in 40:
		for enemy: Enemy in many:
			enemy.set("_is_charging", enemy == many[i % 5])
		many[i % 5].charging_started.emit(many[i % 5], 1.0)
		await _ticks(15)
	var warned: int = _told.count("warned drone")
	check(warned >= 2 and warned <= 5, "%d times in ten seconds" % warned)
	check_eq(_friend.mood, &"alert", "but it points at them")
	await _stop()


## Somebody that is seen and not seen, and that aims and does not: it is one scare, and not ten.
func test_its_moods_do_not_flicker() -> void:
	await _start()
	_friend.set("_sights_left", 0)
	var drone: Enemy = _put_enemy(&"drone", Vector3(4.0, 3.0, 7.0))
	var changes: Array[int] = []
	await _ticks(100)
	_friend.mood_changed.connect(func(_mood: StringName) -> void:
		changes.append(Engine.get_physics_frames()))
	for i: int in 12:
		drone.set("_is_charging", i % 2 == 0)
		drone.charging_started.emit(drone, 1.0)
		await _ticks(35)
	check_eq(_told.count("mood alert"), 1, "%s" % [_told])
	drone.set("_is_charging", false)
	await _ticks(330)
	check(_friend.mood != &"alert", "and then it is over")
	for i: int in range(1, changes.size()):
		check(changes[i] - changes[i - 1] >= 60, "one for %d ticks" % (changes[i] - changes[i - 1]))
	await _stop()


## Who plays turns and runs as they like; it goes along without a jolt, and does not fall behind.
func test_it_flies_without_jolts() -> void:
	await _start()
	_friend.set("_sights_left", 0)
	var sharpest: float = 0.0
	var fastest: float = 0.0
	var velocity: Vector3 = Vector3.ZERO
	await _ticks(60)
	var at: Vector3 = _friend.global_position
	for i: int in 420:
		_player.look_yaw += 0.06 if i % 140 < 70 else -0.06
		if i % 100 == 50:
			_session.blasted.emit(_player.global_position + _turned(Vector3(-3.0, 1.0, -3.0)), 3.0)
		await _ticks(1)
		var now: Vector3 = (_friend.global_position - at) * 60.0
		at = _friend.global_position
		if i > 1:
			sharpest = maxf(sharpest, (now - velocity).length())
		fastest = maxf(fastest, now.length())
		velocity = now
	check(sharpest < 2.6, "%.2f m/s in a tick" % sharpest)
	check(fastest < 10.0, "%.1f m/s" % fastest)
	check(_friend.global_position.distance_to(_player.vortex_center()) < 4.0, "and it is there")
	await _stop()


func test_it_brings_a_piece_to_who_has_none() -> void:
	await _start()
	_friend.set("_fetch_in", 0.0)
	var piece: Debris = _put_piece(Debris.Kind.CRATE)
	await _until(func() -> bool: return _told.has("mood eager"), 60)
	await _until(func() -> bool: return _told.has("fetched"), 500)
	check_eq(piece.state, Debris.State.LOOSE, "it lets it fall")
	check(_flat(piece.global_position, _player.global_position) < 4.0, "near them")
	check(_vortex.model.load_mass() == 0.0, "it does not give it")
	await _ticks(300)
	check_eq(_told.count("fetched"), 1, "not again so soon")
	await _stop()


func test_it_does_not_bring_what_is_not_needed() -> void:
	await _start()
	_friend.set("_fetch_in", 0.0)
	for piece: Debris in Debris.active.duplicate() as Array[Debris]:
		piece.queue_free()
	_put_piece(Debris.Kind.CAR)
	await _ticks(60)
	check(not _told.has("mood eager"), "too heavy")
	_put_piece(Debris.Kind.CRATE)
	_load([Debris.Kind.CARGO, Debris.Kind.CARGO])
	await _ticks(60)
	check(not _told.has("mood eager"), "they have some")
	await _stop()


func test_it_shows_the_generator_to_who_carries_plenty() -> void:
	await _start()
	var pieces: Array[Debris.Kind] = []
	pieces.resize(8)
	pieces.fill(Debris.Kind.CARGO)
	_load(pieces)
	await _until(func() -> bool: return _told.has("showed reactor"), 60)
	check_eq(_friend.mood, &"proud")
	await _ticks(240)
	check(_friend.mood != &"proud", "for a moment")
	check_eq(_told.count("showed reactor"), 1)
	_power()
	check_eq([_friend.memory.count(&"heeded", &"reactor"), _friend.memory.count(&"alone", &"reactor")], [1, 0], "remembered")
	await _stop()


func test_it_shows_the_way_out_in_the_break() -> void:
	await _start()
	check(_endless.door.visible, "it is open")
	_session.clear_enemies()
	await _until(func() -> bool: return _told.has("showed door"), 120)
	await _cross()
	check_eq(_friend.memory.count(&"heeded", &"door"), 1)
	check_eq(_friend.place, &"cargo_deck")
	check(_friend.is_here() and _friend.global_position.distance_to(_player.vortex_center()) < 4.0, "there too")
	await _stop()


## Who comes in by a door has not gone out by the next one yet.
func test_it_knows_who_heeds_it_from_who_does_not() -> void:
	await _start()
	for i: int in 4:
		await _ticks(60)
		_friend.set("_show_in", 1000.0)
		_friend.get("_times").clear()
		if i < 3:
			_friend.get("_times")[&"door"] = 1
		check_eq([_friend.memory.count(&"heeded", &"door"), _friend.memory.count(&"alone", &"door")], [i, 0], "in place %d" % i)
		await _cross()
	check_eq([_friend.memory.count(&"heeded", &"door"), _friend.memory.count(&"alone", &"door")], [3, 1], "only the last one")
	check(not _friend.mind.do_they_know(&"door"), "it goes on showing it")
	await _stop()


func test_it_looks_at_each_thing_once() -> void:
	await _start()
	var looked: Array[Vector3] = []
	_friend.investigated.connect(func() -> void: looked.append(_friend.get("_sight")))
	_friend.memory.note(&"visited", &"reactor")
	var spots: Array[Vector3] = _session.arena.sights()
	check(spots.size() >= 4, "%d things" % spots.size())
	for spot: Vector3 in spots:
		_player.teleport(_session.ground().nearest(spot) + Vector3.UP * 0.1)
		await _ticks(200)
	check(looked.size() >= 1 and looked.size() <= 4, "%d of them" % looked.size())
	for i: int in looked.size():
		check(looked[i].is_finite() and looked.find(looked[i]) == i, "only once")
	await _stop()


func test_it_comes_back_from_far_and_leaves_what_it_did() -> void:
	await _start()
	for wish: CompanionMind.Wish in [CompanionMind.Wish.INVESTIGATE, CompanionMind.Wish.SHOW, CompanionMind.Wish.FETCH] as Array[CompanionMind.Wish]:
		_friend.mind.wish = wish
		_friend.set("_sight", _player.global_position + Vector3(2.0, 1.0, 2.0))
		_friend.set("_shown", &"door")
		_friend.set("_piece", _put_piece(Debris.Kind.CRATE))
		_friend.get("_view").quiet = 5.0
		_friend.global_position = _player.global_position + Vector3.UP * 60.0
		_friend.set("_think_in", 0.0)
		for i: int in 40:
			await _ticks(1)
			check(_friend.global_position.is_finite(), "it is somewhere, after %d" % wish)
		check(_friend.global_position.distance_to(_player.vortex_center()) < 12.0, "with them, after %d" % wish)
	await _stop()


func test_it_hides_from_a_blast_and_rests_in_the_calm() -> void:
	await _start()
	_friend.set("_sights_left", 0)
	var blast: Vector3 = _player.global_position + _turned(Vector3(-2.0, 1.0, -4.0))
	_session.blasted.emit(blast, 3.0)
	await _ticks(2)
	check_eq(_friend.mood, &"scared")
	await _ticks(45)
	check(_local(_friend.global_position).z > 0.0, "behind the player: %s" % _local(_friend.global_position))
	await _ticks(60)
	check_eq(_friend.mood, &"calm")
	_session.blasted.emit(blast + Vector3.UP * 200.0, 3.0)
	await _ticks(2)
	check_eq(_friend.mood, &"calm", "that one is far")
	await _ticks(600)
	check_eq(_friend.mood, &"sleepy")
	await _stop()


## The same scene for a stranger and for an old friend that has seen them fall by walkers.
func test_two_memories_act_differently() -> void:
	await _start()
	var heard: Array[Array] = []
	var spots: Array[Vector3] = []
	for is_old: bool in [false, true] as Array[bool]:
		if is_old:
			_friend.memory.grow(1.0)
			for i: int in 3:
				_friend.memory.note(&"down", &"walker")
				_friend.memory.note(&"alone", &"reactor")
		_friend.settle(&"reactor")
		_friend.behave(CompanionRules.PRESENT, true)
		_friend.set("_sights_left", 0)
		_told.clear()
		await _ticks(90)
		spots.append(_local(_friend.global_position))
		# One that would begin in a bit more than a second.
		var walker: Enemy = _put_enemy(&"walker", Vector3(-4.0, 1.5, 7.0))
		walker.sees_player = true
		walker.set("state", Walker.State.WALKING)
		walker.set("_walk_time", Walker.REST_SECONDS * walker.difficulty.rest - 1.4)
		await _ticks(60)
		walker.sees_player = false
		await _ticks(90)
		_session.enemies.erase(walker)
		walker.queue_free()
		var pieces: Array[Debris.Kind] = []
		pieces.resize(8)
		pieces.fill(Debris.Kind.CARGO)
		_load(pieces)
		await _ticks(90)
		_vortex.drop_all() if _vortex.has_method("drop_all") else _session.spawner.restock()
		heard.append(_told.filter(func(what: String) -> bool: return not what.begins_with("mood")))
	check_eq(heard[0], ["showed reactor"], "a stranger shows the generator, and that walker has time")
	check_eq(heard[1], ["warned walker"], "who remembers warns sooner, and knows that they need nobody for the other")
	check(spots[1].length() < spots[0].length() - 0.4, "and is closer: %s and %s" % [spots[1], spots[0]])
	await _stop()


func test_it_remembers_who_ended_the_run() -> void:
	await _start()
	var bond: float = _friend.memory.bond
	var walker: Enemy = _put_enemy(&"walker", Vector3(4.0, 1.5, -7.0))
	walker.fired.emit(walker.global_position, Vector3.FORWARD)
	_session.hurt_cause = GameSession.HurtCause.SHOT
	_session.hurt_from = walker.global_position
	_session.game_over.emit(0, 0)
	check_eq(_friend.memory.count(&"down", &"walker"), 1)
	check(_friend.memory.bond >= bond, "it does not hold it against them")
	check(not _friend.is_here(), "it goes")
	var again: CompanionMemory = CompanionMemory.new()
	again.path = _friend.memory.path
	again.load_file()
	check_eq([again.runs, again.count(&"down", &"walker"), again.count(&"visited", &"reactor")], [1, 1, 1], "on the disk")
	await _stop()


func test_nothing_of_it_is_left() -> void:
	await _start()
	_friend.set("_fetch_in", 0.0)
	var piece: Debris = _put_piece(Debris.Kind.CRATE)
	await _until(func() -> bool: return piece.state == Debris.State.ORBITING, 500)
	_session.set_paused(true)
	var at: Vector3 = _friend.global_position
	for i: int in 10:
		await tree.process_frame
	check_eq(_friend.global_position, at, "it waits in the pause")
	_session.set_paused(false)
	Settings.data.companion = false
	Settings.apply()
	_check_gone("at home")
	check_eq(piece.state, Debris.State.LOOSE, "it leaves what it had")
	await _ticks(60)
	_check_gone("at home")
	Settings.data.companion = true
	Settings.apply()
	check(_friend.is_here(), "and back at once")
	check_eq(_friend.memory.count(&"visited", &"reactor"), 1, "it is the same visit")
	_session.is_over = true
	_session.game_over.emit(0, 0)
	_check_gone("game over")
	Settings.apply()
	_check_gone("still")
	_main.call("retry")
	await _until(func() -> bool: return _friend.is_here(), 300)
	check_eq(_friend.memory.runs, 2, "another run")
	check_eq(_friend.mood, &"calm")
	_main.call("go_to_menu")
	_check_gone("the menu")
	await _ticks(60)
	_check_gone("the menu")
	await _stop()


## Asked for by the brief: less than 0.3 ms in each tick here.
func test_it_is_cheap() -> void:
	await _start()
	for i: int in 7:
		_put_enemy(&"drone", Vector3(3.0 * i - 9.0, 3.0, 8.0)).sees_player = true
	var ticks: int = 600
	var before: int = Time.get_ticks_usec()
	for i: int in ticks:
		_friend._physics_process(1.0 / 60.0)
		_friend.body._physics_process(1.0 / 60.0)
	var each: float = (Time.get_ticks_usec() - before) / 1000.0 / ticks
	print("companion: %.3f ms per tick" % each)
	check(each < 0.3, "%.3f ms" % each)
	await _stop()


func _start() -> void:
	_told.clear()
	await _setup()
	_friend = _main.get("companion")
	_friend.warned.connect(func(_at: Vector3, kind: StringName) -> void: _told.append("warned %s" % kind))
	_friend.fetched.connect(func() -> void: _told.append("fetched"))
	_friend.showed.connect(func(what: StringName) -> void: _told.append("showed %s" % what))
	_friend.mood_changed.connect(func(mood: StringName) -> void:
		if mood != &"happy":
			_told.append("mood %s" % mood))
	# Nobody else comes, and the wave does not end.
	_session.director.set("_to_spawn", 0)
	_session.clear_enemies()
	_calm_enemy().sees_player = false
	await _until(func() -> bool: return _friend.is_here(), 300)


func _stop() -> void:
	await _teardown()


func _check_gone(when: String) -> void:
	check(not _friend.is_here() and not _friend.body.can_process() and not _friend.is_physics_processing(), when)


## In the space of the player.
func _local(at: Vector3) -> Vector3:
	return (at - _player.global_position) * Basis(Vector3.UP, _player.look_yaw)


func _turned(way: Vector3) -> Vector3:
	return Basis(Vector3.UP, _player.look_yaw) * way


## Without moving nor thinking. at: in the space of the player.
func _put_enemy(kind: StringName, at: Vector3) -> Enemy:
	var enemy: Enemy = _session.spawn_enemy(kind, _player.global_position + _turned(at))
	enemy.set_physics_process(false)
	enemy.global_position = _player.global_position + _turned(at)
	enemy.grace = 0.0
	enemy.sees_player = false
	return enemy


func _put_piece(kind: Debris.Kind) -> Debris:
	var piece: Debris = Debris.create(kind)
	_session.spawner.add_child(piece)
	piece.global_position = _player.global_position + _turned(Vector3(-2.0, 0.6, -5.0))
	return piece


func _free(at: Vector3) -> bool:
	var query: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
	query.position = at
	query.collision_mask = Level.LAYER_WORLD
	return _player.get_world_3d().direct_space_state.intersect_point(query, 1).is_empty()

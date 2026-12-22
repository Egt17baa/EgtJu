extends TestCase
## The robots, on the roof and in the reactor room with its real colliders.

const RECORD_PATH: String = "user://test_enemies_record.cfg"

var _main: Node
var _session: GameSession
var _player: Player
var _vortex: Vortex


func test_a_walker_lands_walks_and_turns_red_before_it_shoots() -> void:
	await _setup()
	var walker: Walker = _session.spawn_enemy(&"walker", Vector3(0, 14, 5), 1.5)
	check_eq(walker.state, Walker.State.FALLING)
	var start: Vector3 = Vector3.INF
	var charged: int = -1
	var fired: int = -1
	var most_red: float = 0.0
	var walked: float = 0.0
	for i: int in 1200:
		await tree.physics_frame
		if walker.state == Walker.State.WALKING and not start.is_finite():
			start = walker.global_position
			check_near(start.y, Walker.CENTER, 0.1, "on the floor")
		if start.is_finite():
			walked = maxf(walked, walker.global_position.distance_to(start))
		if walker.is_charging() and charged < 0:
			charged = i
		if charged >= 0 and fired < 0:
			most_red = maxf(most_red, walker.get("_alert"))
			if not _session.projectiles.is_empty():
				fired = i
				break
	check(walked > 1.0, "it walks: %.1f m" % walked)
	check(charged >= 0 and fired > charged, "it warns and shoots")
	check(fired - charged >= int(Walker.WARNING_SECONDS * 1.5 * 60.0) - 2,
			"the script makes the warning longer: %d ticks" % (fired - charged))
	check_near(most_red, 1.0, 0.001, "red before the shot")
	_teardown()


func test_the_script_multiplies_the_warning_of_each_kind() -> void:
	var seconds: Dictionary[StringName, float] = {&"walker": Walker.WARNING_SECONDS, &"drone": Drone.WARNING_SECONDS}
	for kind: StringName in seconds:
		for warning: float in [1.0, 2.5] as Array[float]:
			await _setup()
			_session.is_harmless = true
			var enemy: Enemy = _session.spawn_enemy(kind, Vector3(0, 3, 6), warning)
			var told: Array[float] = []
			enemy.charging_started.connect(func(_enemy: Enemy, left: float) -> void: told.append(left))
			await _until(func() -> bool: return enemy.is_charging(), 900)
			var ticks: Array[int] = [0]
			while _session.projectiles.is_empty() and ticks[0] < 600:
				await tree.physics_frame
				ticks[0] += 1
			check_near(ticks[0] / 60.0, seconds[kind] * warning, 0.06, "%s x%.1f" % [kind, warning])
			check_near(told[0], seconds[kind] * warning, 0.001, "and it says so")
			_teardown()


func test_a_hard_hit_stops_the_shot_and_shields_fall_off() -> void:
	await _setup()
	var walker: Walker = _session.spawn_enemy(&"walker", Vector3(0, 3, 6))
	await _until(func() -> bool: return walker.is_charging(), 900)
	check(walker.is_charging(), "it aims")
	var lost: Array[StringName] = []
	walker.shield_lost.connect(func(part: StringName, _from: Transform3D) -> void: lost.append(part))
	_player.global_position = walker.global_position - walker.global_basis.z * 8.0
	walker.hit(26.0, _player.global_position)
	check(not walker.is_charging(), "stopped")
	check_eq(walker.state, Walker.State.STAGGERED)
	check_eq(lost, [&"shield_l"] as Array[StringName])
	_teardown()


func test_a_walker_is_weaker_from_behind_and_breaks_into_pieces() -> void:
	await _setup()
	var weak: Array[Vector3] = []
	var walker: Walker = _session.spawn_enemy(&"walker", Vector3(0, 3, 6))
	walker.weak_hit.connect(func(_enemy: Enemy, at: Vector3) -> void: weak.append(at))
	await _ticks(60)
	walker.hit(10.0, walker.global_position - walker.global_basis.z * 5.0)
	check_near(walker.health, Walker.HEALTH - 10.0)
	walker.hit(10.0, walker.global_position + walker.global_basis.z * 5.0)
	check_near(walker.health, Walker.HEALTH - 10.0 - 10.0 * Walker.BACK_FACTOR)
	check_eq(weak.size(), 1)
	var wreckage: Wreckage = (_main.get_node("World/Vfx") as VfxDirector).wreckage
	wreckage.clear()
	walker.hit(500.0, Vector3.ZERO)
	check(wreckage.count() >= 7, "pieces: %d" % wreckage.count())
	check(_session.enemies.is_empty(), "gone")
	await _until(func() -> bool: return wreckage.count() == 0, int((Wreckage.SECONDS + 3.0) * 60.0))
	check_eq(wreckage.count(), 0, "they crumble")
	_teardown()


func test_the_end_of_a_walker_hurts_its_neighbours() -> void:
	await _setup()
	var strokes: Array[int] = []
	_session.multi_killed.connect(func(count: int, _at: Vector3) -> void: strokes.append(count))
	var walker: Walker = _session.spawn_enemy(&"walker", Vector3(0, 1.2, 6))
	var near: Drone = _session.spawn_enemy(&"drone", Vector3(3, 1.2, 6))
	var far: Drone = _session.spawn_enemy(&"drone", Vector3(-12, 3, 6))
	near.health = 10.0
	walker.hit(500.0, Vector3.ZERO)
	await _ticks(2)
	check_eq(_session.enemies, [far] as Array[Enemy])
	check_near(far.health, Drone.HEALTH)
	check_eq(strokes, [2] as Array[int])
	_teardown()


## For a minute of game: nobody may stand still, fall or leave, in any level, whatever the player does.
func test_nobody_gets_stuck_or_leaves() -> void:
	for where: StringName in [&"", &"dock", &"cargo_deck", &"reactor"] as Array[StringName]:
		await _setup(where)
		_session.is_harmless = true
		for i: int in 3:
			_session.spawn_enemy(&"walker")
		for i: int in 2:
			_session.spawn_enemy(&"drone")
		var shots: Dictionary[Enemy, int] = {}
		for enemy: Enemy in _session.enemies:
			shots[enemy] = 0
			enemy.fired.connect(func(_from: Vector3, _to: Vector3) -> void: shots[enemy] += 1)
		var stays: Array[Vector3] = [Vector3(0, 0.1, 22), Vector3(14, 0.1, 12), Vector3(-14, 0.1, 10)]
		for tick: int in 3600:
			if tick % 1200 == 0:
				_player.global_position = _session.ground().nearest(stays[tick / 1200]) + Vector3.UP * 0.1
			await tree.physics_frame
			if tick % 60 != 0:
				continue
			for enemy: Enemy in _session.enemies:
				var at: Vector3 = enemy.global_position
				# The ones that fly can be over an obstacle.
				check(at.is_finite() and at.y > 0.5 and _session.ground().is_near(at, 1 if enemy is Walker else Drone.REACH),
						"%s: %s is out at %s" % [where, enemy.name, at])
		for enemy: Enemy in _session.enemies:
			check(shots[enemy] >= 3, "%s: %s shot %d times" % [where, enemy.name, shots[enemy]])
		_teardown()


func test_a_lost_enemy_comes_back() -> void:
	for kind: StringName in [&"walker", &"drone"] as Array[StringName]:
		await _setup(&"reactor")
		var enemy: Enemy = _session.spawn_enemy(kind)
		await _ticks(120)
		# Down the pit of the reactor, and beyond the walls.
		for place: Vector3 in [Vector3(0, -8, -19), Vector3(70, 3, 0), Vector3(0, 60, 0)] as Array[Vector3]:
			enemy.global_position = place
			await _ticks(150)
			check(_session.ground().is_near(enemy.global_position, Drone.REACH),
					"%s from %s is at %s" % [kind, place, enemy.global_position])
			check(enemy.global_position.y > 0.5 and enemy.global_position.y < 12.0, "at its height")
		_teardown()


func test_enemies_arrive_where_they_can_walk_and_under_the_ceiling() -> void:
	for level: StringName in [&"dock", &"cargo_deck", &"reactor"] as Array[StringName]:
		await _setup(level)
		for i: int in 30:
			var enemy: Enemy = _session.spawn_enemy(&"walker" if i % 2 == 0 else &"drone")
			check(_session.ground().is_near(enemy.position), "%s: over the floor: %s" % [level, enemy.position])
			check(enemy.position.distance_to(_player.global_position) > (5.0 if level == &"dock" else 8.0),
					"%s: not on the player" % level)
			_session.clear_enemies()
		_teardown()


func test_shots_and_marks_are_used_again() -> void:
	await _setup()
	_session.is_harmless = true
	var nodes: int = _session.get_child_count()
	for i: int in GameSession.SHOTS * 2:
		_session.fire(Vector3(0, 5, 0), Vector3.UP)
	check_eq(_session.projectiles.size(), GameSession.SHOTS, "the oldest ones start again")
	for i: int in GameSession.ZONES * 2:
		_session.aim_strike(Vector3.ZERO, 2.0, 1.0, 5.0)
	check_eq(_session.get_child_count(), nodes)
	_session.clear_enemies()
	check(_session.projectiles.is_empty(), "none in the air")
	_teardown()


func test_a_red_circle_hurts_who_stays_in_it() -> void:
	await _setup()
	var hurts: Array[float] = []
	_session.player_hurt.connect(func(amount: float) -> void: hurts.append(amount))
	_session.aim_strike(_player.global_position, 2.5, 0.5, 15.0)
	await _ticks(20)
	check(hurts.is_empty(), "not yet")
	await _ticks(20)
	check_eq(hurts, [15.0] as Array[float])
	_session.aim_strike(_player.global_position + Vector3(3, 0, 0), 2.5, 0.5, 15.0)
	await _ticks(60)
	check_eq(hurts.size(), 1, "out of it")
	_teardown()


func test_the_guardian_goes_through_its_phases() -> void:
	await _setup(&"reactor")
	_session.is_harmless = true
	var boss: Guardian = _session.spawn_enemy(&"guardian")
	var phases: Array[int] = []
	boss.phase_changed.connect(func(phase: int) -> void: phases.append(phase))
	await _ticks(5)
	check(not boss.is_open, "closed at first")
	boss.hit(100.0, _player.global_position, boss.aim_node().global_position)
	check_near(boss.health, Guardian.HEALTH - 100.0 * Guardian.ARMOR, 0.01, "the armor takes most of it")
	boss.hit(9999.0, _player.global_position)
	check_near(boss.health, Guardian.HEALTH * Guardian.PHASES[0], 0.01, "no hit skips a phase")
	check(boss.is_open, "its heart is in sight")
	boss.hit(100.0, _player.global_position, boss.aim_node().global_position)
	check_near(boss.health, Guardian.HEALTH * Guardian.PHASES[0], 0.01, "not while it changes")
	await _until(func() -> bool: return boss.state != Guardian.State.CHANGING, 400)
	var weak: Array[Vector3] = []
	boss.weak_hit.connect(func(_enemy: Enemy, at: Vector3) -> void: weak.append(at))
	var before: float = boss.health
	boss.hit(10.0, _player.global_position, boss.aim_node().global_position)
	var first: float = before - boss.health
	before = boss.health
	boss.hit(10.0, _player.global_position, boss.aim_node().global_position)
	check(before - boss.health > first, "hits in a row count for more")
	check_eq(weak.size(), 2)
	boss.hit(9999.0, _player.global_position)
	check_eq(phases, [2, 3] as Array[int])
	check(not boss.is_open, "closed again")
	# It has to open after its greatest attack, again and again.
	await _until(func() -> bool: return boss.is_open, 1800)
	check(boss.is_open, "it opens to cool down")
	await _until(func() -> bool: return not boss.is_open, 600)
	await _until(func() -> bool: return boss.is_open, 1800)
	check(boss.is_open, "and once more")
	var kills: Array[bool] = []
	_session.enemy_killed.connect(func(_at: Vector3, _points: int, last: bool) -> void: kills.append(last))
	boss.hit(9999.0, _player.global_position, boss.aim_node().global_position)
	check_eq(kills, [true] as Array[bool])
	check(boss.has_fallen() and _session.enemies.is_empty(), "down, but there for the story")
	_session.clear_enemies()
	await _ticks(3)
	check(is_instance_valid(boss) and _session.guardian == boss, "it stays")
	_session.restart()
	await _ticks(3)
	check(not is_instance_valid(boss), "until the next game")
	_teardown()


func test_many_hits_on_the_heart_stop_the_guardian() -> void:
	await _setup(&"reactor")
	_session.is_harmless = true
	var boss: Guardian = _session.spawn_enemy(&"guardian")
	boss.hit(9999.0, _player.global_position)
	await _until(func() -> bool: return boss.state != Guardian.State.CHANGING, 400)
	var stops: Array[Vector3] = []
	boss.staggered.connect(func(at: Vector3) -> void: stops.append(at))
	for i: int in 8:
		boss.hit(16.0, _player.global_position, boss.aim_node().global_position)
	check_eq(stops.size(), 1)
	check_eq(boss.state, Guardian.State.STAGGERED)
	check(not boss.is_charging(), "no attack goes on")
	_teardown()


func test_every_attack_of_the_guardian_warns_in_red() -> void:
	await _setup(&"reactor")
	_session.is_harmless = true
	var boss: Guardian = _session.spawn_enemy(&"guardian")
	var unwarned: Array[String] = []
	var attacks: Array[String] = []
	var note: Callable = func(what: String) -> void:
		attacks.append(what)
		if not boss.is_charging() or boss.get("_alert") < 1.0:
			unwarned.append(what)
	boss.fired.connect(func(_from: Vector3, _to: Vector3) -> void: note.call("shot"))
	boss.strike_aimed.connect(func(_at: Vector3, radius: float, seconds: float, _damage: float) -> void:
		check(seconds >= 0.9, "time to leave the circle: %.2f" % seconds)
		if radius < Guardian.STOMP_RADIUS:
			note.call("strike"))
	for phase: int in 3:
		await _ticks(1500)
		if phase < 2:
			boss.hit(9999.0, _player.global_position)
	check(attacks.has("shot") and attacks.has("strike"), "it attacks")
	check(unwarned.is_empty(), "without warning: %s" % [unwarned])
	_teardown()


func test_the_guardian_says_how_long_each_warning_lasts() -> void:
	await _setup(&"reactor")
	_session.is_harmless = true
	var boss: Guardian = _session.spawn_enemy(&"guardian", Vector3.INF, 1.25)
	var told: Array[float] = []
	boss.charging_started.connect(func(_enemy: Enemy, left: float) -> void: told.append(left))
	var seconds: Dictionary[Guardian.Attack, float] = {
		Guardian.Attack.VOLLEY: Guardian.VOLLEY_WARNING, Guardian.Attack.STRIKES: Guardian.STRIKES_WARNING,
		Guardian.Attack.STORM: Guardian.STORM_WARNING, Guardian.Attack.STOMP: Guardian.STOMP_WARNING,
	}
	for attack: Guardian.Attack in seconds:
		boss.call("_stop_charging")
		boss.sees_player = true
		boss.call("_begin", attack)
		var ticks: int = 0
		while boss.state == Guardian.State.CHARGING and ticks < 300:
			await tree.physics_frame
			ticks += 1
		check_near(told.back(), seconds[attack] * 1.25, 0.001, "attack %d" % attack)
		check_near(ticks / 60.0, told.back(), 0.06, "and it is true")
	_teardown()


func test_the_guardian_never_leaves_its_post() -> void:
	await _setup(&"reactor")
	_session.is_harmless = true
	var boss: Guardian = _session.spawn_enemy(&"guardian")
	for tick: int in 3000:
		await tree.physics_frame
		if tick % 30 == 0:
			var offset: Vector3 = boss.global_position - boss.post
			offset.y = 0.0
			check(offset.length() <= Guardian.POST_RADIUS + 1.5, "%.1f m away" % offset.length())
			check(_session.ground().is_near(boss.global_position), "over the floor")
			var gap: Vector3 = _player.global_position - boss.global_position
			_player.global_position += Vector3(-gap.z, 0, gap.x).normalized() * 0.1
	_teardown()


func test_there_is_always_something_to_launch_at_the_guardian() -> void:
	await _setup(&"reactor")
	_session.is_harmless = true
	for piece: Debris in Debris.active.duplicate() as Array[Debris]:
		piece.free()
	_session.spawner.set_physics_process(false)
	_session.spawn_enemy(&"guardian")
	await _ticks(600)
	var mass: float = 0.0
	for piece: Debris in Debris.active:
		if piece.global_position.distance_to(_player.global_position) < GameSession.SUPPLY_RADIUS + 3.0:
			mass += piece.mass_value
	check(mass >= GameSession.SUPPLY_MASS * 0.8, "%.0f within reach" % mass)
	_teardown()


func test_the_guardian_rises_stands_and_falls_for_the_story() -> void:
	await _setup(&"reactor")
	_session.stage_guardian(&"rising")
	var boss: Guardian = _session.guardian
	await _ticks(2)
	check(boss.global_position.y < 0.0, "it comes from below: %.1f" % boss.global_position.y)
	await _ticks(int(Guardian.RISE_SECONDS * 60.0) + 5)
	check(boss.global_position.y > 2.0, "over the edge: %.1f" % boss.global_position.y)
	_session.stage_guardian(&"standing")
	check_near(boss.global_position.y, Guardian.CENTER, 0.01)
	check(_session.enemies.is_empty(), "it is not fighting yet")
	var health: float = boss.health
	boss.hit(50.0, Vector3.ZERO)
	check_eq(boss.health, health)
	var before: Vector3 = boss.global_position
	check(_session.spawn_enemy(&"guardian") == boss, "the same one fights")
	check_eq(boss.global_position, before, "from where it stands")
	_session.clear_enemies()
	await _ticks(2)
	_session.stage_guardian(&"down")
	check(_session.guardian.has_fallen(), "resumed after its fall")
	_teardown()


## level: without any, a flat room that is always the same.
func _setup(level: StringName = &"") -> void:
	DirAccess.remove_absolute(RECORD_PATH)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("campaign_path", "user://test_enemies_campaign.cfg")
	_session = _main.get_node("World/GameSession")
	_player = _main.get_node("World/Player")
	_vortex = _main.get_node("World/Vortex")
	_session.record_path = RECORD_PATH
	tree.root.add_child(_main)
	await _until(func() -> bool: return _main.get("is_loaded"), 60)
	_main.call("start_endless")
	# Without waves of its own.
	_session.is_endless = false
	if level.is_empty():
		Arena.enter(_session)
	else:
		_session.go_to(level)
	if level != &"reactor":
		await _ticks(3)
		_session.spawner.restock()
		_session.restart()
	await _ticks(3)


func _teardown() -> void:
	tree.paused = false
	Engine.time_scale = 1.0
	_main.free()
	DirAccess.remove_absolute(RECORD_PATH)


func _until(condition: Callable, max_ticks: int) -> void:
	for i: int in max_ticks:
		if condition.call():
			return
		await tree.physics_frame


func _ticks(count: int) -> void:
	for i: int in count:
		await tree.physics_frame
	await tree.process_frame

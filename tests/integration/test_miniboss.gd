extends TestCase
## The miniboss of the endless mode: a large armoured robot with three plates.

const RECORD_PATH: String = "user://test_miniboss_record.cfg"

var _main: Node
var _session: GameSession
var _player: Player
var _vortex: Vortex


func test_it_is_about_twice_a_walker_with_three_plates() -> void:
	await _setup()
	var boss: Miniboss = _boss()
	check(boss.size >= 1.7 and boss.size <= 2.2, "size %.1f" % boss.size)
	check_eq(boss.plates_left(), 3)
	check_near(boss.max_health, Miniboss.BOSS_HEALTH)
	_teardown()


func test_the_plates_take_the_hits_and_under_them_it_is_weak() -> void:
	await _setup()
	var boss: Miniboss = _boss()
	var from: Vector3 = boss.global_position + Vector3(0, 0, 8)
	var weak: Array[int] = [0]
	boss.weak_hit.connect(func(_enemy: Enemy, _at: Vector3) -> void: weak[0] += 1)
	var health: float = boss.health
	boss.hit(20.0, from)
	check_near(boss.health, health - 20.0 * Miniboss.PLATE_SHARE, 0.01, "the armour")
	check_eq(boss.plates_left(), 3)
	boss.hit(Miniboss.PLATE_HEALTH, from)
	check_eq(boss.plates_left(), 2, "torn off")
	boss.is_heavy_blow = true
	boss.hit(5.0, from)
	boss.is_heavy_blow = false
	check_eq(boss.plates_left(), 1, "a heavy piece takes a whole one")
	boss.hit(Miniboss.PLATE_HEALTH, from)
	check_eq(boss.plates_left(), 0)
	check_eq(weak[0], 0)
	boss.state = Walker.State.STAGGERED
	health = boss.health
	boss.hit(20.0, from)
	check_near(boss.health, health - 20.0 * Miniboss.WEAK_FACTOR, 0.01, "the weak point")
	check_eq(weak[0], 1)
	_teardown()


func test_nothing_stops_what_it_is_doing() -> void:
	await _setup()
	var boss: Miniboss = _boss()
	await _attack(boss, Miniboss.Attack.SWEEP)
	boss.hit(200.0, _player.global_position)
	check(boss.is_charging() and boss.state == Walker.State.AIMING, "still aiming")
	_teardown()


func test_its_health_comes_from_the_level_and_grows_with_each_one() -> void:
	for level: int in [Difficulty.Level.EASY, Difficulty.Level.HARD]:
		await _setup(level)
		check_near(_boss().max_health, Miniboss.BOSS_HEALTH * Difficulty.HEALTH[level], 0.01)
		_teardown()
	await _setup()
	_session.director.wave = 15
	var third: Miniboss = _boss()
	check_eq(third.tier, 3)
	check_near(third.max_health, Miniboss.BOSS_HEALTH * (1.0 + 2.0 * Miniboss.TIER_HEALTH), 0.01)
	check(third.max_health > Miniboss.BOSS_HEALTH * 1.2, "%.0f" % third.max_health)
	_teardown()


func test_the_slam_rings_the_floor_under_the_player_and_warns() -> void:
	for tier: int in [1, 2, 4]:
		await _setup(Difficulty.Level.HARD)
		_session.director.wave = 5 * tier
		var boss: Miniboss = _boss()
		await _attack(boss, Miniboss.Attack.SLAM)
		var told: float = boss.get("_shot_in")
		check(told >= Difficulty.LEAST_WARNING, "red for %.2f" % told)
		var rings: Array[Array] = []
		boss.strike_aimed.connect(func(at: Vector3, radius: float, seconds: float, _damage: float) -> void:
			rings.append([at, radius, seconds]))
		await _ticks(200)
		check_eq(rings.size(), [1, 2, 2, 3][tier - 1] as int, "rings at tier %d" % tier)
		if not rings.is_empty():
			check((rings[0][0] as Vector3).distance_to(_player.global_position) < 0.5, "where they are")
			check(rings.all(func(ring: Array) -> bool: return ring[2] >= Difficulty.LEAST_RETREAT), "time to leave")
		_teardown()


## With a full glove, in Difícil, and a third of a second to see it.
func test_the_slam_can_be_left_running_any_way() -> void:
	for tier: int in [1, 4]:
		for way: Vector2 in [Vector2(0, 1), Vector2(0, -1), Vector2(-1, 0), Vector2(1, 0)]:
			await _setup(Difficulty.Level.HARD)
			_session.is_harmless = false
			_session.director.wave = 5 * tier
			await _fill_the_glove()
			# Off the four ways: what happens next to its body is in the next one.
			var boss: Miniboss = _boss_aside()
			await _attack(boss, Miniboss.Attack.SLAM)
			await _until(func() -> bool: return boss.state != Walker.State.AIMING, 200)
			await _ticks(20)
			_player.intent.move = way
			await _ticks(220)
			check_near(_session.health.current, HealthModel.MAX, 0.001, "tier %d, running %s" % [tier, way])
			_teardown()


## Right in front of it, any way but through it: its body blocks no other.
func test_the_slam_can_be_left_next_to_its_body() -> void:
	for tier: int in [1, 4]:
		for way: Vector2 in [Vector2(0, -1), Vector2(-1, 0), Vector2(1, 0)]:
			await _setup(Difficulty.Level.HARD)
			_session.is_harmless = false
			_session.director.wave = 5 * tier
			await _fill_the_glove()
			var boss: Miniboss = _boss(Vector3(0, 3, -Miniboss.PERSONAL_SPACE * Miniboss.SIZE - 0.3))
			await _attack(boss, Miniboss.Attack.SLAM)
			await _until(func() -> bool: return boss.state != Walker.State.AIMING, 200)
			await _ticks(20)
			_player.intent.move = way
			await _ticks(220)
			check_near(_session.health.current, HealthModel.MAX, 0.001, "tier %d, running %s" % [tier, way])
			_teardown()


## The chain gives the same way out in every level, with a full glove.
func test_the_slam_can_be_left_in_the_five_levels() -> void:
	for level: int in Difficulty.NAMES.size():
		await _setup(level)
		_session.is_harmless = false
		_session.director.wave = 20
		await _fill_the_glove()
		var boss: Miniboss = _boss_aside()
		await _attack(boss, Miniboss.Attack.SLAM)
		await _until(func() -> bool: return boss.state != Walker.State.AIMING, 300)
		await _ticks(20)
		_player.intent.move = Vector2(-1, 0)
		await _ticks(300)
		check_near(_session.health.current, HealthModel.MAX, 0.001, "level %d" % level)
		_teardown()


## Even if its way goes through the player, it stops before its body reaches them.
func test_it_does_not_walk_into_the_player() -> void:
	await _setup()
	var boss: Miniboss = _boss()
	boss.set_physics_process(true)
	await _until(func() -> bool: return boss.state == Walker.State.WALKING, 240)
	var nearest: float = INF
	for i: int in 60 * 6:
		boss.set("_way", PackedVector3Array([Vector3(0, 0, 12)]))
		boss.set("_next", 0)
		boss.set("_walk_time", 0.0)
		await tree.physics_frame
		nearest = minf(nearest, Vector2(boss.global_position.x, boss.global_position.z).length())
	check(nearest < 8.0, "it did come: %.1f" % nearest)
	# Half of its width, and the player.
	check(nearest > 3.3 / 2.0 * Miniboss.SIZE + 0.5, "%.1f m" % nearest)
	check(_player.global_position.length() < 0.2, "and it pushed nobody: %s" % _player.global_position)
	_teardown()


## It lands off the player, and is no wall for them until they are out of its body.
func test_it_does_not_land_on_the_player() -> void:
	await _setup()
	var boss: Miniboss = _boss(Vector3(1.0, 9, -1.0))
	boss.set_physics_process(true)
	await _until(func() -> bool: return boss.state == Walker.State.LANDING, 240)
	var gap: float = Vector2(boss.global_position.x, boss.global_position.z).length()
	check(gap > Miniboss.LANDING_SPACE * Miniboss.SIZE - 0.3, "it lands %.1f m away" % gap)
	check(_player.global_position.length() < 0.2, "nobody is pushed")
	_teardown()
	await _setup()
	boss = _boss(Vector3(0, Miniboss.CENTER * Miniboss.SIZE, -3.4))
	boss.state = Walker.State.LANDING
	var body: CollisionObject3D = boss.get("_hit_body")
	boss.call("_become_solid")
	check(body.collision_layer & Enemy.LAYER_BULK == 0, "not while they are in it")
	_player.teleport(Vector3(0, 0, 8))
	boss.call("_become_solid")
	check(body.collision_layer & Enemy.LAYER_BULK != 0, "but once they are out")
	_teardown()


## The fifth time, without its plates it hurries.
func test_from_the_fifth_time_on_it_hurries_without_plates() -> void:
	var waits: Array[int] = []
	for is_bare: bool in [false, true]:
		await _setup()
		_session.director.wave = 25
		var boss: Miniboss = _boss()
		if is_bare:
			_strip(boss)
		await _attack(boss, Miniboss.Attack.SLAM)
		await _until(func() -> bool: return boss.state == Walker.State.WALKING, 600)
		var from: int = Engine.get_physics_frames()
		await _until(func() -> bool: return boss.state == Walker.State.AIMING, 600)
		waits.append(Engine.get_physics_frames() - from)
		_teardown()
	check(waits[1] < waits[0] * 0.8, "%s ticks" % [waits])


## Where it can walk is known before it comes: finding it out takes a while.
func test_its_ground_is_known_from_the_start() -> void:
	await _setup()
	_session.director.set("_to_spawn", 0)
	_session.spawn_enemy(&"drone", Vector3(0, 5, -15)).can_fire = false
	_session.set_physics_process(true)
	await _ticks(40)
	check(_session.get("_boss_ground") != null, "in the first wave")
	_teardown()


## Between pillars where the others fit and it does not, it never comes.
func test_it_comes_where_it_has_room() -> void:
	await _setup()
	for x: int in range(-28, 29, 4):
		for z: int in range(-28, -5, 4):
			_session.arena.call("_add_collider", Vector3(x, 2, z), Vector3(1, 4, 1), Level.LAYER_WORLD)
	await _ticks(2)
	_session.set("_ground", null)
	_session.set("_boss_ground", null)
	check(_session.ground().is_free(Vector3(2, 0, -18)), "a walker fits there")
	var room: CylinderShape3D = CylinderShape3D.new()
	room.radius = Miniboss.BOSS_CLEARANCE - 0.1
	room.height = 2.0
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = room
	query.collision_mask = Level.LAYER_WORLD | Level.LAYER_BARRIER
	for i: int in 12:
		var boss: Enemy = _session.spawn_enemy(&"miniboss")
		query.transform.origin = Vector3(boss.global_position.x, 1.3, boss.global_position.z)
		check(_player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty(),
				"against something at %s" % boss.global_position)
		_session.clear_enemies()
	_teardown()


## In a corner, with it as near as it gets, there is a way out along the wall.
func test_it_locks_nobody_in_a_corner() -> void:
	for way: Vector2 in [Vector2(-1, 0), Vector2(0, 1)]:
		await _setup()
		_player.teleport(Vector3(28.8, 0, 28.8))
		var gap: float = Miniboss.PERSONAL_SPACE * Miniboss.SIZE + 0.1
		var boss: Miniboss = _boss(Vector3(28.8 - gap / sqrt(2.0), 3, 28.8 - gap / sqrt(2.0)))
		boss.set_physics_process(true)
		await _until(func() -> bool: return boss.state == Walker.State.WALKING, 240)
		boss.can_fire = false
		# Standing as when it attacks.
		boss.set("ground", null)
		await _ticks(5)
		check(boss.global_position.distance_to(_player.global_position) < gap + 2.5, "it is there")
		_player.intent.move = way
		await _ticks(150)
		var gone: Vector3 = _player.global_position
		check(minf(gone.x, gone.z) < 20.0, "running %s it is left at %s" % [way, gone])
		_teardown()


func test_the_sweep_goes_from_one_side_to_the_other() -> void:
	for tier: int in [1, 3]:
		await _setup()
		_session.director.wave = 5 * tier
		var boss: Miniboss = _boss()
		var sides: Array[float] = []
		boss.fired.connect(func(from: Vector3, way: Vector3) -> void:
			var to_player: Vector3 = _player.vortex_center() - from
			sides.append(Vector2(to_player.x, to_player.z).angle_to(Vector2(way.x, way.z))))
		await _attack(boss, Miniboss.Attack.SWEEP)
		check(float(boss.get("_shot_in")) >= Difficulty.LEAST_WARNING, "it warns")
		await _ticks(300)
		check_eq(sides.size(), Miniboss.SWEEP_SHOTS * (2 if tier >= 3 else 1), "tier %d" % tier)
		if sides.size() >= Miniboss.SWEEP_SHOTS:
			var first: Array[float] = sides.slice(0, Miniboss.SWEEP_SHOTS)
			check(first.min() < -0.3 and first.max() > 0.3, "across: %s" % [first])
			if tier >= 3:
				check(signf(sides[Miniboss.SWEEP_SHOTS]) == signf(first[-1]), "and back")
		_teardown()


## The line tells where it will shoot: in the last instant it no longer follows who moves away.
func test_the_sweep_does_not_follow_who_moves_at_the_end() -> void:
	await _setup()
	var boss: Miniboss = _boss()
	var shots: Array[Array] = []
	boss.fired.connect(func(from: Vector3, way: Vector3) -> void: shots.append([from, way]))
	await _attack(boss, Miniboss.Attack.SWEEP)
	_player.teleport(Vector3(5, 0, 0))
	var aimed: Vector3 = _player.vortex_center()
	await _until(func() -> bool: return float(boss.get("_shot_in")) <= 0.12, 200)
	check(shots.is_empty(), "it still warns")
	_player.teleport(Vector3(-5, 0, 0))
	await _until(func() -> bool: return boss.state == Walker.State.WALKING, 300)
	check_eq(shots.size(), Miniboss.SWEEP_SHOTS)
	if shots.size() == Miniboss.SWEEP_SHOTS:
		@warning_ignore("integer_division")
		var middle: Array = shots[shots.size() / 2]
		var off: Array[float] = []
		for place: Vector3 in [aimed, _player.vortex_center()] as Array[Vector3]:
			off.append(((place - middle[0]) * Vector3(1, 0, 1)).angle_to((middle[1] as Vector3) * Vector3(1, 0, 1)))
		check(off[0] < off[1] * 0.5, "%.2f from where they were, %.2f from where they are" % off)
	_teardown()


func test_each_sweep_begins_on_the_other_side() -> void:
	await _setup()
	var boss: Miniboss = _boss()
	var sides: Array[float] = []
	boss.fired.connect(func(from: Vector3, way: Vector3) -> void:
		var to_player: Vector3 = _player.vortex_center() - from
		sides.append(Vector2(to_player.x, to_player.z).angle_to(Vector2(way.x, way.z))))
	var begun: Array[float] = []
	for i: int in 2:
		sides.clear()
		await _attack(boss, Miniboss.Attack.SWEEP)
		await _until(func() -> bool: return boss.state == Walker.State.WALKING, 300)
		check_eq(sides.size(), Miniboss.SWEEP_SHOTS)
		begun.append(0.0 if sides.is_empty() else sides[0])
	check(absf(begun[0]) > 0.3 and absf(begun[1]) > 0.3 and signf(begun[0]) != signf(begun[1]), "%s" % [begun])
	_teardown()


## Behind a wall nothing begins; once it is gone, it does.
func test_it_does_not_attack_through_a_wall() -> void:
	await _setup()
	# With the wall there it would not know the other half.
	_session.boss_ground()
	var others: Array[Node] = _session.arena.get_children()
	_session.arena.call("_add_collider", Vector3(0, 10, -6), Vector3(64, 20, 1), Level.LAYER_WORLD)
	var wall: Node = _session.arena.get_children().filter(func(one: Node) -> bool: return one not in others)[0]
	var boss: Miniboss = _boss(Vector3(0, 3, -14))
	boss.can_fire = true
	boss.set_physics_process(true)
	var told: Array[int] = [0]
	boss.charging_started.connect(func(_enemy: Enemy, _seconds: float) -> void: told[0] += 1)
	await _until(func() -> bool: return boss.state == Walker.State.WALKING, 240)
	await _ticks(240)
	check(boss.global_position.z < -6.0, "it is on the other side")
	check_eq(told[0], 0, "nobody could see it coming")
	wall.free()
	await _until(func() -> bool: return told[0] > 0, 240)
	check_eq(told[0], 1, "it was only waiting to see them")
	_teardown()


## Whatever it was doing: the end of the game has to be seen in peace.
func test_it_stops_at_once_when_the_game_is_over() -> void:
	for attack: Miniboss.Attack in [Miniboss.Attack.SLAM, Miniboss.Attack.SWEEP] as Array[Miniboss.Attack]:
		for moment: Walker.State in [Walker.State.AIMING, Walker.State.SHOOTING] as Array[Walker.State]:
			await _setup()
			_session.director.wave = 20
			var about: String = "attack %d, state %d" % [attack, moment]
			var boss: Miniboss = _boss()
			await _attack(boss, attack)
			await _until(func() -> bool: return boss.state == moment, 200)
			await _ticks(5)
			check_eq(boss.state, moment, about)
			var after: Array[int] = [0]
			boss.strike_aimed.connect(func(_a: Vector3, _r: float, _s: float, _d: float) -> void: after[0] += 1)
			boss.fired.connect(func(_from: Vector3, _way: Vector3) -> void: after[0] += 1)
			_session.health.damage(1000.0, true)
			_session.call("_end")
			var lit: int = 0
			for i: int in 150:
				await tree.physics_frame
				var lights: Array = (boss.get("_glares") as Array) + (boss.get("_beams") as Array)
				if boss.is_charging() or lights.any(func(light: Node3D) -> bool: return light.visible):
					lit += 1
			check_eq(after[0], 0, "circles and shots, " + about)
			check_eq(lit, 0, "ticks with its light or its line, " + about)
			_teardown()


func test_scrap_in_orbit_stops_the_sweep() -> void:
	for tier: int in [1, 3, Miniboss.DENSE_TIER]:
		var level: int = Difficulty.Level.MEDIUM if tier == 1 else Difficulty.Level.HARD
		await _setup(level)
		_session.director.wave = 5 * tier
		_session.is_harmless = false
		await _fill_the_glove()
		var held: float = _vortex.model.load_mass()
		var boss: Miniboss = _boss()
		await _attack(boss, Miniboss.Attack.SWEEP)
		await _ticks(300)
		check_near(_session.health.current, HealthModel.MAX, 0.001, "tier %d" % tier)
		check(_vortex.model.load_mass() < held, "it cost pieces")
		_teardown()


## Without anything in orbit, running any way each pass costs one hit at most.
func test_the_sweep_takes_one_hit_at_most_from_who_runs() -> void:
	for way: Vector2 in [Vector2(0, 1), Vector2(0, -1), Vector2(-1, 0), Vector2(1, 0)]:
		await _setup(Difficulty.Level.HARD)
		_session.is_harmless = false
		var boss: Miniboss = _boss()
		await _attack(boss, Miniboss.Attack.SWEEP)
		_player.intent.move = way
		await _ticks(240)
		check(_session.health.current >= HealthModel.MAX - boss.shot_damage * Difficulty.DAMAGE[Difficulty.Level.HARD] - 0.01,
				"running %s: %.0f" % [way, _session.health.current])
		_teardown()


func test_it_attacks_on_its_own_in_turns_and_waits_for_its_turn() -> void:
	var is_bare: bool = true
	for level: int in [Difficulty.Level.EASY, Difficulty.Level.MEDIUM, Difficulty.Level.MEDIUM]:
		await _setup(level)
		var boss: Miniboss = _session.spawn_enemy(&"miniboss", Vector3(0, 8, -14))
		# In one of them, without its plates.
		if is_bare:
			_strip(boss)
		is_bare = not is_bare
		_session.spawn_enemy(&"sniper", Vector3(8, 8, -18))
		_session.spawn_enemy(&"hunter", Vector3(-10, 1, -12))
		var rings: Array[int] = [0]
		var shots: Array[int] = [0]
		var told: Array[float] = []
		boss.strike_aimed.connect(func(_a: Vector3, _r: float, _s: float, _d: float) -> void: rings[0] += 1)
		boss.fired.connect(func(_from: Vector3, _way: Vector3) -> void: shots[0] += 1)
		for enemy: Enemy in _session.enemies:
			enemy.charging_started.connect(func(_one: Enemy, seconds: float) -> void: told.append(seconds))
		var most: int = 0
		for i: int in 60 * 30:
			await tree.physics_frame
			var now: int = 0
			for one: Enemy in _session.enemies:
				if one.is_charging() and (one is not Hunter or (one as Hunter).state == Hunter.State.AIMING):
					now += 1
			most = maxi(most, now)
		check(rings[0] > 0 and shots[0] > 0, "both attacks: %d rings, %d shots" % [rings[0], shots[0]])
		check(most <= Difficulty.AIMING[level], "level %d: %d at once" % [level, most])
		check(told.all(func(seconds: float) -> bool: return seconds >= Difficulty.LEAST_WARNING), "all warn")
		_teardown()


# ---- Without its plates

## Its arms take what hits it, but for a while after each of its attacks.
func test_without_plates_it_covers_itself_and_opens_after_attacking() -> void:
	await _setup()
	var boss: Miniboss = _boss()
	var turret: TurretAim = boss.get("_turret")
	check(not boss.is_guarding(), "its plates do it")
	_strip(boss)
	check(boss.is_guarding(), "at once")
	var clanks: Array[int] = [0]
	boss.deflected.connect(func(_enemy: Enemy, _at: Vector3) -> void: clanks[0] += 1)
	var health: float = boss.health
	boss.hit(20.0, _player.global_position)
	check_near(boss.health, health - 20.0 * Miniboss.GUARD_SHARE, 0.01, "its arms")
	check_eq(clanks[0], 1, "and it is heard")
	var opened: Array[int] = [0]
	boss.opened.connect(func(_at: Vector3) -> void: opened[0] += 1)
	await _attack(boss, Miniboss.Attack.SLAM)
	await _ticks(20)
	check(boss.is_guarding() and turret.guard > 0.95, "also while it attacks: %.2f" % turret.guard)
	await _until(func() -> bool: return not boss.is_guarding(), 900)
	check_eq(opened[0], 1)
	health = boss.health
	boss.hit(20.0, _player.global_position)
	check_near(boss.health, health - 20.0 * Miniboss.WEAK_FACTOR, 0.01, "the weak point")
	var ticks: int = 0
	while not boss.is_guarding() and ticks < 600:
		ticks += 1
		await tree.physics_frame
		if ticks == 30:
			check(turret.guard < 0.05, "its arms are down: %.2f" % turret.guard)
	check(ticks >= 60 * 2.0 and ticks < 60 * 4, "open for %.1f s" % (ticks / 60.0))
	_teardown()


## Slam and sweep, one after the other, with the same warnings; before that, one at a time.
func test_without_plates_it_chains_its_attacks() -> void:
	await _setup()
	var boss: Miniboss = _boss()
	var told: Array[float] = []
	boss.charging_started.connect(func(_enemy: Enemy, seconds: float) -> void: told.append(seconds))
	await _attack(boss, Miniboss.Attack.SLAM)
	await _until(func() -> bool: return boss.state != Walker.State.AIMING and boss.state != Walker.State.SHOOTING, 400)
	check_eq(told.size(), 1, "with them it does one thing")
	check_eq(boss.state, Walker.State.WALKING, "and goes on")
	_strip(boss)
	told.clear()
	boss.begin(Miniboss.Attack.SLAM)
	await _until(func() -> bool: return not boss.is_guarding(), 900)
	check_eq(told, [Miniboss.SLAM_RED, Miniboss.SWEEP_RED] as Array[float])
	_teardown()


## It does not matter what came next when it lost them: what comes after it can be learnt.
func test_without_plates_it_always_begins_with_the_slam() -> void:
	await _setup()
	var boss: Miniboss = _boss()
	# After this one, the sweep would be next.
	await _attack(boss, Miniboss.Attack.SLAM)
	await _until(func() -> bool: return boss.state == Walker.State.WALKING, 400)
	_strip(boss)
	var done: Array[String] = []
	boss.strike_aimed.connect(func(_a: Vector3, _r: float, _s: float, _d: float) -> void: done.append("circle"))
	boss.fired.connect(func(_from: Vector3, _way: Vector3) -> void: done.append("shot"))
	await _until(func() -> bool: return not boss.is_guarding(), 1200)
	check_eq(done.slice(0, 2), ["circle", "shot"] as Array[String])
	_teardown()


## With others that never let it aim, it opens all the same: it can always be broken.
func test_it_opens_even_if_its_turn_never_comes() -> void:
	await _setup(Difficulty.Level.EASY)
	var boss: Miniboss = _boss()
	_strip(boss)
	var told: Array[int] = [0]
	boss.charging_started.connect(func(_enemy: Enemy, _seconds: float) -> void: told[0] += 1)
	await _attack(boss, Miniboss.Attack.SLAM)
	var other: Drone = _session.spawn_enemy(&"drone", Vector3(8, 3, -12))
	other.set_physics_process(false)
	other.call("_start_charging", 1.0)
	await _until(func() -> bool: return not boss.is_guarding(), 60 * 12)
	check(other.is_charging(), "the other one is still at it")
	check(not boss.is_guarding(), "it opens")
	check_eq(told[0], 1, "without the sweep")
	_teardown()


## What has to be hit is there to be seen, and larger when it is the moment.
func test_its_weak_point_is_seen_and_grows_when_it_opens() -> void:
	await _setup()
	var boss: Miniboss = _boss()
	var core: MeshInstance3D = boss.get("_core")
	var wide: Callable = func() -> float: return (core.global_transform * core.get_aabb()).size.x
	await _attack(boss, Miniboss.Attack.SLAM)
	await _until(func() -> bool: return boss.state == Walker.State.WALKING, 400)
	_strip(boss)
	await _ticks(2)
	var usual: float = wide.call()
	check(core.is_visible_in_tree() and usual > 0.5, "%.2f m, covered" % usual)
	await _until(func() -> bool: return not boss.is_guarding(), 1200)
	await _ticks(2)
	for i: int in 60:
		await tree.physics_frame
		if not core.is_visible_in_tree() or wide.call() < usual * 1.05:
			check(false, "%.2f m, open" % wide.call())
			break
	check(not boss.is_guarding(), "open all that time")
	_teardown()


## In every level each one of the chain warns as much as by itself, and the shots do not
## come before the circle has burst.
func test_the_chain_warns_as_much_in_the_five_levels() -> void:
	for level: int in Difficulty.NAMES.size():
		await _setup(level)
		_session.director.wave = 20
		var boss: Miniboss = _boss()
		_strip(boss)
		var told: Array[float] = []
		var last_circle: Array[float] = [0.0]
		var first_shot: Array[float] = [0.0]
		var now: Callable = func() -> float: return Engine.get_physics_frames() / 60.0
		boss.charging_started.connect(func(_enemy: Enemy, seconds: float) -> void: told.append(seconds))
		boss.strike_aimed.connect(func(_at: Vector3, _radius: float, seconds: float, _damage: float) -> void:
			check(seconds >= Difficulty.LEAST_RETREAT, "time to leave")
			last_circle[0] = now.call() + seconds)
		boss.fired.connect(func(_from: Vector3, _way: Vector3) -> void:
			if first_shot[0] == 0.0:
				first_shot[0] = now.call())
		await _attack(boss, Miniboss.Attack.SLAM)
		await _until(func() -> bool: return not boss.is_guarding(), 1200)
		check_eq(told.size(), 2, "level %d" % level)
		for i: int in told.size():
			check(told[i] >= Difficulty.LEAST_WARNING, "level %d: %.2f" % [level, told[i]])
			check_near(told[i], boss.difficulty.warned([Miniboss.SLAM_RED, Miniboss.SWEEP_RED][i] as float), 0.001)
		check(first_shot[0] >= last_circle[0] + 0.1, "level %d: %.2f s after it" % [level, first_shot[0] - last_circle[0]])
		_teardown()


## With one finger, a full glove, and a third of a second to see it.
func test_the_chain_can_be_left_in_the_five_levels() -> void:
	for level: int in Difficulty.NAMES.size():
		for way: Vector2 in [Vector2(-1, 0), Vector2(0, -1)]:
			await _setup(level)
			_session.is_harmless = false
			_session.director.wave = 20
			await _fill_the_glove()
			var boss: Miniboss = _boss_aside()
			_strip(boss)
			await _attack(boss, Miniboss.Attack.SLAM)
			await _until(func() -> bool: return boss.state != Walker.State.AIMING, 300)
			await _ticks(20)
			_player.intent.move = way
			await _until(func() -> bool: return not boss.is_guarding(), 1200)
			await _ticks(60)
			check_near(_session.health.current, HealthModel.MAX, 0.001, "level %d, running %s" % [level, way])
			_teardown()


## Without anything in orbit either, a chain costs two hits at most, and never the slam.
func test_the_chain_forgives_who_has_nothing_in_orbit() -> void:
	for level: int in [Difficulty.Level.EASY, Difficulty.Level.HARD]:
		for way: Vector2 in [Vector2(1, 0), Vector2(0, -1)]:
			await _setup(level)
			_session.is_harmless = false
			var boss: Miniboss = _boss()
			_strip(boss)
			await _attack(boss, Miniboss.Attack.SLAM)
			_player.intent.move = way
			await _until(func() -> bool: return not boss.is_guarding(), 1200)
			await _ticks(60)
			check(_session.health.current >= HealthModel.MAX - 2.0 * boss.shot_damage * Difficulty.DAMAGE[level] - 0.01,
					"level %d, running %s: %.0f" % [level, way, _session.health.current])
			_teardown()


## Its shields come together in front of its weak point.
func test_its_arms_cover_the_weak_point() -> void:
	await _setup()
	var boss: Miniboss = _boss()
	var skeleton: Skeleton3D = boss.get("_skeleton")
	var turret: TurretAim = boss.get("_turret")
	var core: Node3D = boss.get("_core")
	var sides: Array[Array] = []
	var places: Array[Vector3] = []
	# Only then are the bones where they are drawn.
	turret.modification_processed.connect(func() -> void:
		places.clear()
		for bone: StringName in Walker.SHIELD_BONES:
			var at: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone))
			places.append(boss.to_local(at.origin) - core.position))
	for guard: float in [0.0, 1.0] as Array[float]:
		turret.guard = guard
		await _ticks(3)
		sides.append(places.duplicate())
	var open: Array = sides[0]
	var closed: Array = sides[1]
	for i: int in 2:
		check(absf(closed[i].x) < absf(open[i].x) * 0.5, "from %s to %s" % [open[i], closed[i]])
		check(closed[i].z < 0.0, "in front of it: %s" % closed[i])
	_teardown()


## Who does not aim must not throw all that they have against its arms.
func test_the_assist_waits_until_it_opens() -> void:
	await _setup()
	var boss: Miniboss = _boss()
	var assist: Assist = _main.get("_assist")
	check(not assist.call("_is_useless", boss), "its plates have to be hit")
	_strip(boss)
	check(assist.call("_is_useless", boss), "covered")
	boss.state = Walker.State.STAGGERED
	check(not assist.call("_is_useless", boss), "open")
	_teardown()


func test_it_is_told_once_that_it_covers_itself() -> void:
	await _setup()
	var hud: Hud = _main.get_node("UI/Hud")
	var banner: Label = hud.get("_banner")
	var boss: Miniboss = _boss()
	_strip(boss)
	check_eq(banner.text, EndlessDirector.CORNERED_NAME)
	hud.announce("")
	await _attack(boss, Miniboss.Attack.SLAM)
	await _until(func() -> bool: return not boss.is_guarding(), 900)
	await _until(func() -> bool: return boss.is_guarding(), 900)
	check_eq(banner.text, "", "only once")
	_teardown()


func test_it_leaves_good_scrap() -> void:
	await _setup()
	_clear_scrap()
	var boss: Miniboss = _boss()
	boss.hit(1e4, _player.global_position)
	boss.hit(1e4, _player.global_position)
	await _ticks(3)
	check(boss == null or not is_instance_valid(boss) or boss.health <= 0.0, "broken")
	var kinds: Array = Debris.active.map(func(piece: Debris) -> Debris.Kind: return piece.kind)
	check(kinds.count(Debris.Kind.SCRAP) >= GameSession.BOSS_SCRAP, "scrap: %d" % kinds.count(Debris.Kind.SCRAP))
	check(Debris.Kind.CARGO in kinds and Debris.Kind.BARREL in kinds, "and heavy pieces")
	_teardown()


## The orbit is what it is broken with: it cannot run out.
func test_there_is_always_something_to_throw_at_it() -> void:
	await _setup()
	_clear_scrap()
	_boss()
	_session.set_physics_process(true)
	_session.director.set("_to_spawn", 0)
	await _ticks(60)
	check(not Debris.active.is_empty(), "something falls")
	_teardown()


## Its plates and its weak point are on its front.
func test_it_walks_facing_the_player() -> void:
	await _setup()
	var boss: Miniboss = _session.spawn_enemy(&"miniboss", Vector3(14, 3, -16))
	boss.can_fire = false
	await _until(func() -> bool: return boss.state == Walker.State.WALKING, 240)
	var from: Vector3 = boss.global_position
	await _ticks(90)
	for i: int in 180:
		await tree.physics_frame
		var to_player: Vector3 = _player.global_position - boss.global_position
		to_player.y = 0.0
		var off: float = (-boss.global_basis.z).angle_to(to_player.normalized())
		if off > 0.3:
			check(false, "%.0f degrees away" % rad_to_deg(off))
			break
		check(true, "")
	check(boss.global_position.distance_to(from) > 1.0, "and it does walk")
	_teardown()


func test_its_wave_is_told_with_a_banner() -> void:
	await _setup()
	var hud: Hud = _main.get_node("UI/Hud")
	_session.director.wave = 5
	_session.director.begin_wave()
	_session.wave_started.emit(5)
	check_eq((hud.get("_banner") as Label).text, EndlessDirector.BOSS_NAME)
	check_eq((hud.get("_hint") as Label).text, EndlessDirector.BOSS_ADVICE)
	_teardown()


func test_the_dome_of_an_escort_covers_all_of_it() -> void:
	await _setup()
	var boss: Miniboss = _boss()
	var escort: Escort = _session.spawn_enemy(&"escort", Vector3(3, 1.2, -12))
	escort.can_fire = false
	await _ticks(90)
	var i: int = escort.covered().find(boss)
	check(i >= 0, "covered")
	if i >= 0:
		var domes: Array = escort.get("_domes")
		var large: float = (domes[i] as MeshInstance3D).global_transform.basis.get_scale().x
		check(large >= Escort.DOME_LARGE * Miniboss.SIZE - 0.1, "%.1f" % large)
	_teardown()


func test_its_name_and_health_are_on_top() -> void:
	await _setup()
	var hud: Hud = _main.get_node("UI/Hud")
	var title: Label = hud.get("_boss_name")
	_boss()
	await _ticks(2)
	check(title.visible and title.text == EndlessDirector.BOSS_NAME, "%s" % title.text)
	check_eq((hud.get("_banner") as Label).text, "")
	_session.is_endless = true
	_session.restart()
	check(not title.visible, "gone with the run")
	_teardown()


## A demolition machine, and not a large sentinel: its own metal, in one draw, that breaks into its own pieces.
func test_it_is_a_machine_of_its_own() -> void:
	await _setup()
	var boss: Miniboss = _boss()
	var skin: MeshInstance3D = boss.get("_skin")
	check(skin.mesh != Walker.MESH, "its own mesh")
	check_eq(skin.mesh.get_surface_count(), 1, "one draw")
	var triangles: float = (skin.mesh as ArrayMesh).surface_get_array_index_len(0) / 3.0
	check(triangles > 15000.0 and triangles <= 45000.0, "%d triangles" % triangles)
	var drawn: int = 0
	for part: GeometryInstance3D in boss.find_children("*", "GeometryInstance3D", true, false) as Array[Node]:
		drawn += int(part.is_visible_in_tree() and part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	check(drawn <= 4, "%d draws" % drawn)
	for part: StringName in boss.wreck_parts():
		check(part.begins_with("miniboss_") and Wreckage.has_piece(part), part)
	_teardown()


## The hits fall where they did: it is as large as the robot whose skeleton moves it.
## In all that it does, as it stands and with its arms closed: the bar of each arm comes out of its cylinder and gets to
## its fist, and nothing goes through the floor.
func test_it_stays_in_one_piece() -> void:
	await _setup()
	var boss: Miniboss = _boss_aside()
	boss.set_physics_process(false)
	var skin: MeshInstance3D = boss.get("_skin")
	var skeleton: Skeleton3D = skin.get_parent()
	var animator: AnimationPlayer = boss.get("_animator")
	var turret: TurretAim = boss.get("_turret")
	var points: Dictionary[int, PackedVector3Array] = _points_by_bone(skin.mesh)
	var worst: Dictionary[String, float] = {"off": 0.0, "out": -INF, "short": 0.0, "poses": 0.0}
	var arms: RamArms = skeleton.find_children("*", "RamArms", false, false)[0]
	# Only then are the bones where they are drawn.
	arms.modification_processed.connect(func() -> void: _measure(skeleton, points, worst))
	for title: String in ["Idle-cycle", "Walk-cycle", "TurnLeft-cycle", "TurnRight-cycle", "Damage_heavy", "Damage_take1", "Damage_take2"] as Array[String]:
		animator.play(title, 0.0)
		animator.speed_scale = 0.0
		for i: int in 16:
			animator.seek(animator.get_animation(title).length * i / 16.0, true)
			for guard: float in [0.0, 0.5, 1.0] as Array[float]:
				turret.guard = guard
				await tree.process_frame
	check(worst["poses"] > 300.0, "%d poses" % worst["poses"])
	check(worst["off"] < 0.02, "the bar is in the line of the cylinder and the fist: %.3f m off" % worst["off"])
	check(worst["out"] < -0.2, "it never leaves the cylinder: %.2f m from its mouth" % worst["out"])
	check(worst["short"] < 0.12, "and gets to the fist: %.2f m" % worst["short"])
	for part: String in ["-Hand", "-Shield", "-RearFoot"] as Array[String]:
		check(worst[part] > -0.05, "%s: %.2f m from the floor" % [part, worst[part]])
	check(worst["apart"] > -0.02, "each ram on its own side, as they cannot go through each other: %.2f m" % worst["apart"])
	_teardown()


func _measure(skeleton: Skeleton3D, points: Dictionary[int, PackedVector3Array], worst: Dictionary[String, float]) -> void:
	var moved: Callable = func(title: String) -> Transform3D:
		var bone: int = skeleton.find_bone(title)
		return skeleton.get_bone_global_pose(bone) * skeleton.get_bone_global_rest(bone).affine_inverse()
	worst["poses"] += 1.0
	for side: String in RamArms.SIDES:
		var mirror: Vector3 = Vector3(1.0 if side == "L" else -1.0, 1.0, 1.0)
		var arm: Transform3D = moved.call(side + "-Arm")
		var shoulder: Vector3 = arm * (RamArms.SHOULDER * mirror)
		var way: Vector3 = arm.basis * ((RamArms.FIST - RamArms.SHOULDER) * mirror).normalized()
		var fist: Vector3 = (moved.call(side + "-Hand") as Transform3D) * (RamArms.FIST * mirror) - shoulder
		var bar: Transform3D = moved.call(String(RamArms.bar_bone(side)))
		var from: float = INF
		var to: float = -INF
		worst["off"] = maxf(worst["off"], (fist - way * fist.dot(way)).length())
		for point: Vector3 in points[skeleton.find_bone(RamArms.bar_bone(side))]:
			var at: Vector3 = bar * point - shoulder
			from = minf(from, at.dot(way))
			to = maxf(to, at.dot(way))
			# With the bars of its two pistons.
			worst["off"] = maxf(worst["off"], (at - way * at.dot(way)).length() - 0.35)
		worst["out"] = maxf(worst["out"], from - RamArms.MOUTH)
		worst["short"] = maxf(worst["short"], absf(to - fist.length()))
		for part: String in ["-Hand", "-Shield", "-RearFoot"] as Array[String]:
			var low: Transform3D = moved.call(side + part)
			for point: Vector3 in points[skeleton.find_bone(side + part)]:
				worst[part] = minf(worst.get(part, INF), (low * point).y)
				if part != "-RearFoot":
					worst["apart"] = minf(worst.get("apart", INF), (low * point).x * mirror.x)


## Of its vertices as they are at rest, those furthest out: the others cannot get further.
func _points_by_bone(mesh: Mesh) -> Dictionary[int, PackedVector3Array]:
	var arrays: Array = mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var all: Dictionary[int, PackedVector3Array] = {}
	for i: int in vertices.size():
		if bones[i * 4] not in all:
			all[bones[i * 4]] = PackedVector3Array()
		all[bones[i * 4]].append(vertices[i])
	var outer: Dictionary[int, PackedVector3Array] = {}
	for bone: int in all:
		outer[bone] = PackedVector3Array()
		for x: int in [-1, 0, 1] as Array[int]:
			for y: int in [-2, -1, 0, 1, 2] as Array[int]:
				for z: int in [-1, 0, 1] as Array[int]:
					var far: Vector3 = all[bone][0]
					for point: Vector3 in all[bone]:
						if point.dot(Vector3(x, y, z)) > far.dot(Vector3(x, y, z)):
							far = point
					outer[bone].append(far)
	return outer


func test_it_fills_what_is_hit() -> void:
	await _setup()
	var boss: Miniboss = _boss()
	var box: AABB = (boss.get("_skin") as MeshInstance3D).mesh.get_aabb()
	# Of the robot of the demo, whose skeleton it is.
	var old: AABB = AABB(Vector3(-1.842, -0.038, -1.653), Vector3(3.684, 2.540, 3.059))
	check(box.position.distance_to(old.position) < 0.35 and box.end.distance_to(old.end) < 0.55, "%s and %s" % [box, old])
	_teardown()


## Each plate that goes leaves its hole, and what falls is that same plate.
func test_the_plate_that_falls_is_the_one_that_is_missing() -> void:
	await _setup()
	var boss: Miniboss = _boss()
	var skin: MeshInstance3D = boss.get("_skin")
	var torn: Array[StringName] = []
	var places: Array[Transform3D] = []
	boss.shield_lost.connect(func(part: StringName, from: Transform3D) -> void:
		torn.append(part)
		places.append(from))
	check_near(skin.get_instance_shader_parameter(&"plates") as float, 3.0)
	for left: int in [2, 1, 0] as Array[int]:
		boss.is_heavy_blow = true
		boss.hit(1.0, _player.global_position)
		check_near(skin.get_instance_shader_parameter(&"plates") as float, float(left), 0.001, "%d left" % left)
	check_eq(torn, [&"miniboss_plate_low", &"miniboss_plate_r", &"miniboss_plate_l"] as Array[StringName])
	for i: int in torn.size():
		check(Wreckage.has_piece(torn[i]), torn[i])
		check(places[i].is_equal_approx(boss.wreck_transform()), "from where it was")
	_teardown()


## The weights of its rams go up while it warns, and come down with the blow. They stay still if it is going to shoot.
func test_its_rams_are_raised_before_the_slam() -> void:
	await _setup()
	var boss: Miniboss = _boss()
	var skin: MeshInstance3D = boss.get("_skin")
	var raised: Callable = func() -> float: return skin.get_instance_shader_parameter(&"hammer")
	await _attack(boss, Miniboss.Attack.SLAM)
	var last: float = 0.0
	while boss.state == Walker.State.AIMING:
		await tree.physics_frame
		if boss.state == Walker.State.AIMING:
			check(raised.call() >= last, "they only go up: %.2f" % raised.call())
			last = raised.call()
	check(last > 0.9, "up: %.2f" % last)
	await _ticks(8)
	check(raised.call() < 0.1, "and down with the blow: %.2f" % raised.call())
	await _until(func() -> bool: return boss.state == Walker.State.WALKING, 400)
	var turret: TurretAim = boss.get("_turret")
	check_near(turret.spin, 0.0, 0.001, "its gun has not turned")
	boss.begin(Miniboss.Attack.SWEEP)
	await _ticks(20)
	check_near(raised.call() as float, 0.0, 0.001, "for the sweep they stay where they are")
	var before: float = turret.spin
	await _ticks(5)
	check(turret.spin != before, "and its barrels turn")
	_teardown()


## Its flaps open, and what burns inside burns more, when it has to cool down: that is the moment.
func test_its_motor_opens_when_it_does() -> void:
	await _setup()
	var boss: Miniboss = _boss()
	var skin: MeshInstance3D = boss.get("_skin")
	var vent: Callable = func() -> float: return skin.get_instance_shader_parameter(&"vent")
	await _attack(boss, Miniboss.Attack.SLAM)
	await _until(func() -> bool: return boss.state == Walker.State.WALKING, 400)
	_strip(boss)
	await _ticks(30)
	check(vent.call() < 0.05, "closed: %.2f" % vent.call())
	await _until(func() -> bool: return not boss.is_guarding(), 1200)
	await _ticks(30)
	check(vent.call() > 0.95, "open: %.2f" % vent.call())
	await _until(func() -> bool: return boss.is_guarding(), 600)
	await _ticks(40)
	check(vent.call() < 0.05, "closed again: %.2f" % vent.call())
	_teardown()


## What is about to strike is what burns the most: its rams, or its gun.
func test_the_arm_that_strikes_is_the_one_that_warns() -> void:
	await _setup()
	var boss: Miniboss = _boss()
	var skin: MeshInstance3D = boss.get("_skin")
	await _attack(boss, Miniboss.Attack.SLAM)
	check_near(skin.get_instance_shader_parameter(&"shoots") as float, 0.0, 0.001, "its rams")
	await _until(func() -> bool: return boss.state == Walker.State.WALKING, 400)
	boss.begin(Miniboss.Attack.SWEEP)
	check_near(skin.get_instance_shader_parameter(&"shoots") as float, 1.0, 0.001, "its gun")
	_teardown()


## Its armour goes first, whole. Its hull is left where it was, with what burns inside, that goes the last.
func test_its_core_is_the_last_to_go() -> void:
	await _setup()
	var vfx: VfxDirector = _main.get_node("World/Vfx")
	var ember: MeshInstance3D = vfx.get("_ember")
	for i: int in 2:
		var boss: Miniboss = _boss()
		boss.global_position = Vector3(0, 0.02 + boss.CENTER * boss.size, -8)
		await _ticks(2)
		var before: int = vfx.wreckage.count()
		check(not ember.visible, "nothing burns yet")
		boss.hit(99999.0, _player.global_position)
		var parts: int = vfx.wreckage.count() - before
		check(parts >= 11, "%d pieces" % parts)
		await _ticks(20)
		check(ember.is_visible_in_tree(), "still burning")
		check(ember.global_position.distance_to(Vector3(0, 1.5, -8)) < 3.0, "in its hull: %s" % ember.global_position)
		if i == 0:
			await _until(func() -> bool: return not ember.visible, 240)
			check(not ember.visible, "and then it bursts")
		else:
			# A new game takes it away.
			_session.restart()
			check(not ember.visible, "nothing of the last game")
	_teardown()


func _boss(at: Vector3 = Vector3(0, 3, -12)) -> Miniboss:
	var boss: Miniboss = _session.spawn_enemy(&"miniboss", at)
	boss.set_physics_process(false)
	boss.can_fire = false
	return boss


## Far to one side, and it stays there: it would look for a better place, maybe in the way.
func _boss_aside() -> Miniboss:
	var boss: Miniboss = _boss(Vector3(18, 3, -18))
	boss.ground = null
	return boss


## All of its plates, with heavy pieces.
func _strip(boss: Miniboss) -> void:
	for i: int in 3:
		boss.is_heavy_blow = true
		boss.hit(1.0, _player.global_position)
		boss.is_heavy_blow = false


## Lets it go, on the floor, straight into that attack.
func _attack(boss: Miniboss, attack: Miniboss.Attack) -> void:
	boss.can_fire = true
	boss.set_physics_process(true)
	await _until(func() -> bool: return boss.state == Walker.State.WALKING, 240)
	boss.begin(attack)
	await _ticks(1)


func _fill_the_glove() -> void:
	for i: int in 4:
		var piece: Debris = _session.spawner.drop_at(Debris.Kind.CRATE, Vector3(-1.5 + i, 0, 2.2))
		piece.sleeping = false
	_player.intent.absorb = true
	await _until(func() -> bool: return _vortex.model.load_mass() >= 12.0, 180)
	_player.intent = PlayerIntent.new()
	check(_vortex.model.load_mass() >= 12.0, "full: %.0f" % _vortex.model.load_mass())


func _setup(level: int = Difficulty.Level.MEDIUM) -> void:
	Settings.data.difficulty = level
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("campaign_path", "user://test_miniboss_campaign.cfg")
	(_main.get_node("World/GameSession") as GameSession).record_path = RECORD_PATH
	tree.root.add_child(_main)
	while not _main.get("is_loaded"):
		await tree.process_frame
	_session = _main.get_node("World/GameSession")
	_player = _main.get_node("World/Player")
	_vortex = _main.get_node("World/Vortex")
	_main.call("start_endless")
	# What the generator of the first place does is told at the beginning: here only what this one has to say is looked at.
	((_main.get("endless") as EndlessDirector).get("_explained") as Array).append(EndlessDirector.PLACES[0]["id"])
	Arena.enter(_session)
	_session.spawner.restock()
	_clear_scrap()
	_session.set_physics_process(false)
	_session.clear_enemies()
	(_main.get_node("UI/Hud") as Hud).announce("")
	_session.is_harmless = true
	_main.set_physics_process(false)
	_player.teleport(Vector3.ZERO)
	_player.look_yaw = 0.0
	_player.intent = PlayerIntent.new()
	await _ticks(3)


func _teardown() -> void:
	_session.set_paused(false)
	_main.free()
	Settings.data.difficulty = Difficulty.Level.MEDIUM
	DirAccess.remove_absolute(RECORD_PATH)


func _clear_scrap() -> void:
	for piece: Node in _session.spawner.get_children():
		piece.free()
	_session.spawner.set_physics_process(false)


func _ticks(count: int) -> void:
	for i: int in count:
		await tree.physics_frame


func _until(done: Callable, most: int) -> void:
	for i: int in most:
		if done.call():
			return
		await tree.physics_frame

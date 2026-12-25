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
	check(third.max_health > Miniboss.BOSS_HEALTH * 1.3, "%.0f" % third.max_health)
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
			var boss: Miniboss = _boss()
			await _attack(boss, Miniboss.Attack.SLAM)
			await _until(func() -> bool: return boss.state != Walker.State.AIMING, 200)
			await _ticks(20)
			_player.intent.move = way
			await _ticks(220)
			check_near(_session.health.current, HealthModel.MAX, 0.001, "tier %d, running %s" % [tier, way])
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


func test_scrap_in_orbit_stops_the_sweep() -> void:
	for level: int in [Difficulty.Level.MEDIUM, Difficulty.Level.HARD]:
		await _setup(level)
		_session.is_harmless = false
		await _fill_the_glove()
		var held: float = _vortex.model.load_mass()
		var boss: Miniboss = _boss()
		await _attack(boss, Miniboss.Attack.SWEEP)
		await _ticks(300)
		check_near(_session.health.current, HealthModel.MAX, 0.001, "level %d" % level)
		check(_vortex.model.load_mass() < held, "it cost pieces")
		_teardown()


## Without anything in orbit, running any way it costs one hit at most.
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
	for level: int in [Difficulty.Level.EASY, Difficulty.Level.MEDIUM]:
		await _setup(level)
		var boss: Miniboss = _session.spawn_enemy(&"miniboss", Vector3(0, 8, -14))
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
	check_eq((hud.get("_banner") as Label).text, EndlessDirector.BOSS_NAME.to_upper())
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


func _boss() -> Miniboss:
	var boss: Miniboss = _session.spawn_enemy(&"miniboss", Vector3(0, 3, -12))
	boss.set_physics_process(false)
	boss.can_fire = false
	return boss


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

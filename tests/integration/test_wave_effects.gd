extends TestCase
## The special waves of the endless mode, in the game.

const RECORD_PATH: String = "user://test_wave_effects_record.cfg"

var _main: Node
var _session: GameSession
var _player: Player
var _events: WaveEvents
var _hud: Hud


func test_low_gravity_floats_the_scrap_and_slows_the_falls() -> void:
	await _setup()
	var usual: float = _gravity()
	var piece: Debris = _session.spawner.drop_at(Debris.Kind.CRATE, Vector3(5, 0, 5))
	await _ticks(30)
	var floor_y: float = piece.global_position.y
	_begin(&"low_gravity")
	check_near(_gravity(), usual * WaveEvents.LOW_GRAVITY, 0.01)
	await _ticks(30)
	check(piece.global_position.y > floor_y + 0.3, "it floats: %.2f" % (piece.global_position.y - floor_y))
	var light: float = await _fallen_in(40)
	_events.finish()
	check_near(_gravity(), usual, 0.01)
	var heavy: float = await _fallen_in(40)
	check(light < heavy * 0.6, "it falls slower: %.1f against %.1f" % [light, heavy])
	_teardown()


func test_the_blackout_halves_the_lamps_and_lights_up_the_enemies() -> void:
	await _setup()
	var drone: Drone = _session.spawn_enemy(&"drone", Vector3(0, 3, -10))
	_begin(&"blackout")
	await _ticks(int(WaveEvents.BLACKOUT_SECONDS * 60.0) + 10)
	check_near(drone.lights, WaveEvents.ENEMY_LIGHTS)
	var later: Drone = _session.spawn_enemy(&"drone", Vector3(3, 3, -10))
	check_near(later.lights, WaveEvents.ENEMY_LIGHTS, 0.001, "also the ones that come later")
	var halos: Array = [drone, later].map(func(one: Drone) -> Node3D: return one.get_node_or_null("beacon"))
	check(halos.all(func(halo: Node3D) -> bool: return halo != null and halo.visible), "a halo on each")
	_events.finish()
	check(halos.all(func(halo: Node3D) -> bool: return halo != null and not halo.visible), "gone")
	check_near(drone.lights, 1.0)
	_teardown()


## In the real room, the lamps go down little by little and only one way: nothing flickers.
func test_the_lamps_only_go_one_way() -> void:
	await _setup(Difficulty.Level.MEDIUM, false)
	var reactor: Reactor = _session.arena as Reactor
	_begin(&"blackout")
	var last: float = 0.0
	for i: int in 120:
		await tree.physics_frame
		check(reactor.blackout >= last and reactor.blackout - last < 0.05, "tick %d: %.2f" % [i, reactor.blackout])
		last = reactor.blackout
	check_near(last, 1.0)
	check(Reactor.BLACKOUT_LIGHT >= 0.45, "about half")
	_session.set_paused(true)
	check_near(reactor.blackout, 0.0, 0.001, "a pause shows it as usual")
	_session.set_paused(false)
	await _ticks(2)
	check(reactor.blackout > 0.9, "and back")
	_teardown()


func test_the_rain_warns_hurts_all_and_leaves_ammunition() -> void:
	for level: int in [Difficulty.Level.EASY, Difficulty.Level.HARD]:
		await _setup(level)
		_clear_scrap()
		var walker: Walker = _session.spawn_enemy(&"walker", Vector3(1, 1.2, -10))
		walker.set_physics_process(false)
		var before: int = Debris.active.size()
		_events.drop(Vector3(0, 0, -10))
		var zone: StrikeZone = _zones()[0]
		var seconds: float = zone.get("_seconds")
		check(seconds >= Difficulty.LEAST_DODGE, "it warns %.2f" % seconds)
		await _ticks(int(seconds * 60.0) - 4)
		check_near(walker.health, walker.max_health, 0.001, "not before")
		check_eq(Debris.active.size(), before)
		await _ticks(8)
		check(walker.health < walker.max_health, "it hurts the enemies")
		check_eq(Debris.active.size(), before + 1, "and stays there to be thrown")
		_teardown()


func test_the_rain_can_be_left_running_any_way() -> void:
	for way: Vector2 in [Vector2(0, 1), Vector2(0, -1), Vector2(-1, 0), Vector2(1, 0)]:
		await _setup(Difficulty.Level.HARD)
		_session.is_harmless = false
		_events.drop(_player.global_position)
		# A third of a second to see it, and a full glove.
		_player.speed_multiplier = 1.0
		await _ticks(20)
		_player.intent.move = way
		await _ticks(90)
		check_near(_session.health.current, HealthModel.MAX, 0.001, "running %s" % way)
		_teardown()


func test_it_rains_by_itself_while_the_wave_lasts() -> void:
	await _setup()
	var drone: Drone = _session.spawn_enemy(&"drone", Vector3(0, 3, -12))
	drone.set_physics_process(false)
	drone.health = 1e6
	_begin(&"rain")
	await _ticks(int(WaveEvents.RAIN_FIRST * 60.0) + 5)
	check_eq(_zones().size(), 1)
	_events.finish()
	check_eq(_zones().size(), 0, "nothing bursts once the wave is over")
	await _ticks(300)
	check_eq(_zones().size(), 0)
	_teardown()


func test_it_all_goes_back_to_normal() -> void:
	var usual: float = 0.0
	for how: String in ["cleared", "death", "retry", "menu", "pause"]:
		await _setup()
		usual = _gravity()
		_begin(&"low_gravity")
		check(_gravity() < usual and Enemy.fall < 1.0, how)
		match how:
			"cleared":
				_session.wave_cleared.emit(3)
			"death":
				_session.graze(1000.0, 0.0, Vector3.ZERO)
				_session.health.damage(1000.0, true)
				_session.call("_end")
			"retry":
				_session.is_endless = false
				_session.restart()
			"menu":
				_main.call("go_to_menu")
			"pause":
				_session.set_paused(true)
		check_near(_gravity(), usual, 0.01, how)
		check_near(Enemy.fall, 1.0, 0.001, how)
		if how == "pause":
			_session.set_paused(false)
			check(_gravity() < usual, "and it goes on after it")
		_teardown()


func test_a_special_wave_is_told_with_a_banner() -> void:
	await _setup()
	var banner: Label = _hud.get("_banner")
	var hint: Label = _hud.get("_hint")
	for event: StringName in WaveDirector.EVENTS:
		_begin(event)
		check_eq(banner.text, (EndlessDirector.EVENTS[event][0] as String).to_upper())
		check(not hint.text.is_empty(), "with advice")
	_teardown()


func test_a_gnat_is_weak_and_fast() -> void:
	await _setup()
	var gnat: Drone = _session.spawn_enemy(&"gnat", Vector3(0, 3, -10))
	var drone: Drone = _session.spawn_enemy(&"drone", Vector3(4, 3, -10))
	check(gnat.is_gnat and gnat.max_health < drone.max_health * 0.5, "weak")
	check(gnat.shot_damage < drone.shot_damage, "and hits less")
	_teardown()


func _setup(level: int = Difficulty.Level.MEDIUM, in_arena: bool = true) -> void:
	Settings.data.difficulty = level
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("campaign_path", "user://test_wave_effects_campaign.cfg")
	(_main.get_node("World/GameSession") as GameSession).record_path = RECORD_PATH
	tree.root.add_child(_main)
	while not _main.get("is_loaded"):
		await tree.process_frame
	_session = _main.get_node("World/GameSession")
	_player = _main.get_node("World/Player")
	_hud = _main.get_node("UI/Hud")
	_events = (_main.get("endless") as EndlessDirector).events
	_main.call("start_endless")
	if in_arena:
		Arena.enter(_session)
		_session.spawner.restock()
	# Only what each test asks for.
	_session.set_physics_process(false)
	_session.clear_enemies()
	_session.is_harmless = true
	_main.set_physics_process(false)
	_player.teleport(Vector3.ZERO)
	_player.look_yaw = 0.0
	_player.intent = PlayerIntent.new()
	await _ticks(3)


func _teardown() -> void:
	_events.finish(true)
	_session.set_paused(false)
	_main.free()
	Settings.data.difficulty = Difficulty.Level.MEDIUM
	DirAccess.remove_absolute(RECORD_PATH)


## As if the director had got to such a wave.
func _begin(event: StringName) -> void:
	_session.director.event = event
	_session.wave_started.emit(_session.director.wave)


func _gravity() -> float:
	return PhysicsServer3D.area_get_param(_player.get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY)


## How far a walker that comes down has gone in so many ticks.
func _fallen_in(ticks: int) -> float:
	var walker: Walker = _session.spawn_enemy(&"walker", Vector3(10, 20, -10))
	await _ticks(ticks)
	var far: float = 20.0 - walker.global_position.y
	walker.queue_free()
	_session.enemies.erase(walker)
	return far


func _clear_scrap() -> void:
	for piece: Node in _session.spawner.get_children():
		piece.free()
	_session.spawner.set_physics_process(false)


func _zones() -> Array[StrikeZone]:
	var active: Array[StrikeZone] = []
	for child: Node in _session.get_children():
		if child is StrikeZone and (child as StrikeZone).is_active():
			active.append(child as StrikeZone)
	return active


func _ticks(count: int) -> void:
	for i: int in count:
		await tree.physics_frame

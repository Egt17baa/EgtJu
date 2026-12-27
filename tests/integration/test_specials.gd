extends TestCase
## The three enemies of the endless mode that ask for another way of playing.

const RECORD_PATH: String = "user://test_specials_record.cfg"

var _main: Node
var _session: GameSession
var _player: Player
var _vortex: Vortex
var _settings: SettingsData


func test_the_dome_stops_what_comes_from_the_front_of_those_that_it_covers() -> void:
	await _setup()
	var escort: Escort = await _escort_with_two(Vector3(0, 0, -12))
	var covered: Enemy = escort.covered()[1]
	check_eq(escort.covered().size(), Escort.MOST_COVERED + 1, "itself and two more")
	check(escort.is_up(), "up")
	var deflected: Array[Enemy] = []
	for one: Enemy in [escort, covered] as Array[Enemy]:
		one.deflected.connect(func(enemy: Enemy, _at: Vector3) -> void: deflected.append(enemy))
		var health: float = one.health
		one.hit(20.0, one.global_position + escort.front() * 4.0)
		check_near(one.health, health, 0.001, "from the front, nothing")
		one.hit(20.0, one.global_position + escort.front().rotated(Vector3.UP, PI / 2.0) * 4.0)
		check(one.health < health, "from the side, it hurts")
		health = one.health
		one.hit(5.0, one.global_position - escort.front() * 4.0)
		check(one.health < health, "and from behind")
	check_eq(deflected, [escort, covered] as Array[Enemy], "it is seen to bounce")
	_teardown()


func test_a_heavy_piece_breaks_the_dome_for_a_while() -> void:
	await _setup()
	var escort: Escort = await _escort_with_two(Vector3(0, 0, -12))
	var health: float = escort.health
	var from: Vector3 = escort.global_position + escort.front() * 4.0
	escort.is_heavy_blow = true
	escort.hit(30.0, from)
	check_near(escort.health, health, 0.001, "it takes this one")
	check(not escort.is_up(), "and breaks")
	escort.is_heavy_blow = false
	escort.hit(10.0, from)
	check(escort.health < health, "open")
	await _ticks(int(Escort.BROKEN_SECONDS * 60.0) + 30)
	check(escort.is_up(), "it comes back")
	_teardown()


func test_the_pieces_say_if_they_are_heavy() -> void:
	await _setup()
	var escort: Escort = await _escort_with_two(Vector3(0, 0, -12))
	for kind: Debris.Kind in [Debris.Kind.CRATE, Debris.Kind.CAR] as Array[Debris.Kind]:
		var piece: Debris = Debris.create(kind)
		_main.get_node("World").add_child(piece)
		piece.global_position = escort.global_position + escort.front() * 3.0
		piece.damage = 20.0
		_session.call("_on_impacted", piece, escort, escort.global_position)
		check_eq(escort.is_up(), kind == Debris.Kind.CRATE, "kind %d" % kind)
	_teardown()


func test_alone_it_has_no_dome_and_it_walks_behind_the_others() -> void:
	await _setup()
	var escort: Escort = _session.spawn_enemy(&"escort", Vector3(0, 3, -12))
	await _ticks(120)
	check(not escort.is_up(), "nobody to cover")
	var health: float = escort.health
	escort.hit(10.0, escort.global_position + escort.front() * 4.0)
	check(escort.health < health, "so it can be hit")
	var ally: Drone = _session.spawn_enemy(&"drone", Vector3(0, 3, -4))
	ally.set_physics_process(false)
	var other: Walker = _session.spawn_enemy(&"walker", Vector3(2, 3, -4))
	other.set_physics_process(false)
	await _ticks(600)
	var away: float = escort.global_position.distance_to(_player.global_position)
	check(away > other.global_position.distance_to(_player.global_position), "behind: %.1f" % away)
	_teardown()


func test_its_cover_is_two_at_most_and_the_dome_turns_slowly() -> void:
	await _setup()
	var escort: Escort = await _escort_with_two(Vector3(0, 0, -12))
	var third: Drone = _session.spawn_enemy(&"drone", Vector3(1, 2, -12))
	third.set_physics_process(false)
	await _ticks(30)
	check_eq(escort.covered().size(), 3)
	var before: Vector3 = escort.front()
	_player.global_position = escort.global_position + before.rotated(Vector3.UP, PI) * 10.0
	await _ticks(30)
	check(before.angle_to(escort.front()) <= Escort.DOME_TURN * 0.6, "it cannot keep up")
	_teardown()


func test_it_hardly_attacks() -> void:
	await _setup()
	_session.is_harmless = true
	var escort: Escort = await _escort_with_two(Vector3(0, 0, -12))
	var shots: Array[int] = [0]
	var warnings: Array[float] = []
	escort.fired.connect(func(_from: Vector3, _way: Vector3) -> void: shots[0] += 1)
	escort.charging_started.connect(func(_enemy: Enemy, seconds: float) -> void: warnings.append(seconds))
	await _ticks(60 * 20)
	check(shots[0] >= 1 and shots[0] <= 3, "shots in 20 s: %d" % shots[0])
	check(warnings.all(func(seconds: float) -> bool: return seconds >= Difficulty.LEAST_WARNING), "it warns")
	_teardown()


func test_its_health_and_damage_come_from_the_level() -> void:
	for level: int in [Difficulty.Level.EASY, Difficulty.Level.HARD] as Array[int]:
		await _setup(level)
		var escort: Escort = _session.spawn_enemy(&"escort", Vector3(0, 3, -12))
		check_near(escort.max_health, Escort.ESCORT_HEALTH * Difficulty.HEALTH[level])
		_teardown()


## In the glove, the aim turns to whom it can hurt.
func test_the_aim_prefers_whom_the_dome_does_not_cover() -> void:
	await _setup()
	var escort: Escort = await _escort_with_two(Vector3(0, 0, -12))
	var free: Drone = _session.spawn_enemy(&"drone", Vector3(-9, 2, -12))
	free.set_physics_process(false)
	await _ticks(30)
	var assist: Assist = _main.get("_assist")
	var covered: Enemy = escort.covered()[1]
	check(assist.call("_worth", free) > assist.call("_worth", covered), "the free one is worth more")
	_teardown()


## The first of each kind in a run tells how to beat it.
func test_the_first_of_each_kind_is_told() -> void:
	await _setup()
	_session.is_endless = true
	var hud: Hud = _main.get_node("UI/Hud")
	hud.announce("")
	_session.is_waiting = true
	var banner: Label = hud.get("_banner")
	_session.spawn_enemy(&"hunter")
	await _ticks(2)
	check_eq(banner.text, "CAZADOR")
	_session.spawn_enemy(&"sniper")
	await _ticks(2)
	check_eq(banner.text, "CAZADOR", "one after the other")
	await _until(func() -> bool: return banner.text == "TIRADOR", 600)
	check_eq(banner.text, "TIRADOR")
	hud.announce("")
	_session.spawn_enemy(&"hunter")
	await _ticks(2)
	check_eq(banner.text, "", "only the first one")
	_teardown()


# ---- The hunter

func test_the_hunter_marks_a_line_that_does_not_move_and_charges_along_it() -> void:
	await _setup()
	var hunter: Hunter = await _aiming_hunter(Vector3(0, 0, 0), Vector3(0, 0, -12))
	var told: float = hunter.get("_shot_in")
	check(told >= Difficulty.LEAST_ESCAPE, "it warns %.2f s" % told)
	var end: Vector3 = hunter.charge_end()
	check(end.z > 4.0, "through where the player is, and beyond: %s" % end)
	_player.teleport(Vector3(6, 0, 0))
	await _ticks(20)
	check(hunter.charge_end().distance_to(end) < 0.1, "it does not follow")
	await _until(func() -> bool: return hunter.state == Hunter.State.STALKING, 200)
	check_near(_session.health.current, HealthModel.MAX, 0.001, "who steps aside is not touched")
	check(absf(hunter.global_position.x) < 0.5 and hunter.global_position.z > 3.0, "it went by")
	_teardown()


func test_whoever_stands_still_is_run_into() -> void:
	for level: int in [Difficulty.Level.MEDIUM, Difficulty.Level.HARD] as Array[int]:
		await _setup(level)
		var hunter: Hunter = await _aiming_hunter(Vector3(0, 0, 0), Vector3(0, 0, -12))
		check(hunter.is_charging(), "red")
		await _until(func() -> bool: return _session.health.current < HealthModel.MAX, 200)
		check_near(_session.health.current, HealthModel.MAX - Hunter.DAMAGE * Difficulty.DAMAGE[level], 0.01)
		_teardown()


## With a full glove, in Difícil: whichever way they were running when the line appeared, a
## third of a second to see it and one finger to turn aside are enough.
func test_the_charge_can_be_left_running_any_way() -> void:
	for way: Vector2 in [Vector2(0, 1), Vector2(0, -1), Vector2(-1, 0), Vector2(1, 0)] as Array[Vector2]:
		await _setup(Difficulty.Level.HARD)
		_take_the_controls()
		var hunter: Hunter = await _aiming_hunter(Vector3(0, 0, 0), Vector3(0, 0, -12))
		# The player looks at it: up is towards it.
		_player.intent.move = way
		await _ticks(20)
		_player.intent.move = Vector2(-1, 0) if way.x == 0.0 else way
		await _until(func() -> bool: return hunter.state in [Hunter.State.STALKING, Hunter.State.STUNNED], 200)
		check_near(_session.health.current, HealthModel.MAX, 0.001, "running %s" % way)
		_teardown()


func test_a_charge_that_meets_a_wall_leaves_it_stunned_and_weak() -> void:
	await _setup()
	var hunter: Hunter = await _aiming_hunter(Vector3(0, 0, -25), Vector3(0, 0, -12))
	_player.teleport(Vector3(8, 0, -25))
	await _until(func() -> bool: return hunter.state == Hunter.State.STUNNED, 200)
	check_eq(hunter.state, Hunter.State.STUNNED)
	var health: float = hunter.health
	hunter.hit(10.0, hunter.global_position + Vector3(0, 0, 5))
	check_near(hunter.health, health - 10.0 * Hunter.STUN_FACTOR)
	check_eq(hunter.state, Hunter.State.STUNNED, "it does not wake up")
	await _ticks(int(Hunter.STUN_SECONDS * 60.0) + 10)
	check(hunter.state != Hunter.State.STUNNED, "until it does")
	health = hunter.health
	hunter.hit(5.0, hunter.global_position + Vector3(0, 0, 5))
	check_near(hunter.health, health - 5.0, 0.001, "and it is as before")
	_teardown()


func test_a_hard_hit_stops_it_before_the_charge_and_not_after() -> void:
	await _setup()
	var hunter: Hunter = await _aiming_hunter(Vector3(0, 0, 0), Vector3(0, 0, -12))
	hunter.hit(Hunter.STAGGER_DAMAGE, _player.global_position)
	check(not hunter.is_charging() and hunter.state == Hunter.State.STALKING, "stopped")
	_teardown()
	await _setup()
	hunter = await _aiming_hunter(Vector3(0, 0, 0), Vector3(0, 0, -12))
	await _until(func() -> bool: return hunter.state == Hunter.State.CHARGING, 200)
	hunter.hit(Hunter.STAGGER_DAMAGE, _player.global_position)
	check_eq(hunter.state, Hunter.State.CHARGING)
	_teardown()


func test_the_hunter_comes_down_and_charges_on_its_own() -> void:
	await _setup()
	_session.is_harmless = true
	var hunter: Hunter = _session.spawn_enemy(&"hunter", Vector3(0, 10, -15))
	await _until(func() -> bool: return hunter.state == Hunter.State.CHARGING, 900)
	check_eq(hunter.state, Hunter.State.CHARGING)
	_teardown()


# ---- The sniper

func test_the_sniper_keeps_far_and_high_and_changes_place_after_its_shot() -> void:
	await _setup()
	_session.is_harmless = true
	var sniper: Sniper = _session.spawn_enemy(&"sniper", Vector3(0, 10, -15))
	await _until(func() -> bool: return sniper.state == Sniper.State.AIMING, 900)
	check(sniper.global_position.y > 5.0, "high: %.1f" % sniper.global_position.y)
	check(sniper.global_position.distance_to(_player.global_position) > 12.0, "far")
	var from: Vector3 = sniper.post()
	await _until(func() -> bool: return not _session.projectiles.is_empty(), 400)
	check(sniper.post().distance_to(from) >= Sniper.MOVE_AWAY - 0.5, "somewhere else: %s %s" % [from, sniper.post()])
	_teardown()


func test_its_warning_is_long_and_its_shot_strong() -> void:
	for level: int in [Difficulty.Level.MEDIUM, Difficulty.Level.HARD] as Array[int]:
		await _setup(level)
		var sniper: Sniper = await _aiming_sniper()
		var told: float = sniper.get("_shot_in")
		check_near(told, Sniper.WARNING_SECONDS * Difficulty.WARNING[level], 0.05)
		await _until(func() -> bool: return _session.health.current < HealthModel.MAX, 400)
		check_near(_session.health.current, HealthModel.MAX - Sniper.DAMAGE * Difficulty.DAMAGE[level], 0.01)
		_teardown()


func test_a_piece_in_orbit_stops_its_shot() -> void:
	await _setup()
	_main.set_physics_process(false)
	var piece: Debris = Debris.create(Debris.Kind.CRATE)
	_main.get_node("World").add_child(piece)
	piece.global_position = _player.vortex_center() + Vector3(0, 0, 2.2)
	_player.intent.absorb = true
	await _until(func() -> bool: return piece.state == Debris.State.ORBITING, 120)
	_player.intent = PlayerIntent.new()
	check_eq(piece.state, Debris.State.ORBITING)
	await _aiming_sniper()
	var held: float = _vortex.model.load_mass()
	await _until(func() -> bool: return not _session.projectiles.is_empty(), 400)
	await _ticks(120)
	check_near(_session.health.current, HealthModel.MAX)
	check(_vortex.model.load_mass() < held, "it cost a piece")
	_teardown()


func test_who_runs_any_way_is_missed() -> void:
	for way: Vector2 in [Vector2(0, 1), Vector2(0, -1), Vector2(-1, 0), Vector2(1, 0)] as Array[Vector2]:
		await _setup(Difficulty.Level.HARD)
		_take_the_controls()
		await _aiming_sniper()
		_player.intent.move = way
		await _until(func() -> bool: return not _session.projectiles.is_empty(), 400)
		await _ticks(100)
		check_near(_session.health.current, HealthModel.MAX, 0.001, "running %s" % way)
		_teardown()


func test_a_hit_stops_its_aim() -> void:
	await _setup()
	var sniper: Sniper = await _aiming_sniper()
	sniper.hit(Sniper.STAGGER_DAMAGE, _player.global_position)
	check(not sniper.is_charging() and sniper.state != Sniper.State.AIMING, "stopped")
	_teardown()


## As the level says: one at a time in Fácil, and never more than it lets in the rest.
func test_the_level_says_how_many_of_them_aim_at_once() -> void:
	for level: int in [Difficulty.Level.EASY, Difficulty.Level.MEDIUM] as Array[int]:
		await _setup(level)
		_session.is_harmless = true
		for x: float in [-12.0, 0.0, 12.0] as Array[float]:
			_session.spawn_enemy(&"hunter", Vector3(x, 1, -12))
		var sniper: Sniper = _session.spawn_enemy(&"sniper", Vector3(0, 8, -18))
		var most: int = 0
		var charges: int = 0
		var told: Array[float] = []
		for enemy: Enemy in _session.enemies:
			enemy.charging_started.connect(func(_one: Enemy, seconds: float) -> void: told.append(seconds))
		for i: int in 60 * 25:
			await tree.physics_frame
			var now: int = 0
			for one: Enemy in _session.enemies:
				if one.is_charging() and (one is not Hunter or (one as Hunter).state == Hunter.State.AIMING):
					now += 1
			most = maxi(most, now)
		check(sniper != null and told.size() >= 4, "they do attack: %d" % told.size())
		check(most <= Difficulty.AIMING[level], "at most %d, saw %d" % [Difficulty.AIMING[level], most])
		check(told.all(func(seconds: float) -> bool: return seconds >= Difficulty.LEAST_WARNING), "all warn")
		_teardown()


## The bot, which measures the endless mode, does what a person sees to do.
func test_the_bot_steps_off_the_line_of_a_charge() -> void:
	await _setup(Difficulty.Level.MEDIUM)
	var hunter: Hunter = await _aiming_hunter(Vector3(0, 0, 8), Vector3(0, 0, -6))
	var bot: BotInput = BotInput.new()
	bot.player = _player
	bot.vortex = _vortex
	bot.session = _session
	check(hunter.threatens(_player.global_position), "the player is on its line")
	var move: Vector2 = bot.poll(1.0 / 60.0).move
	check(absf(move.x) > 0.9 and absf(move.y) < 0.4, "it goes aside: %s" % move)
	bot.free()
	_teardown()


func test_the_bot_leaves_for_later_what_a_dome_covers() -> void:
	await _setup()
	var escort: Escort = await _escort_with_two(Vector3(0, 0, -12))
	_player.teleport(Vector3(0, 0, 4))
	var alone: Drone = _session.spawn_enemy(&"drone", Vector3(14, 2, -18))
	await _ticks(60)
	var bot: BotInput = BotInput.new()
	bot.player = _player
	bot.vortex = _vortex
	bot.session = _session
	var covered: Enemy = escort.covered()[1]
	check(Escort.cover_of(_session.enemies, covered, _player.global_position) == escort, "covered")
	check(bot.choose([covered.aim_node(), alone.aim_node()] as Array[Node3D]) == alone.aim_node(),
			"the open one, though further")
	check(bot.choose([covered.aim_node()] as Array[Node3D]) == covered.aim_node(), "or what there is")
	bot.free()
	_teardown()


func test_an_arrow_shows_each_of_them_behind_the_player() -> void:
	for kind: StringName in [&"escort", &"hunter", &"sniper"] as Array[StringName]:
		await _setup()
		_player.teleport(Vector3(0, 0, 4))
		_player.look_yaw = 0.0
		var enemy: Enemy = _session.spawn_enemy(kind, Vector3(1, 3, 14))
		enemy.can_fire = false
		enemy.set_physics_process(false)
		await _ticks(3)
		await tree.process_frame
		var hud: Hud = _main.get_node("UI/Hud")
		var camera: Camera3D = tree.root.get_camera_3d()
		check(enemy in _session.enemies, "%s is among those that get an arrow" % kind)
		check(not hud.call("_is_seen", camera, enemy.global_position), "%s is out of sight" % kind)
		check((hud.call("_radar_direction", enemy.global_position) as Vector2).y > 0.7,
				"the arrow of %s points back" % kind)
		_teardown()


## With one hand the view turns by itself to whatever there is to fight.
func test_the_view_of_one_hand_turns_to_each_of_them() -> void:
	for kind: StringName in [&"escort", &"hunter", &"sniper"] as Array[StringName]:
		await _setup(Difficulty.Level.MEDIUM, SettingsData.Hands.LEFT)
		_player.teleport(Vector3(0, 0, 4))
		_player.look_yaw = PI
		var enemy: Enemy = _session.spawn_enemy(kind, Vector3(0, 3, -12))
		enemy.can_fire = false
		enemy.set_physics_process(false)
		await _ticks(240)
		var off: float = absf(angle_difference(_player.look_yaw,
				Assist.angles_to(_player.global_position, enemy.global_position).x))
		check(off < deg_to_rad(8.0), "%s: %.0f degrees off" % [kind, rad_to_deg(off)])
		_teardown()


func test_a_sniper_never_takes_a_post_against_the_core() -> void:
	await _setup()
	_player.teleport(Vector3(0, 0, 4))
	var sniper: Sniper = _session.spawn_enemy(&"sniper", Vector3(10, 7, -6))
	check(not sniper.hides_in_the_glare(Vector3(0, 7, -12)), "where nothing shines, it can go anywhere")
	sniper.glare = Reactor.CORE_POSITION
	check(sniper.hides_in_the_glare(Vector3(0, 7, -12)), "right below the core")
	for i: int in 40:
		sniper.call("_choose_post")
		check(not sniper.hides_in_the_glare(sniper.post()), "post %s" % sniper.post())
		var far: float = Vector2(sniper.post().x, sniper.post().z - 4.0).length()
		check(far < 19.0, "near enough to be seen: %.0f" % far)
	_teardown()


## A piece that the dome stops lights it up where it met it; a heavy one takes it apart,
## which is seen for a moment although it no longer stops anything.
func test_the_dome_shows_where_it_is_struck_and_how_it_breaks() -> void:
	await _setup()
	var escort: Escort = await _escort_with_two(Vector3(0, 0, -12))
	var at: Vector3 = escort.global_position + escort.front() * 2.3
	escort.hit(30.0, escort.global_position + escort.front() * 4.0, at)
	await _ticks(3)
	var domes: Array = escort.get("_domes")
	var lit: Array = domes.filter(func(dome: MeshInstance3D) -> bool:
		var hit: Variant = dome.get_instance_shader_parameter(&"hit")
		return hit != null and (hit as Vector4).w > 0.5)
	check_eq(lit.size(), 1, "one lights up")
	var where: Vector4 = (lit[0] as MeshInstance3D).get_instance_shader_parameter(&"hit")
	check(where.z < -0.9, "ahead, where the piece was: %s" % where)
	escort.stop_piece(true, at)
	await _ticks(5)
	check(not escort.is_up() and (domes[0] as MeshInstance3D).visible, "coming apart")
	await _ticks(40)
	check(not (domes[0] as MeshInstance3D).visible, "gone")
	_teardown()


## What flies off one of them keeps its color.
func test_its_pieces_are_painted_as_it_was() -> void:
	await _setup()
	for kind: StringName in [&"escort", &"hunter", &"sniper"] as Array[StringName]:
		var enemy: Enemy = _session.spawn_enemy(kind, Vector3(0, 3, -10))
		for part: StringName in enemy.wreck_parts():
			check(part.begins_with(kind + "_") and Wreckage.PIECES.find_item_by_name(part) >= 0, part)
		var arrays: Array = Wreckage.PIECES.get_item_mesh(Wreckage.PIECES.find_item_by_name(kind + "_shield_l")).surface_get_arrays(0)
		var marked: int = 0
		for color: Color in arrays[Mesh.ARRAY_COLOR] as PackedColorArray:
			marked += int(color.g > 0.5)
		check(marked > 0, "%s has panels" % kind)
		enemy.queue_free()
	_teardown()


## Nothing moves the player but the test, at the pace of a full glove.
func _take_the_controls() -> void:
	_main.set_physics_process(false)
	_vortex.set_physics_process(false)
	_player.speed_multiplier = 1.0 - VortexModel.FULL_LOAD_SLOWDOWN
	_player.intent = PlayerIntent.new()


## A hunter at a point, that has just marked its line to the player, who is at another.
func _aiming_hunter(to: Vector3, at: Vector3) -> Hunter:
	_player.teleport(to)
	_player.look_yaw = Assist.angles_to(to, at).x
	var hunter: Hunter = _session.spawn_enemy(&"hunter", at + Vector3.UP * 0.7)
	await _until(func() -> bool: return hunter.state == Hunter.State.STALKING, 200)
	hunter.global_position = at + Vector3.UP * Hunter.CENTER
	hunter.set("_cool", 0.0)
	await _until(func() -> bool: return hunter.state == Hunter.State.AIMING, 10)
	return hunter


## A sniper on its post, 25 m from the player, that has just begun to aim.
func _aiming_sniper() -> Sniper:
	_player.teleport(Vector3(0, 0, 8))
	_player.look_yaw = 0.0
	var at: Vector3 = Vector3(13, Sniper.FLY_HEIGHT, -5)
	var sniper: Sniper = _session.spawn_enemy(&"sniper", at)
	sniper.set("_post", at)
	sniper.set("_state_time", 0.0)
	await _until(func() -> bool: return sniper.state == Sniper.State.AIMING, 400)
	return sniper


## An escort and two drones that stay where they are, in front of it.
func _escort_with_two(at: Vector3) -> Escort:
	var escort: Escort = _session.spawn_enemy(&"escort", at + Vector3.UP * 3.0)
	for side: float in [-2.0, 2.0] as Array[float]:
		var ally: Drone = _session.spawn_enemy(&"drone", at + Vector3(side, 2.0, 2.0))
		ally.set_physics_process(false)
	await _ticks(90)
	escort.set("_walk_time", 0.0)
	return escort


func _setup(level: int = Difficulty.Level.MEDIUM, hands: int = SettingsData.Hands.BOTH) -> void:
	_settings = Settings.data
	Settings.data = SettingsData.new()
	Settings.data.difficulty = level
	Settings.data.hands_asked = true
	Settings.data.hands = hands
	DirAccess.remove_absolute(RECORD_PATH)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("campaign_path", "user://test_specials_campaign.cfg")
	_session = _main.get_node("World/GameSession")
	_player = _main.get_node("World/Player")
	_vortex = _main.get_node("World/Vortex")
	_session.record_path = RECORD_PATH
	tree.root.add_child(_main)
	await _until(func() -> bool: return _main.get("is_loaded"), 60)
	_main.call("start_endless")
	# Without waves of its own.
	_session.is_endless = false
	Arena.enter(_session)
	await _ticks(3)
	_session.spawner.restock()
	_session.restart()
	# Nothing that was left lying around.
	_session.difficulty = Difficulty.new(level)
	await _ticks(3)


func _teardown() -> void:
	tree.paused = false
	Engine.time_scale = 1.0
	_main.free()
	Settings.data = _settings
	Settings.apply()
	Settings.set_process(false)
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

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
	# Its first attack may come from where it lands; this is about all the others.
	walker.set("_has_shot", true)
	walker.vortex = null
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
	check_eq(lost, [&"sentinel_shield_l"] as Array[StringName])
	_teardown()


## Its cannon lights up from its breech to its end while it warns, and goes dark if it is stopped.
func test_the_cannon_of_a_walker_tells_when_it_shoots() -> void:
	await _setup()
	_session.is_harmless = true
	var walker: Walker = _session.spawn_enemy(&"walker", Vector3(0, 3, 6))
	var skin: MeshInstance3D = walker.get("_skin")
	await _until(func() -> bool: return walker.state == Walker.State.AIMING, 900)
	var last: float = 0.0
	var most: float = 0.0
	while walker.state == Walker.State.AIMING:
		await tree.physics_frame
		var charge: float = skin.get_instance_shader_parameter(&"charge")
		check(charge >= last or walker.state != Walker.State.AIMING, "it only grows, %.2f after %.2f" % [charge, last])
		last = charge
		most = maxf(most, charge)
	check(most > 0.95, "all of it, %.2f" % most)
	await _until(func() -> bool: return walker.state == Walker.State.WALKING, 300)
	check_near(skin.get_instance_shader_parameter(&"charge") as float, 0.0, 0.001, "dark after the burst")
	await _until(func() -> bool: return walker.state == Walker.State.AIMING, 900)
	await _ticks(20)
	walker.hit(26.0, _player.global_position)
	check_near(skin.get_instance_shader_parameter(&"charge") as float, 0.0, 0.001, "and if a hit stops it")
	_teardown()


## The robots that share its skeleton keep their own look, and each one breaks into what it is made of.
func test_each_robot_that_walks_has_its_own_body_and_pieces() -> void:
	await _setup()
	var starts: Dictionary[StringName, String] = {&"walker": "sentinel_", &"escort": "escort_", &"miniboss": "miniboss_"}
	var meshes: Array[Mesh] = []
	for kind: StringName in starts:
		var robot: Walker = _session.spawn_enemy(kind, Vector3(0, 6, 6))
		var skin: MeshInstance3D = robot.get("_skin")
		check(skin.mesh not in meshes, "%s: its own mesh" % kind)
		meshes.append(skin.mesh)
		# The plates that the miniboss still has break off with the rest.
		var plates: Array[String] = []
		if robot is Miniboss:
			plates = ["plate_l", "plate_r", "plate_low"]
		check_eq(robot.wreck_parts().size(), 9 + plates.size(), "%s: all of its parts" % kind)
		for part: StringName in robot.wreck_parts():
			check(Wreckage.has_piece(part), "%s: there is a piece %s" % [kind, part])
			check(String(part).trim_prefix(starts[kind]) in ["body", "arm_l", "arm_r", "leg_l", "leg_r", "cannon", "tank", "shield_l", "shield_r"] + plates,
					"%s: %s is one of its own" % [kind, part])
	_teardown()


## The game counts on where its parts are: see Walker.
func test_the_sentinel_fits_the_robot_that_moves_it() -> void:
	var box: AABB = Walker.MESH.get_aabb()
	# Of the robot of the demo, whose skeleton it is.
	var old: AABB = AABB(Vector3(-1.842, -0.038, -1.653), Vector3(3.684, 2.540, 3.059))
	check(box.position.distance_to(old.position) < 0.35 and box.end.distance_to(old.end) < 0.35, "as large: %s and %s" % [box, old])
	check_eq(Walker.MESH.get_surface_count(), 1, "one draw")
	var triangles: float = Walker.MESH.surface_get_array_index_len(0) / 3.0
	check(triangles > 8000.0 and triangles < 28000.0, "%d triangles" % triangles)
	check(Walker.SHADOW.surface_get_array_index_len(0) / 3.0 < 2500.0, "a simple shadow")


## Its small detail is in textures, so that what is far does not have to draw it.
func test_the_detail_of_the_sentinel_is_in_its_textures() -> void:
	var material: ShaderMaterial = Walker.MESH.surface_get_material(0)
	for title: StringName in [&"albedo_map", &"orm_map", &"normal_map"] as Array[StringName]:
		var map: Texture2D = material.get_shader_parameter(title)
		check(map != null, "it has its %s" % title)
		if map != null:
			check(map.get_width() <= 1024 and map.get_height() <= 1024, "%s: %s" % [title, map.get_size()])
	var arrays: Array = Walker.MESH.surface_get_arrays(0)
	check(arrays[Mesh.ARRAY_TANGENT] != null, "its relief can be drawn")
	# How far it is simplified is in what the engine keeps of it.
	var lods: Array = RenderingServer.mesh_get_surface(Walker.MESH.get_rid(), 0).get("lods", [])
	check(lods.size() >= 3, "%d simpler ones" % lods.size())


## The same paint and the same metal that it wore: what it is made of is still seen when it breaks. And where one was torn
## from the rest, there is something that glows.
func test_the_pieces_of_the_sentinel_are_of_what_it_was_made() -> void:
	var worn: ShaderMaterial = Walker.MESH.surface_get_material(0)
	var total: float = 0.0
	for part: StringName in [&"body", &"arm_l", &"arm_r", &"leg_l", &"leg_r", &"cannon", &"tank", &"shield_l", &"shield_r"] as Array[StringName]:
		if not Wreckage.has_piece(StringName("sentinel_" + part)):
			check(false, "there is a piece %s" % part)
			continue
		var mesh: Mesh = Wreckage.mesh_of(StringName("sentinel_" + part))
		var material: ShaderMaterial = mesh.surface_get_material(0)
		check(material != null, "%s: a material of its own" % part)
		if material == null:
			continue
		for title: StringName in [&"albedo_map", &"orm_map", &"normal_map"] as Array[StringName]:
			check_eq(material.get_shader_parameter(title), worn.get_shader_parameter(title), "%s: the %s that it wore" % [part, title])
		var torn: int = 0
		for lamp: Vector2 in mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2] as PackedVector2Array:
			torn += int(lamp.x > 0.5 and lamp.y > 9.0)
		check(torn > 8, "%s: its torn edge, %d points" % [part, torn])
		total += mesh.surface_get_array_index_len(0) / 3.0
	check(total < 14500.0, "no more than it had: %d triangles" % total)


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
	var pieces: int = wreckage.count()
	await _until(func() -> bool: return wreckage.moving() == 0, int((Wreckage.SECONDS + 1.0) * 60.0))
	check_eq(wreckage.moving(), 0, "no body is left")
	check_eq(wreckage.count(), pieces, "but every piece is still there")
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
	check_near(boss.health, Guardian.HEALTH - 100.0 * Guardian.ARMOR[0], 0.01, "the armor takes most of it")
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


## What is seen, and not only what is meant: the body, the ball at the muzzle and the
## circle on the floor.
func test_every_warning_is_really_red() -> void:
	await _setup()
	_session.is_harmless = true
	for kind: StringName in [&"walker", &"drone", &"guardian"] as Array[StringName]:
		var enemy: Enemy = _session.spawn_enemy(kind, Vector3(0, 3, 6))
		await _until(func() -> bool: return enemy.is_charging(), 900)
		await _ticks(20)
		check(enemy.is_charging(), "%s warns" % kind)
		check_near(_shown(enemy.get("_skin"), &"alert"), 1.0, 0.001, "%s is red" % kind)
		var glares: Array[MeshInstance3D] = enemy.get("_glares")
		if enemy is Guardian:
			# Not every one of its attacks comes from the cannons.
			enemy.call("_stop_charging")
			enemy.sees_player = true
			enemy.call("_begin", Guardian.Attack.VOLLEY)
			await _ticks(3)
		check(not glares.is_empty() and glares[0].is_visible_in_tree(), "%s: a light at its muzzle" % kind)
		var light: Color = ((glares[0].mesh as SphereMesh).material as StandardMaterial3D).emission
		check(light.r > 0.9 and light.g < 0.1 and light.b < 0.1, "a red one: %s" % light)
		_session.clear_enemies()
		await _ticks(2)
	_session.aim_strike(Vector3(2, 0, 0), 2.0, 1.0, 5.0)
	await _ticks(30)
	if _circles().is_empty():
		check(false, "the circle is gone too soon")
		_teardown()
		return
	var circle: MeshInstance3D = _circles()[0].get("_visual")
	check(circle.is_visible_in_tree(), "the circle too")
	check_near(_shown(circle, &"progress"), 0.5, 0.05, "and it fills up")
	_teardown()


func test_nobody_shoots_blind() -> void:
	await _setup()
	_session.is_harmless = true
	var enemies: Array[Enemy] = [_session.spawn_enemy(&"walker", Vector3(0, 1.2, 8)),
			_session.spawn_enemy(&"drone", Vector3(3, 3, 8))]
	var shots: Array[Enemy] = []
	for enemy: Enemy in enemies:
		enemy.charging_started.connect(func(who: Enemy, _seconds: float) -> void: shots.append(who))
	for i: int in 400:
		for enemy: Enemy in enemies:
			enemy.sees_player = false
			enemy.set("_sight_time", 1.0)
		await tree.physics_frame
	check(shots.is_empty(), "not without seeing the player")
	for enemy: Enemy in enemies:
		enemy.set("_sight_time", 0.0)
	await _ticks(400)
	check(enemies[0] in shots and enemies[1] in shots, "as soon as they do, they aim")
	_teardown()


func test_moving_at_the_end_of_the_warning_dodges_the_first_shot() -> void:
	await _setup()
	_session.is_harmless = true
	# It does not guess: this is only about what it aims at.
	var walker: Walker = _session.spawn_enemy(&"walker", Vector3(0, 1.2, 10), Enemy.GENTLE_WARNING)
	await _until(func() -> bool: return walker.is_charging(), 900)
	await _ticks(roundi((Walker.WARNING_SECONDS * walker.warning - Walker.LOCK_SECONDS) * 60.0) + 3)
	check(walker.is_charging() and _session.projectiles.is_empty(), "about to shoot")
	var before: Vector3 = _player.vortex_center()
	_player.global_position += Vector3(4, 0, 0)
	await _until(func() -> bool: return not _session.projectiles.is_empty(), 60)
	var shot: Projectile = _session.projectiles[0]
	check(shot.direction.angle_to(shot.origin.direction_to(before)) < 0.08, "at where they were")
	_teardown()


func test_two_at_most_aim_and_their_shots_come_apart() -> void:
	await _setup()
	_session.is_harmless = true
	for i: int in 5:
		_session.spawn_enemy(&"walker", Vector3(i * 4 - 8, 1.2, 9))
	var due: Array[float] = []
	for walker: Enemy in _session.enemies:
		walker.charging_started.connect(func(_who: Enemy, seconds: float) -> void:
			due.append(Engine.get_physics_frames() / 60.0 + seconds))
	var most: int = 0
	for i: int in 1500:
		await tree.physics_frame
		most = maxi(most, _session.enemies.filter(func(one: Enemy) -> bool: return one.is_charging()).size())
	check_eq(most, Difficulty.AIMING[Difficulty.Level.MEDIUM])
	due.sort()
	check(due.size() > 8, "they shoot: %d" % due.size())
	for i: int in range(1, due.size()):
		check(due[i] - due[i - 1] >= Enemy.SHOT_GAP - 0.05, "%.2f s apart" % (due[i] - due[i - 1]))
	_teardown()


func test_a_lobbed_shot_goes_over_the_orbit() -> void:
	await _setup()
	var hurts: Array[float] = []
	_session.player_hurt.connect(func(amount: float) -> void: hurts.append(amount))
	var walker: Walker = _session.spawn_enemy(&"walker", Vector3(0, 1.2, 9), 1.0)
	walker.set("_is_lob", true)
	var circles: Array[float] = []
	walker.strike_aimed.connect(func(at: Vector3, _radius: float, seconds: float, _damage: float) -> void:
		check(at.distance_to(_player.global_position) < 0.1, "under the player")
		circles.append(seconds))
	await _until(func() -> bool: return not circles.is_empty(), 900)
	check_eq(circles, [Walker.LOB_SECONDS] as Array[float], "one, if they stand still")
	walker.can_fire = false
	await _ticks(roundi(Walker.LOB_SECONDS * 60.0) + 5)
	check_eq(hurts, [Walker.LOB_DAMAGE] as Array[float])
	check(not walker.get("_is_lob"), "a burst comes next")
	for i: int in 8:
		var gentle: Walker = _session.spawn_enemy(&"walker", Vector3(5, 1.2, 9), Enemy.GENTLE_WARNING)
		check(not gentle.get("_is_lob"), "never in the first combat")
	_teardown()


func test_it_lobs_another_one_ahead_of_who_runs() -> void:
	for warning: float in [1.0, 1.75] as Array[float]:
		await _setup()
		_session.is_harmless = true
		var walker: Walker = _session.spawn_enemy(&"walker", Vector3(0, 1.2, 9), warning)
		var circles: Array[Vector3] = []
		walker.strike_aimed.connect(func(at: Vector3, _radius: float, _seconds: float, _damage: float) -> void:
			circles.append(at))
		_player.set_physics_process(false)
		_player.velocity = Vector3(8, 0, 0)
		walker.call("_lob")
		check_eq(circles.size(), 2 if warning == 1.0 else 1, "with a warning of %.2f" % warning)
		if circles.size() == 2:
			var ahead: Vector3 = circles[1] - circles[0]
			check(ahead.x > Walker.LOB_RADIUS and absf(ahead.z) < 0.01, "where they go: %s" % ahead)
		_teardown()


func test_they_guess_where_who_runs_will_be() -> void:
	await _setup()
	var gentle: Enemy = _session.spawn_enemy(&"drone", Vector3(0, 3, 12), Enemy.GENTLE_WARNING)
	var hard: Enemy = _session.spawn_enemy(&"drone", Vector3(3, 3, 12), 1.0)
	check_eq(gentle.call("_skill"), 0.0, "not in the first combat")
	check(hard.call("_skill") > 0.5, "later they do")
	_player.set_physics_process(false)
	_player.velocity = Vector3(8, 0, 0)
	var at: Vector3 = Vector3(0, 1, 0)
	var from: Vector3 = Vector3(0, 1, 14)
	check_eq(hard.call("_ahead", from, at, 0.0), at, "nothing of it")
	var met: Vector3 = hard.call("_ahead", from, at, 1.0)
	check(met.x > 2.0, "ahead: %s" % met)
	check_near(from.distance_to(met) / Projectile.SPEED, met.x / 8.0, 0.02, "both get there at once")
	_teardown()


func test_drones_move_faster_while_another_aims() -> void:
	await _setup()
	_session.is_harmless = true
	var drone: Drone = _session.spawn_enemy(&"drone", Vector3(0, 3, 13))
	var other: Drone = _session.spawn_enemy(&"drone", Vector3(-9, 3, -9))
	for one: Drone in [drone, other] as Array[Drone]:
		one.can_fire = false
	await _ticks(90)
	check(drone.velocity.length() <= Drone.SPEED + 0.1, "alone: %.1f" % drone.velocity.length())
	other.set_physics_process(false)
	other.set("_is_charging", true)
	var fastest: float = 0.0
	for i: int in 90:
		await tree.physics_frame
		fastest = maxf(fastest, drone.velocity.length())
	check(fastest > Drone.SPEED * 1.2, "to be harder to hit: %.1f" % fastest)
	_teardown()


## Against someone who does nothing, all that see the player shoot, again and again.
func test_nobody_waits_for_ever_to_shoot() -> void:
	await _setup()
	_session.is_harmless = true
	var last: Dictionary[Enemy, int] = {}
	var longest: Dictionary[Enemy, int] = {}
	for i: int in 6:
		var kind: StringName = &"walker" if i < 2 else &"drone"
		var enemy: Enemy = _session.spawn_enemy(kind, Vector3(i * 4 - 10, 3, 10))
		last[enemy] = 0
		longest[enemy] = 0
		enemy.charging_started.connect(func(who: Enemy, _seconds: float) -> void: last[who] = 0)
	for i: int in 3600:
		await tree.physics_frame
		for enemy: Enemy in last:
			last[enemy] += 1
			longest[enemy] = maxi(longest[enemy], last[enemy])
	for enemy: Enemy in longest:
		check(longest[enemy] < 960, "%s: %.1f s" % [enemy.get_script().get_global_name(), longest[enemy] / 60.0])
	_teardown()


func test_the_first_robot_shows_what_it_does_before_it_falls() -> void:
	await _setup()
	_session.is_harmless = true
	var walker: Walker = _session.spawn_enemy(&"walker", Vector3(0, 1.2, 8), 2.5)
	walker.is_lesson = true
	var stopped: Array[Vector3] = []
	walker.deflected.connect(func(_who: Enemy, at: Vector3) -> void: stopped.append(at))
	var shots: Array[Vector3] = []
	walker.fired.connect(func(from: Vector3, _way: Vector3) -> void: shots.append(from))
	for i: int in 900:
		if i % 20 == 0:
			walker.hit(60.0, Vector3.ZERO)
		if shots.size() == Walker.BURST or walker.health <= 0.0:
			break
		await tree.physics_frame
	check_eq(shots.size(), Walker.BURST, "a whole burst")
	check(not stopped.is_empty(), "and it is seen that it holds on")
	if walker.health <= 0.0:
		_teardown()
		return
	await _ticks(20)
	walker.hit(60.0, Vector3.ZERO)
	check(walker.health <= 0.0, "then it falls like any other")
	_teardown()


func test_a_walker_does_not_come_down_on_the_player() -> void:
	for level: StringName in [&"", &"dock", &"reactor"] as Array[StringName]:
		await _setup(level)
		_session.is_harmless = true
		var walker: Walker = _session.spawn_enemy(&"walker", _player.global_position + Vector3(0.1, 8, 0.1))
		walker.can_fire = false
		var body: CollisionObject3D = walker.get("_hit_body")
		await _ticks(5)
		check_eq(body.collision_layer & Enemy.LAYER_BULK, 0, "nothing solid in the air")
		var lowest: float = INF
		for i: int in 240:
			var was_falling: bool = walker.state == Walker.State.FALLING
			await tree.physics_frame
			lowest = minf(lowest, _player.global_position.y)
			if was_falling and walker.state == Walker.State.LANDING:
				var gap: Vector3 = walker.global_position - _player.global_position
				check(Vector2(gap.x, gap.z).length() > 1.5, "%s: on top of them: %s" % [level, gap])
		check(lowest > -0.05, "%s: pushed under the floor: %.2f" % [level, lowest])
		check(body.collision_layer & Enemy.LAYER_BULK != 0, "%s: solid once it is on its feet" % level)
		walker.call("_appear", walker.global_position)
		await _ticks(3)
		check_eq(body.collision_layer & Enemy.LAYER_BULK, 0, "nor when it comes back")
		_teardown()


func test_the_player_does_not_go_through_a_walker() -> void:
	await _setup()
	_session.is_harmless = true
	var walker: Walker = _session.spawn_enemy(&"walker", Vector3(0, 1.2, 8))
	await _until(func() -> bool: return walker.state == Walker.State.WALKING, 200)
	await _ticks(3)
	walker.set_physics_process(false)
	_main.set_physics_process(false)
	_player.teleport(walker.global_position + Vector3(6, -Walker.CENTER + 0.05, 0))
	var closest: float = INF
	for i: int in 120:
		_player.look_yaw = PI / 2.0
		_player.intent.move = Vector2(0, 1)
		await tree.physics_frame
		closest = minf(closest, _player.global_position.x - walker.global_position.x)
	check(closest > 0.9 and closest < 2.6, "it stops them: %.2f" % closest)
	_teardown()


func test_out_of_sight_for_long_it_comes_back() -> void:
	await _setup(&"reactor")
	_session.is_harmless = true
	var walker: Walker = _session.spawn_enemy(&"walker")
	await _until(func() -> bool: return walker.state == Walker.State.WALKING, 300)
	var before: Vector3 = Vector3.INF
	# Behind something, wherever that is in this room.
	for place: Vector3 in _session.ground().free_places:
		if not _session.ground().sees(place + Vector3.UP * Walker.CENTER, _player.vortex_center()):
			before = place + Vector3.UP * Walker.CENTER
			break
	walker.global_position = before
	# It looks for the player right now, before it can walk to where it sees them.
	walker.set("_lost_time", Enemy.LOST_SECONDS - Enemy.SIGHT_SECONDS)
	walker.set("_sight_time", 0.0)
	await _until(func() -> bool: return walker.state == Walker.State.FALLING, 5)
	check_eq(walker.state, Walker.State.FALLING, "from above, as when it came")
	check(walker.global_position.distance_to(before) > 3.0, "somewhere else")
	_teardown()


func test_a_hard_hit_stops_a_drone() -> void:
	await _setup()
	_session.is_harmless = true
	var drone: Drone = _session.spawn_enemy(&"drone", Vector3(0, 3, 10))
	await _until(func() -> bool: return drone.is_charging(), 600)
	drone.hit(Drone.STAGGER_DAMAGE - 1.0, Vector3.ZERO)
	check(drone.is_charging(), "not a light one")
	drone.hit(Drone.STAGGER_DAMAGE, Vector3.ZERO)
	check(not drone.is_charging(), "stopped")
	await _ticks(30)
	check(_session.projectiles.is_empty(), "no shot")
	_teardown()


func test_enemies_come_from_afar_where_there_is_room() -> void:
	await _setup()
	for i: int in 40:
		var enemy: Enemy = _session.spawn_enemy(&"drone")
		var gap: Vector3 = enemy.position - _player.global_position
		check(Vector2(gap.x, gap.z).length() >= 12.9, "%s m" % gap)
		_session.clear_enemies()
	_teardown()


## The trick was to stand next to it: it only stomped, and what bounced off it came back.
func test_the_guardian_goes_on_with_a_player_at_its_feet() -> void:
	await _setup(&"reactor")
	_session.is_harmless = true
	var boss: Guardian = await _boss_in_phase(3)
	var attacks: Array[int] = []
	boss.charging_started.connect(func(_who: Enemy, _seconds: float) -> void: attacks.append(boss.get("_attack")))
	for i: int in 2400:
		_player.global_position = boss.global_position - boss.global_basis.z * 5.0 + Vector3.DOWN * (Guardian.CENTER - 0.05)
		await tree.physics_frame
		if boss.is_open:
			break
	check(boss.is_open, "it opens all the same: %s" % [attacks])
	check(attacks.has(Guardian.Attack.STOMP) and attacks.has(Guardian.Attack.STORM), "%s" % [attacks])
	for i: int in range(1, attacks.size()):
		check(attacks[i] != Guardian.Attack.STOMP or attacks[i - 1] != Guardian.Attack.STOMP, "never twice in a row")
	_teardown()


func test_what_hits_the_guardian_does_not_bounce_back() -> void:
	await _setup(&"reactor")
	_session.is_harmless = true
	var boss: Guardian = _session.spawn_enemy(&"guardian")
	boss.can_fire = false
	await _ticks(3)
	var piece: Debris = Debris.create(Debris.Kind.CAR)
	_session.spawner.add_child(piece)
	piece.impacted.connect(_session._on_impacted)
	var target: Vector3 = boss.aim_node().global_position
	var from: Vector3 = target - boss.global_basis.z * 6.0
	piece.launch(Transform3D(Basis.IDENTITY, from), from.direction_to(target), 40.0)
	await _ticks(40)
	check(boss.health < Guardian.HEALTH, "it did hit")
	check(not is_instance_valid(piece), "and that was the end of it")
	_teardown()


## In a line at 14 m, with nothing in orbit: each burst has to cost them.
func test_running_around_the_guardian_needs_a_shield() -> void:
	await _setup(&"reactor")
	var hurts: Array[float] = []
	_session.player_hurt.connect(func(amount: float) -> void:
		hurts.append(amount)
		_session.health.current = 100.0)
	var boss: Guardian = _session.spawn_enemy(&"guardian")
	_main.set_physics_process(false)
	var side: float = 1.0
	for burst: int in 4:
		_session.vortex.release_all()
		_player.teleport(_session.ground().nearest(boss.global_position + Vector3(-7.0 * side, 0, 12)) + Vector3.UP * 0.05)
		boss.sees_player = true
		boss.call("_begin", Guardian.Attack.VOLLEY)
		for i: int in 190:
			var way: Vector3 = _player.global_position.direction_to(boss.global_position)
			_player.look_yaw = atan2(-way.x, -way.z)
			_player.intent.move = Vector2(side, 0.0)
			await tree.physics_frame
		side = -side
	check(hurts.size() >= 4, "%d hits in 4 bursts" % hurts.size())
	_teardown()


func test_the_guardian_vents_after_a_burst() -> void:
	await _setup(&"reactor")
	_session.is_harmless = true
	var boss: Guardian = _session.spawn_enemy(&"guardian")
	var stopped: Array[Vector3] = []
	boss.deflected.connect(func(_who: Enemy, at: Vector3) -> void: stopped.append(at))
	await _ticks(3)
	var heart: Node3D = boss.aim_node()
	check(not boss.is_exposed(), "nothing to hurt yet")
	boss.hit(100.0, _player.global_position, heart.global_position)
	check_near(boss.health, Guardian.HEALTH - 100.0 * Guardian.ARMOR[0], 0.01)
	check(Guardian.ARMOR.max() <= 0.15, "it is armor")
	check_eq(stopped.size(), 1, "and it is noticed")
	boss.sees_player = true
	boss.call("_begin", Guardian.Attack.VOLLEY)
	await _until(func() -> bool: return boss.state == Guardian.State.VENTING, 400)
	await _ticks(20)
	check(boss.is_exposed() and not boss.is_open, "its cannons, not its heart")
	var vent: Node3D = boss.aim_node()
	check(vent != heart and vent.is_visible_in_tree(), "it shines, and debris goes there")
	var before: float = boss.health
	boss.hit(50.0, _player.global_position, vent.global_position)
	check_near(before - boss.health, 50.0 * Guardian.VENT, 0.01)
	before = boss.health
	boss.hit(50.0, _player.global_position, boss.global_position + Vector3.DOWN * 2.0)
	check_near(before - boss.health, 50.0 * Guardian.ARMOR[0], 0.01, "not anywhere else")
	var ticks: int = 0
	while boss.state == Guardian.State.VENTING and ticks < 400:
		ticks += 1
		await tree.physics_frame
	# With the twenty of before.
	check(ticks > 180 and ticks < 210, "long enough to launch: %d ticks" % ticks)
	await _ticks(2)
	check(not vent.visible and boss.aim_node() == heart, "and it is over")
	_teardown()


## In the last phase the heart is worth the most, but not for long.
func test_the_heart_closes_again() -> void:
	await _setup(&"reactor")
	_session.is_harmless = true
	var boss: Guardian = await _boss_in_phase(3)
	boss.call("_set_open", true)
	boss.call("_enter", Guardian.State.COOLING)
	await _ticks(20)
	var before: float = boss.health
	boss.hit(10.0, _player.global_position, boss.aim_node().global_position)
	check_near(before - boss.health, 10.0 * Guardian.COOLING_HEART, 0.01)
	check(Guardian.COOLING_HEART > Guardian.HEART, "worth more than ever")
	await _ticks(roundi(Guardian.COOLING_SECONDS * 60.0))
	check(not boss.is_open, "closed")
	before = boss.health
	boss.hit(10.0, _player.global_position, boss.aim_node().global_position)
	check_near(before - boss.health, 10.0 * Guardian.ARMOR[2], 0.01)
	_teardown()


func test_a_salvo_starts_again_after_a_pause() -> void:
	await _setup(&"reactor")
	_session.is_harmless = true
	var boss: Guardian = await _boss_in_phase(2)
	var hit: Callable = func() -> float:
		var before: float = boss.health
		boss.hit(5.0, _player.global_position, boss.aim_node().global_position)
		return before - boss.health
	check_near(hit.call(), 5.0, 0.01)
	check_near(hit.call(), 5.0 * (1.0 + Guardian.SALVO_BONUS), 0.01)
	await _ticks(roundi(Guardian.SALVO_SECONDS * 60.0) + 5)
	check_near(hit.call(), 5.0, 0.01, "the first of another one")
	_teardown()


func test_a_stopped_guardian_takes_its_circles_with_it() -> void:
	await _setup(&"reactor")
	_session.is_harmless = true
	var boss: Guardian = await _boss_in_phase(2)
	var stops: Array[Vector3] = []
	boss.staggered.connect(func(at: Vector3) -> void: stops.append(at))
	var salvo: Callable = func() -> void:
		for i: int in 8:
			boss.hit(16.0, _player.global_position, boss.aim_node().global_position)
	_session.call("_stop_strikes")
	boss.call("_begin", Guardian.Attack.STOMP)
	check_eq(_circles().size(), 1)
	check_near(_circles()[0].radius, Guardian.STOMP_RADIUS, 0.01, "as large as what it hurts")
	check(_circles()[0].covers(boss.global_position), "around it")
	salvo.call()
	check_eq(stops.size(), 1, "stopped")
	check(_circles().is_empty(), "nothing bursts")
	await _until(func() -> bool: return boss.state != Guardian.State.STAGGERED, 300)
	await _ticks(100)
	salvo.call()
	check_eq(stops.size(), 1, "not again so soon")
	_session.aim_strike(Vector3.ZERO, 2.0, 5.0, 5.0)
	boss.hit(9999.0, _player.global_position)
	check(_circles().is_empty(), "nor when it changes")
	_teardown()


func test_the_circles_look_for_the_player_and_end_with_the_fight() -> void:
	await _setup(&"reactor")
	_session.is_harmless = true
	var boss: Guardian = await _boss_in_phase(2)
	_session.call("_stop_strikes")
	boss.call("_begin", Guardian.Attack.STRIKES)
	await _until(func() -> bool: return not _circles().is_empty(), 200)
	check(_circles()[0].covers(_player.global_position), "under the player")
	_session.clear_enemies()
	check(_circles().is_empty(), "gone with the enemies")
	_session.aim_strike(Vector3.ZERO, 2.0, 5.0, 5.0)
	_session.call("_end")
	check(_circles().is_empty(), "and at the end")
	_teardown()


func test_the_guardian_shoots_neither_at_walls_nor_after_the_end() -> void:
	await _setup(&"reactor")
	_session.is_harmless = true
	var boss: Guardian = _session.spawn_enemy(&"guardian")
	boss.sees_player = false
	boss.call("_begin", Guardian.Attack.VOLLEY)
	check_eq(boss.get("_attack"), Guardian.Attack.STRIKES, "what comes from the floor reaches everywhere")
	boss.sees_player = true
	boss.call("_begin", Guardian.Attack.VOLLEY)
	await _until(func() -> bool: return boss.state == Guardian.State.ATTACKING, 200)
	await _ticks(10)
	var shots: Array[Vector3] = []
	boss.fired.connect(func(from: Vector3, _way: Vector3) -> void: shots.append(from))
	_session.call("_end")
	await _ticks(240)
	check(shots.is_empty(), "%d shots after the end" % shots.size())
	check(not boss.is_charging(), "calm")
	_teardown()


func test_who_lies_there_for_the_story_cannot_be_hurt() -> void:
	await _setup(&"reactor")
	_session.stage_guardian(&"down")
	var boss: Guardian = _session.guardian
	await _ticks(3)
	boss.hit(100.0, _player.global_position)
	check_eq(boss.health, Guardian.HEALTH)
	_teardown()


func test_its_last_light_goes_out() -> void:
	await _setup(&"reactor")
	_session.stage_guardian(&"down")
	var boss: Guardian = _session.guardian
	await _ticks(240)
	check_near(boss.get("_life"), Guardian.LAST_LIGHT, 0.001, "it still speaks")
	_session.stage_guardian(&"ending")
	await _ticks(60)
	var life: float = boss.get("_life")
	check(life > 0.0 and life < Guardian.LAST_LIGHT, "it fades: %.2f" % life)
	await _ticks(150)
	check_eq(boss.get("_life"), 0.0, "and that is the end")
	_teardown()


func test_wreckage_never_grows() -> void:
	await _setup()
	var wreckage: Wreckage = (_main.get_node("World/Vfx") as VfxDirector).wreckage
	var were_few: bool = Wreckage.few_pieces
	for is_few: bool in [false, true] as Array[bool]:
		Wreckage.few_pieces = is_few
		wreckage.clear()
		var nodes: int = wreckage.get_child_count()
		for i: int in 90:
			wreckage.throw(&"sentinel_body", Transform3D.IDENTITY, Vector3.ZERO)
		check_eq(wreckage.moving(), Wreckage.BODIES_LOW if is_few else Wreckage.BODIES, "the oldest ones go")
		for i: int in 90:
			wreckage.lay(&"sentinel_body", Transform3D.IDENTITY)
		await _ticks(roundi(Wreckage.SINK_SECONDS * 60.0) + 5)
		var most: int = Wreckage.RESTING_LOW if is_few else Wreckage.RESTING
		check(wreckage.count() - wreckage.moving() <= most, "nor do the ones that lie still")
		check_eq(wreckage.get_child_count(), nodes)
	Wreckage.few_pieces = were_few
	_teardown()


func test_a_new_phase_brings_something_to_launch() -> void:
	await _setup(&"reactor")
	_session.is_harmless = true
	var boss: Guardian = _session.spawn_enemy(&"guardian")
	await _ticks(3)
	_session.set_physics_process(false)
	var before: Array[Debris] = Debris.active.duplicate()
	boss.hit(9999.0, _player.global_position)
	var fresh: Array[Debris] = Debris.active.filter(func(piece: Debris) -> bool: return piece not in before)
	check(fresh.size() >= 4, "%d pieces" % fresh.size())
	_teardown()


func test_a_guardian_that_came_too_soon_finds_its_ground() -> void:
	await _setup(&"reactor")
	_session.stage_guardian(&"standing")
	var boss: Guardian = _session.guardian
	# As if the physics had not known the place yet.
	(_session.get("_guardian_ground") as WalkGrid).free_places = PackedVector3Array()
	boss.post = Vector3(0, 0, 500)
	_session.spawn_enemy(&"guardian")
	check(not boss.ground.is_empty(), "it asked again")
	check(boss.post.length() < 60.0, "and has a post: %s" % boss.post)
	_teardown()


func _boss_in_phase(phase: int) -> Guardian:
	var boss: Guardian = _session.spawn_enemy(&"guardian")
	for i: int in phase - 1:
		boss.hit(9999.0, _player.global_position)
		await _until(func() -> bool: return boss.state != Guardian.State.CHANGING, 400)
	check_eq(boss.phase, phase)
	return boss


func _shown(what: GeometryInstance3D, parameter: StringName) -> float:
	var value: Variant = what.get_instance_shader_parameter(parameter)
	return value if value != null else -1.0


func _circles() -> Array[StrikeZone]:
	var circles: Array[StrikeZone] = []
	for zone: StrikeZone in _session.get("_zones") as Array[StrikeZone]:
		if zone.is_active():
			circles.append(zone)
	return circles


## level: without any, a flat room that is always the same.
## The one of the truce, and the ones that watch.
func test_a_calm_sentinel_only_looks_at_the_player() -> void:
	await _setup()
	for is_enemy: bool in [true, false] as Array[bool]:
		var walker: Walker = _session.create_calm(Vector3(0, 0, -7), is_enemy)
		check_eq(walker in _session.enemies, is_enemy)
		check(not walker.is_hostile and not walker.can_fire, "it means no harm")
		check(walker.is_on_floor() or walker.position.y < Walker.CENTER + 0.01, "already standing")
		var hits: Array[Vector3] = []
		walker.provoked.connect(func(at: Vector3) -> void: hits.append(at))
		var shots: Array[int] = [0]
		walker.fired.connect(func(_from: Vector3, _way: Vector3) -> void: shots[0] += 1)
		_player.teleport(Vector3(8, 0, -7))
		for i: int in 40:
			walker.hit(500.0, _player.global_position)
			await _ticks(20)
		check_eq(walker.state, Walker.State.CALM)
		check_eq(shots[0], 0)
		check(walker.get("_alert") == 0.0, "never red")
		check_eq(walker.health, walker.max_health)
		check_eq(hits.size(), 40, "it tells")
		check(Vector2(walker.position.x, walker.position.z + 7.0).length() < 0.05, "it does not move")
		check((-walker.global_basis.z).dot(walker.global_position.direction_to(_player.global_position)) > 0.95, "it turns")
		check_near((walker.get("_turret") as TurretAim).pitch, Walker.CALM_PITCH, 0.01, "its cannon is down")
		check(walker.calm_light.visible, "its light")
		var layer: int = (walker.get("_hit_body") as CollisionObject3D).collision_layer
		check_eq(layer, Debris.LAYER_TARGET | Enemy.LAYER_BULK if is_enemy else 0)
		_session.clear_enemies()
		if not is_enemy:
			walker.queue_free()
		await _ticks(2)
		check(not is_instance_valid(walker), "gone")
	_teardown()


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

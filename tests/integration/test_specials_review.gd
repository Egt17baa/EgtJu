extends TestCase
## What the review of the special enemies found, and the rules that nothing held in place.

const RECORD_PATH: String = "user://test_specials_review_record.cfg"
## Somewhere out of everybody's way, to watch a charge without being in it.
const AWAY: Vector3 = Vector3(0, 40, 0)

var _main: Node
var _session: GameSession
var _player: Player
var _vortex: Vortex
var _settings: SettingsData


# ---- The line of the hunter

## The reviewer's: along the wall it went on far beyond its line, and ran into who was there.
func test_it_is_not_carried_off_its_line_by_a_wall() -> void:
	await _setup()
	var hunter: Hunter = await _marked(Vector3(25, 0, -4), Vector3(29, 0, 6))
	_player.teleport(Vector3(29, 0, 13))
	check(not hunter.threatens(_player.global_position), "off the line")
	await _until(func() -> bool: return hunter.state != Hunter.State.AIMING and hunter.state != Hunter.State.CHARGING, 300)
	check_near(_session.health.current, HealthModel.MAX, 0.001, "nobody off the line is rammed")
	check(hunter.global_position.z < 8.5, "it does not slide along the wall: %s" % hunter.global_position)
	_teardown()


## In every room, from many places and at many angles: it goes where the line says and no
## further, and the line ends where it does.
func test_the_line_is_where_it_goes_in_every_room() -> void:
	for level: StringName in [&"reactor", &"dock", &"cargo_deck"] as Array[StringName]:
		await _setup()
		_session.go_to(level)
		await _ticks(10)
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 5
		var ground: WalkGrid = _session.ground()
		var hunter: Hunter = _session.spawn_enemy(&"hunter", ground.nearest(Vector3.ZERO) + Vector3.UP)
		await _until(func() -> bool: return hunter.state == Hunter.State.STALKING, 300)
		var off: int = 0
		var short: int = 0
		for i: int in 80:
			var from: Vector3 = ground.sample(rng, ground.nearest(Vector3(rng.randf_range(-40, 40), 0,
					rng.randf_range(-40, 40))), 0.0, 6.0, Hunter.RADIUS)
			if not from.is_finite():
				continue
			_player.teleport(AWAY)
			hunter.state = Hunter.State.STALKING
			hunter.velocity = Vector3.ZERO
			hunter.global_position = from + Vector3.UP * Hunter.CENTER
			hunter.reset_physics_interpolation()
			var target: Vector3 = from + Vector3(rng.randf_range(-20, 20), 0, rng.randf_range(-20, 20))
			_player.teleport(target)
			hunter.call("_enter", Hunter.State.AIMING)
			_player.teleport(AWAY)
			var start: Vector3 = hunter.global_position
			var way: Vector3 = hunter.get("_heading")
			var reach: float = hunter.line_length()
			var furthest: float = 0.0
			var aside: float = 0.0
			hunter.call("_enter", Hunter.State.CHARGING)
			while hunter.state == Hunter.State.CHARGING:
				await tree.physics_frame
				# One that is lost comes back elsewhere: that is not its charge.
				if hunter.state == Hunter.State.FALLING:
					break
				var gone: Vector3 = (hunter.global_position - start) * Vector3(1, 0, 1)
				furthest = maxf(furthest, gone.dot(way))
				aside = maxf(aside, (gone - way * gone.dot(way)).length())
			off += int(aside > 0.5 or furthest + Hunter.RADIUS > reach + 0.3)
			short += int(hunter.state != Hunter.State.FALLING and reach - furthest > Hunter.REACH_PLAYER + 1.2)
		check_eq(off, 0, "%s: charges off their line" % level)
		check_eq(short, 0, "%s: lines drawn beyond where it can go" % level)
		_teardown()


## Hits too light to stop it do not drag the line along with it.
func test_the_line_stays_where_it_was_marked() -> void:
	await _setup()
	var hunter: Hunter = await _marked(Vector3(0, 0, -18), Vector3(0, 0, -6))
	var at: Vector3 = hunter.global_position
	var end: Vector3 = hunter.charge_end()
	_player.teleport(Vector3(8, 0, -18))
	for i: int in 3:
		hunter.hit(3.0, _player.vortex_center())
		await _ticks(5)
	check_eq(hunter.state, Hunter.State.AIMING)
	check_near(hunter.global_position.distance_to(at), 0.0, 0.02, "it does not move")
	check_near((hunter.get("_line") as Node3D).global_position.x, at.x, 0.02, "nor what is drawn")
	check_near(hunter.charge_end().distance_to(end), 0.0, 0.02, "nor its end")
	_teardown()


## However far the wall is, who makes it miss is paid: it does not stop a hand before it.
func test_every_charge_against_a_wall_stuns_it() -> void:
	await _setup()
	var stunned: int = 0
	const TRIES: int = 24
	for i: int in TRIES:
		var from: float = -20.0 - i * 0.17
		_player.teleport(Vector3(0, 0, -29))
		var hunter: Hunter = _parked(&"hunter", Vector3(i % 3 - 1, Hunter.CENTER, from))
		hunter.call("_enter", Hunter.State.AIMING)
		_player.teleport(Vector3(20, 0, 0))
		hunter.set_physics_process(true)
		await _until(func() -> bool: return hunter.state != Hunter.State.AIMING and hunter.state != Hunter.State.CHARGING, 200)
		stunned += int(hunter.state == Hunter.State.STUNNED)
		hunter.hit(1000.0, Vector3.ZERO)
		await _ticks(2)
	check_eq(stunned, TRIES)
	_teardown()


## Between two boxes, where nobody else fits, it stays stunned and does not go somewhere else.
func test_it_is_not_taken_away_while_it_is_stunned() -> void:
	await _setup()
	var hunter: Hunter = _parked(&"hunter", Vector3(19.25, Hunter.CENTER, -20))
	check(not _session.ground().is_near(hunter.global_position), "out of where one can walk")
	hunter.call("_enter", Hunter.State.STUNNED)
	hunter.set_physics_process(true)
	await _ticks(int(Hunter.STUN_SECONDS * 60.0) - 5)
	check_eq(hunter.state, Hunter.State.STUNNED)
	check(hunter.global_position.distance_to(Vector3(19.25, Hunter.CENTER, -20)) < 0.2, "there: %s" % hunter.global_position)
	await _ticks(60)
	check(hunter.state != Hunter.State.STUNNED, "and then it goes on")
	_teardown()


## Who is beside the line, behind where it starts or past its end is not run into, even if
## the hunter itself goes by.
func test_only_who_is_on_the_line_is_rammed() -> void:
	await _setup()
	var hunter: Hunter = await _marked(Vector3(0, 0, -20), Vector3(0, 0, -8))
	var start: Vector3 = hunter.global_position
	var reach: float = hunter.line_length()
	var rams: Array[float] = []
	hunter.rammed.connect(func(_at: Vector3, damage: float) -> void: rams.append(damage))
	for place: Vector3 in [Vector3(Hunter.REACH_PLAYER + 0.1, 0, 6), Vector3(0, 0, -0.6),
			Vector3(0, 0, reach + 0.2)] as Array[Vector3]:
		_player.teleport(Vector3(start.x, 0, start.z) + place)
		hunter.call("_ram", start + Vector3(0, 0, place.z - 0.3 if place.z > 0 else 0.0))
		check_eq(rams.size(), 0, "not at %s" % place)
	_teardown()


# ---- Rules that no test held

func test_the_game_keeps_two_of_each_at_most() -> void:
	await _setup()
	_session.is_endless = true
	for kind: StringName in [&"hunter", &"hunter", &"escort", &"sniper", &"sniper"] as Array[StringName]:
		_session.spawn_enemy(kind)
	check_eq(_session.call("_count_specials"), {&"hunter": 2, &"escort": 1, &"sniper": 2} as Dictionary)
	_session.director.wave = 12
	_session.director.set("_to_spawn", WaveDirector.enemies_in_wave(12) - 1)
	_session.director.set("_spawn_cooldown", 0.0)
	_session.director.set("_rest", 0.0)
	await _ticks(3)
	var hunters: int = 0
	for enemy: Enemy in _session.enemies:
		hunters += int(enemy is Hunter)
	check_eq(hunters, 2, "the place of a hunter goes to another")
	check_eq(_session.enemies.size(), 6)
	_teardown()


func test_an_escort_needs_the_room_of_a_walker() -> void:
	var director: WaveDirector = WaveDirector.new()
	director.wave = 6
	director.set("_to_spawn", WaveDirector.enemies_in_wave(6) - 4)
	director.set("_spawn_cooldown", 0.0)
	director.set("_rest", 0.0)
	check_eq(director.tick(0.1, WaveDirector.MAX_ALIVE - 1), 1)
	check(director.next_kind != &"escort", "one place left is not enough: %s" % director.next_kind)


func test_a_charge_runs_into_them_once() -> void:
	await _setup()
	var hunter: Hunter = await _marked(Vector3(0, 0, -18), Vector3(0, 0, -6))
	var rams: Array[float] = []
	hunter.rammed.connect(func(_at: Vector3, damage: float) -> void: rams.append(damage))
	while hunter.state == Hunter.State.AIMING or hunter.state == Hunter.State.CHARGING:
		# They stay against it all the way.
		if hunter.state == Hunter.State.CHARGING:
			_player.teleport(hunter.global_position - Vector3.UP * Hunter.CENTER + Vector3(0, 0, 0.3))
		await tree.physics_frame
	check_eq(rams.size(), 1)
	_teardown()


func test_it_is_stunned_only_by_missing_head_on_and_rests_after() -> void:
	# Head on into the box at (11, -13): missed, and rammed on the way.
	for hits: bool in [false, true] as Array[bool]:
		await _setup()
		var hunter: Hunter = await _marked(Vector3(11, 0, 4), Vector3(11, 0, -6))
		_player.teleport(Vector3(11, 0, -9) if hits else Vector3(20, 0, -5))
		await _until(func() -> bool: return hunter.state != Hunter.State.AIMING and hunter.state != Hunter.State.CHARGING, 300)
		check_eq(hunter.state == Hunter.State.STUNNED, not hits, "rammed %s: %d" % [hits, hunter.state])
		check_near(hunter.get("_cool"), Hunter.HUNT_SECONDS * _session.difficulty.rest, 0.05, "rests")
		_teardown()
	# A glancing contact with the wall ends the charge, but does not stun.
	await _setup()
	var glancing: Hunter = await _marked(Vector3(25, 0, -4), Vector3(29, 0, 6))
	_player.teleport(Vector3(0, 0, 20))
	await _until(func() -> bool: return glancing.state != Hunter.State.AIMING and glancing.state != Hunter.State.CHARGING, 300)
	check_eq(glancing.state, Hunter.State.STALKING)
	_teardown()


func test_a_charge_stops_when_it_may_not_attack_and_its_line_goes() -> void:
	await _setup()
	var hunter: Hunter = await _marked(Vector3(0, 0, -18), Vector3(0, 0, -2))
	_player.teleport(Vector3(20, 0, 0))
	await _until(func() -> bool: return hunter.state == Hunter.State.CHARGING, 120)
	check((hunter.get("_line") as Node3D).visible, "drawn while it charges")
	hunter.can_fire = false
	await _ticks(2)
	check_eq(hunter.state, Hunter.State.STALKING)
	check(not (hunter.get("_line") as Node3D).visible, "gone")
	var at: Vector3 = hunter.global_position
	await _ticks(2)
	check(at.distance_to(hunter.global_position) < 1.0, "and it does not run on")
	_teardown()
	await _setup()
	hunter = await _marked(Vector3(0, 0, -18), Vector3(0, 0, -2))
	_player.teleport(Vector3(20, 0, 0))
	await _until(func() -> bool: return hunter.state == Hunter.State.STALKING, 200)
	check(not (hunter.get("_line") as Node3D).visible, "after a whole charge too")
	_teardown()


func test_only_a_hard_hit_stops_the_aim_of_a_sniper() -> void:
	await _setup()
	var sniper: Sniper = _session.spawn_enemy(&"sniper", Vector3(14, Sniper.FLY_HEIGHT, -6))
	for damage: float in [Sniper.STAGGER_DAMAGE - 2.0, Sniper.STAGGER_DAMAGE] as Array[float]:
		sniper.call("_enter", Sniper.State.AIMING)
		sniper.hit(damage, _player.global_position)
		check_eq(sniper.state == Sniper.State.AIMING, damage < Sniper.STAGGER_DAMAGE, "hit of %.0f" % damage)
	_teardown()


func test_an_escort_covers_two_close_ones_and_never_another_escort() -> void:
	await _setup()
	var escort: Escort = _parked(&"escort", Vector3(0, 2, -12))
	var other: Enemy = _parked(&"escort", Vector3(1.5, 2, -12))
	var far: Enemy = _parked(&"drone", Vector3(9.5, 2, -12))
	escort.call("_choose_covered")
	check_eq(escort.covered().size(), 0, "another escort and one far away: nobody")
	var near: Enemy = _parked(&"drone", Vector3(-3, 2, -12))
	escort.call("_choose_covered")
	check(near in escort.covered() and not other in escort.covered() and not far in escort.covered(), "%s" % [escort.covered()])
	_teardown()


func test_the_level_says_how_long_each_of_them_rests() -> void:
	for level: int in [Difficulty.Level.EASY, Difficulty.Level.HARD] as Array[int]:
		await _setup(level)
		var rest: float = Difficulty.REST[level]
		var hunter: Hunter = _parked(&"hunter", Vector3(0, 1, -12))
		hunter.call("_enter", Hunter.State.STUNNED)
		check_near(hunter.get("_cool"), Hunter.HUNT_SECONDS * rest, 0.001, "hunter")
		var sniper: Sniper = _session.spawn_enemy(&"sniper", Vector3(14, Sniper.FLY_HEIGHT, -6))
		var waited: int = 0
		await _until(func() -> bool: return sniper.state == Sniper.State.WATCHING, 400)
		while sniper.state == Sniper.State.WATCHING and waited < 600:
			await tree.physics_frame
			waited += 1
		check_near(waited / 60.0, Sniper.WAIT_SECONDS * rest, 0.1, "sniper")
		sniper.hit(500.0, _player.global_position)
		var escort: Escort = _session.spawn_enemy(&"escort", Vector3(-4, 2, -8))
		await _until(func() -> bool: return escort.is_charging(), 900)
		check_near(escort.get("_attack_time"), Escort.ATTACK_SECONDS * rest, 0.05, "escort")
		_teardown()


func test_a_new_run_tells_about_them_again() -> void:
	await _setup()
	_session.is_endless = true
	var endless: EndlessDirector = _main.get("endless")
	_session.spawn_enemy(&"hunter")
	check_eq(endless.get("_met"), [&"hunter"] as Array[StringName])
	_session.restart()
	check_eq(endless.get("_met"), [] as Array[StringName])
	check_eq(endless.get("_waiting"), [] as Array[StringName])
	_session.is_endless = true
	_session.spawn_enemy(&"hunter")
	check_eq(endless.get("_waiting").size() + int((_main.get_node("UI/Hud") as Hud).is_announcing()) > 0, true)
	_teardown()


func test_a_broken_dome_is_seen_and_heard() -> void:
	await _setup()
	var escort: Escort = _session.spawn_enemy(&"escort", Vector3(0, 3, -12))
	check_eq(escort.dome_broken.get_connections().size(), 2, "the effects and the sounds")
	var vfx: Node = _main.find_children("*", "VfxDirector", true, false)[0]
	check(escort.dome_broken.is_connected(Callable(vfx, "_on_dome_broken")), "the effects")
	_teardown()


# ---- What the review suspected

## "Impacto explosivo": what a whole dome stops does not burst behind it.
func test_no_blast_through_a_dome() -> void:
	await _setup()
	var escort: Escort = await _escorting(Vector3(0, 0, -12))
	var hit: Enemy = escort.covered()[1]
	var beside: Enemy = escort.covered()[2]
	_session.set("_blast_radius", 6.0)
	_session.set("_blast_ratio", 0.5)
	var health: float = beside.health
	var piece: Debris = _piece(Debris.Kind.CRATE, hit.global_position + escort.front() * 3.0)
	_session.call("_on_impacted", piece, hit, hit.global_position + Vector3(1.0, 0, 0))
	check_near(beside.health, health, 0.001, "held by the dome")
	piece = _piece(Debris.Kind.CAR, hit.global_position + escort.front() * 3.0)
	_session.call("_on_impacted", piece, hit, hit.global_position + Vector3(1.0, 0, 0))
	check(beside.health < health, "the heavy one breaks it, and bursts")
	_teardown()


func test_a_heavy_piece_breaks_every_dome_in_its_way() -> void:
	await _setup()
	var one: Escort = await _escorting(Vector3(0, 0, -12))
	var two: Escort = _session.spawn_enemy(&"escort", Vector3(0, 3, -15))
	await _ticks(90)
	var covered: Enemy = one.covered()[1]
	check(two.stops(covered, covered.global_position + one.front() * 4.0), "two domes over it")
	covered.is_heavy_blow = true
	covered.hit(20.0, covered.global_position + one.front() * 4.0)
	check(not one.is_up() and not two.is_up(), "both break")
	_teardown()


## One finger, standing still: it does not throw for ever at what the dome covers.
func test_it_does_not_throw_by_itself_at_a_covered_enemy() -> void:
	await _setup(Difficulty.Level.MEDIUM, SettingsData.Hands.LEFT)
	# Where they will throw from, so that the dome looks that way.
	_player.teleport(Vector3(0, 0, 6))
	var escort: Escort = await _escorting(Vector3(0, 0, -12))
	var covered: Enemy = escort.covered()[1]
	var assist: Assist = _main.get("_assist")
	_main.set_physics_process(false)
	_vortex.set_physics_process(false)
	# One hand gathers on its own: nothing that it may have picked up on the way.
	_vortex.release_all()
	var at: Vector2 = Assist.angles_to(CameraRig.aim_origin(_player), covered.global_position)
	_player.look_yaw = at.x
	_player.look_pitch = at.y
	var crates: Array[Debris] = []
	for i: int in 4:
		crates.append(_hold_piece(Debris.Kind.CRATE))
	assist.set("_sight_time", 1.0)
	assist.set("_is_launching", true)
	check_eq(assist.call("_aimed_enemy"), covered, "it aims at it")
	assist.set("_launch_wait", 0.0)
	check(not assist.call("_is_time_to_launch", 0.02), "covered, and only light pieces")
	_hold_piece(Debris.Kind.CAR)
	assist.set("_launch_wait", 0.0)
	assist.set("_sight_time", 1.0)
	assist.set("_is_launching", true)
	check(assist.call("_is_time_to_launch", 0.02), "with a car, it can break it")
	_teardown()


## The same for real, for half a minute, with somebody who only stands there: what they gather
## stays with them, and is not thrown again and again at the dome.
func test_standing_still_with_one_finger_does_not_feed_the_dome() -> void:
	await _setup(Difficulty.Level.MEDIUM, SettingsData.Hands.LEFT)
	Settings.data.auto_launch = true
	Settings.apply()
	_player.teleport(Vector3(0, 0, 4))
	_session.is_harmless = true
	var escort: Escort = await _escorting(Vector3(0, 0, -10))
	var bounced: Array[int] = [0]
	for enemy: Enemy in escort.covered().duplicate() as Array[Enemy]:
		enemy.can_fire = false
		enemy.set_physics_process(enemy == escort)
		enemy.deflected.connect(func(_enemy: Enemy, _at: Vector3) -> void: bounced[0] += 1)
	var held: float = 0.0
	for i: int in 30:
		for piece: Debris in Debris.active.duplicate() as Array[Debris]:
			if Escort.breaks(piece) and piece.state == Debris.State.LOOSE:
				piece.queue_free()
		for side: int in 2:
			_piece(Debris.Kind.CRATE, _player.vortex_center() + Vector3(side * 4 - 2, 0, 1))
		await _ticks(60)
		held = maxf(held, _vortex.model.load_mass())
	check(held > _vortex.model.capacity * Assist.LAUNCH_LOAD, "it had enough to throw: %.0f" % held)
	# One or two go when the dome has just moved. Without the rule they are 25 or more.
	check(bounced[0] <= 6, "thrown at the dome: %d" % bounced[0])
	_teardown()


## The charge does not end in a shot: its whine must not go on over its stun.
func test_the_whine_of_a_charge_ends_with_it() -> void:
	await _setup()
	var sounds: EnemySounds = _main.find_children("*", "EnemySounds", true, false)[0]
	var sniper: Sniper = _session.spawn_enemy(&"sniper", Vector3(14, Sniper.FLY_HEIGHT, -6))
	sniper.call("_enter", Sniper.State.AIMING)
	await _ticks(3)
	check(sounds.get("_whines").has(sniper.get_instance_id()), "it whines")
	sniper.hit(Sniper.STAGGER_DAMAGE, _player.global_position)
	await _ticks(3)
	check(not sounds.get("_whines").has(sniper.get_instance_id()), "until it is stopped")
	sniper.call("_enter", Sniper.State.AIMING)
	sniper.hit(500.0, _player.global_position)
	check(not sounds.get("_whines").has(sniper.get_instance_id()), "or broken")
	_teardown()


## Kept: it is as large as a walker and ends as one, on those that it covered too.
func test_an_escort_bursts_as_a_walker_does() -> void:
	await _setup()
	var escort: Escort = await _escorting(Vector3(0, 0, -12))
	var near: Enemy = escort.covered()[1]
	var health: float = near.health
	escort.hit(500.0, escort.global_position - escort.front() * 4.0)
	await _ticks(3)
	check_near(near.health, health - Walker.BLAST_DAMAGE, 0.001)
	_teardown()


## What draws for the first time stutters: all of it is drawn once while loading.
func test_the_warm_up_draws_what_they_add() -> void:
	await _setup()
	var bare: Dictionary[StringName, int] = {}
	for kind: StringName in [&"escort", &"hunter", &"sniper"] as Array[StringName]:
		var enemy: Enemy = _parked(kind, Vector3(0, 3, -12))
		var before: int = _seen_parts(enemy).size()
		bare[EnemySounds.kind_of(enemy)] = before
		enemy.show_warning(Vector3.ZERO)
		var seen: Array[Material] = _seen_parts(enemy)
		check(seen.size() > before, "%s shows more: %d" % [kind, seen.size()])
		if kind == &"escort":
			check(seen.any(func(m: Material) -> bool: return m is ShaderMaterial and (m as ShaderMaterial).shader == Escort.DOME_SHADER), "its dome")
		if kind == &"sniper":
			check(seen.any(func(m: Material) -> bool: return m is StandardMaterial3D \
					and (m as StandardMaterial3D).billboard_mode == BaseMaterial3D.BILLBOARD_ENABLED), "its glint")
	var vfx: VfxDirector = _main.find_children("*", "VfxDirector", true, false)[0]
	vfx.call("_start_warm_up")
	var classes: Array = (vfx.get("_dummies") as Array).map(func(one: Node) -> Variant: return one.get_script())
	check(Escort in classes and Hunter in classes and Sniper in classes, "in the warm-up")
	for dummy: Node in vfx.get("_dummies") as Array[Node]:
		if dummy is Escort or dummy is Hunter or dummy is Sniper:
			var kind: StringName = EnemySounds.kind_of(dummy)
			check(_seen_parts(dummy as Enemy).size() >= bare[kind] + 2, "%s with all that it shows" % kind)
	_teardown()


func _seen_parts(enemy: Enemy) -> Array[Material]:
	var seen: Array[Material] = []
	for node: Node in enemy.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		if part.visible and part.mesh != null:
			seen.append(part.material_override if part.material_override != null else part.mesh.surface_get_material(0))
	return seen


func _escorting(at: Vector3) -> Escort:
	var escort: Escort = _session.spawn_enemy(&"escort", at + Vector3.UP * 3.0)
	for side: float in [-1.2, 1.2] as Array[float]:
		_parked(&"drone", at + Vector3(side, 2.0, 2.0))
	await _ticks(90)
	escort.set("_walk_time", 0.0)
	return escort


func _piece(kind: Debris.Kind, at: Vector3) -> Debris:
	var piece: Debris = Debris.create(kind)
	_main.get_node("World").add_child(piece)
	piece.global_position = at
	piece.damage = 30.0
	return piece


## Straight into the glove.
func _hold_piece(kind: Debris.Kind) -> Debris:
	var piece: Debris = _piece(kind, _player.vortex_center())
	_vortex.call("_capture", piece)
	return piece


# ---- Helpers

## A hunter at a place that has just marked its line to the player, who is at another.
func _marked(from: Vector3, player_at: Vector3) -> Hunter:
	_player.teleport(player_at)
	var hunter: Hunter = _session.spawn_enemy(&"hunter", from + Vector3.UP * 0.7)
	await _until(func() -> bool: return hunter.state == Hunter.State.STALKING, 200)
	hunter.global_position = from + Vector3.UP * Hunter.CENTER
	hunter.set("_cool", 0.0)
	await _until(func() -> bool: return hunter.state == Hunter.State.AIMING, 10)
	return hunter


## One that stays where it is put.
func _parked(kind: StringName, at: Vector3) -> Enemy:
	var enemy: Enemy = _session.spawn_enemy(kind, at)
	enemy.set_physics_process(false)
	enemy.global_position = at
	return enemy


func _setup(level: int = Difficulty.Level.MEDIUM, hands: int = SettingsData.Hands.BOTH) -> void:
	_settings = Settings.data
	Settings.data = SettingsData.new()
	Settings.data.difficulty = level
	Settings.data.hands_asked = true
	Settings.data.notice_read = true
	Settings.data.hands = hands
	DirAccess.remove_absolute(RECORD_PATH)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("campaign_path", "user://test_specials_review_campaign.cfg")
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

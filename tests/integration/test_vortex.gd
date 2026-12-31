extends TestCase

const CENTER_HEIGHT: Vector3 = Vector3(0, 1.4, 0)
## Half the width of the body.
const PLAYER_RADIUS: float = 0.3

var _arena: Arena
var _player: Player
var _vortex: Vortex
var _targets: Array[Node3D] = []
var _overloads: int = 0
var _impacts: Array[Node3D] = []


func test_absorbs_from_eight_metres() -> void:
	await _setup()
	for kind: Debris.Kind in [Debris.Kind.CRATE, Debris.Kind.CAR] as Array[Debris.Kind]:
		var piece: Debris = _add_debris(kind, Vector3(0, 0.6, -8))
		await _ticks(60)
		var rest: Vector3 = piece.position
		await _ticks(60)
		check(piece.position.distance_to(rest) < 0.05, "does not move without absorbing")
		_player.intent.absorb = true
		await _until(func() -> bool: return piece.state == Debris.State.ORBITING, 180)
		check_eq(piece.state, Debris.State.ORBITING, "captured in less than 3 s")
		check_near(_vortex.model.load_mass(), piece.mass_value, 0.001)
		_player.intent.absorb = false
		piece.free()
	_teardown()


func test_does_not_attract_from_fifteen_metres() -> void:
	await _setup()
	var piece: Debris = _add_debris(Debris.Kind.CRATE, Vector3(0, 0.4, -15))
	await _ticks(60)
	var rest: Vector3 = piece.position
	_player.intent.absorb = true
	await _ticks(180)
	check(piece.position.distance_to(rest) < 0.05, "stays put")
	check_eq(piece.state, Debris.State.LOOSE)
	_teardown()


func test_orbits_around_a_running_player() -> void:
	await _setup()
	for i: int in 7:
		await _capture(Debris.Kind.CRATE)
	_player.intent.move = Vector2(0, 1)
	await _ticks(90)
	for piece: Debris in Debris.active:
		var distance: float = piece.position.distance_to(_player.vortex_center())
		check(distance > 0.8 and distance < 4.6, "keeps up, got %s m" % distance)
		check(piece.collision_layer == 0 and piece.collision_mask == 0, "without colliding, got %s %s %s" % [piece.collision_layer, piece.collision_mask, piece.state])
	check(_player.speed_multiplier < 1.0, "the load slows the player down")
	_teardown()


func test_launches_along_the_aim() -> void:
	await _setup()
	_player.look_yaw = 0.7
	_player.look_pitch = 0.1
	# Out of the cone, so it must be ignored.
	_add_target(_player.vortex_center() + _player.aim_direction().rotated(Vector3.UP, deg_to_rad(40)) * 12.0)
	var piece: Debris = await _capture(Debris.Kind.BARREL)
	_player.intent.launch = true
	await _ticks(2)
	check_eq(piece.state, Debris.State.LAUNCHED)
	check_near(piece.linear_velocity.length(), 38.0, 0.5)
	check(rad_to_deg(piece.linear_velocity.angle_to(_player.aim_direction())) < 10.0, "towards the aim")
	check_near(piece.damage, 6.0 * 2.0 * 1.06, 0.001)
	check_eq(_vortex.model.load_mass(), 0.0)
	_teardown()


func test_hits_a_target_inside_the_cone() -> void:
	await _setup()
	_player.look_pitch = 0.0
	for degrees: float in [-17.0, 17.0] as Array[float]:
		var direction: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(degrees))
		var target: Node3D = _add_target(CameraRig.aim_origin(_player) + direction * 14.0)
		_impacts.clear()
		for kind: Debris.Kind in [Debris.Kind.CRATE, Debris.Kind.CAR] as Array[Debris.Kind]:
			var piece: Debris = await _capture(kind)
			piece.impacted.connect(_on_impacted)
			_player.intent.launch = true
			await _until(func() -> bool: return piece.state == Debris.State.LOOSE, 60)
			_player.intent.launch = false
			piece.free()
		check_eq(_impacts, [target, target] as Array[Node3D], "one impact each, on the target")
		_targets.erase(target)
		target.free()
	_teardown()


func test_leads_a_moving_target() -> void:
	await _setup()
	var target: CharacterBody3D = _add_target(Vector3(-3, 3, -18))
	target.velocity = Vector3(6, 0, 0)
	var piece: Debris = await _capture(Debris.Kind.CRATE)
	piece.impacted.connect(_on_impacted)
	_player.intent.launch = true
	for i: int in 60:
		target.position += target.velocity / 60.0
		await tree.physics_frame
	check_eq(_impacts, [target] as Array[Node3D])
	_teardown()


## With the weight of the powered hangar they go slower than their velocity says.
func test_leads_an_enemy_at_the_pace_it_really_has() -> void:
	await _setup()
	var enemy: Drone = Drone.new()
	enemy.player = _player
	enemy.position = Vector3(0, 3, -18)
	enemy.set_physics_process(false)
	enemy.set_process(false)
	tree.root.add_child(enemy)
	enemy.velocity = Vector3(9, 0, 0)
	var usual: Vector3 = _vortex.call("_shot_direction", Vector3(0, 3, 0), enemy, Vector3.ZERO)
	Enemy.pace = 0.5
	var slow: Vector3 = _vortex.call("_shot_direction", Vector3(0, 3, 0), enemy, Vector3.ZERO)
	Enemy.pace = 1.0
	check_near(slow.x / -slow.z, usual.x / -usual.z * 0.5, 0.02)
	enemy.free()
	_teardown()


func test_launch_ends_after_three_seconds() -> void:
	await _setup()
	var piece: Debris = _add_debris(Debris.Kind.CRATE, Vector3(0, 40, 0))
	piece.launch(piece.global_transform, Vector3.UP, 10.0)
	await _ticks(170)
	check_eq(piece.state, Debris.State.LAUNCHED)
	await _ticks(15)
	check_eq(piece.state, Debris.State.LOOSE)
	_teardown()


## Pieces orbit through walls, but must not be launched or dropped on the other side.
func test_never_leaves_through_a_wall() -> void:
	await _setup()
	_player.teleport(Vector3(0, 0, -Arena.HALF_SIZE + 0.6))
	for i: int in 6:
		await _capture(Debris.Kind.CRATE)
	var pieces: Array[Debris] = Debris.active.duplicate()
	_player.look_yaw = PI / 2.0
	_player.intent.launch = true
	await _ticks(25)
	_player.intent.launch = false
	_vortex.release_all()
	await _ticks(60)
	for piece: Debris in pieces:
		check(piece.position.z > -Arena.HALF_SIZE and piece.position.y > 0.0,
				"stays on the roof, got %s" % piece.position)
	_teardown()


## With the back against a barrier, half of the orbit is on the other side.
func test_shoots_away_from_a_wall_it_touches() -> void:
	await _setup()
	_player.teleport(Vector3(0, 0, Arena.HALF_SIZE - 0.401))
	_player.look_pitch = 0.0
	for kind: int in Debris.Kind.values():
		for phase: int in 6:
			var piece: Debris = _add_debris(kind, _player.position + CENTER_HEIGHT + Vector3(0, 0, -1.6))
			_player.intent.absorb = true
			await _until(func() -> bool: return piece.state == Debris.State.ORBITING, 60)
			_player.intent.absorb = false
			await _ticks(12 + phase * 15)
			_player.intent.launch = true
			await _until(func() -> bool: return piece.state != Debris.State.ORBITING, 20)
			_player.intent.launch = false
			await _ticks(10)
			check_eq(piece.state, Debris.State.LAUNCHED, "kind %d, phase %d still flies" % [kind, phase])
			check(piece.position.z < Arena.HALF_SIZE - 4.0, "and moves away, got %s" % piece.position)
			piece.free()
	_teardown()


func test_drops_everything_inside_the_roof() -> void:
	await _setup()
	var edge: float = Arena.HALF_SIZE - 0.401
	for at: Vector3 in [Vector3(0, 0, edge), Vector3(edge, 0, edge)] as Array[Vector3]:
		_player.teleport(at)
		for kind: int in Debris.Kind.values():
			for phase: int in 4:
				var pieces: Array[Debris] = []
				for i: int in 8:
					pieces.append(_add_debris(kind, at + Vector3(-0.9, 1.4, -0.9)))
				_player.intent.absorb = true
				await _ticks(2)
				_player.intent.absorb = false
				await _ticks(40 + phase * 25)
				check_eq(_vortex.model.item_ids().size(), 8, "all in orbit")
				_vortex.release_all()
				await _ticks(40)
				var lost: int = 0
				for piece: Debris in pieces:
					var reach: float = maxf(absf(piece.position.x), absf(piece.position.z))
					if reach > Arena.HALF_SIZE or piece.position.y < 0.0:
						lost += 1
					piece.free()
				check_eq(lost, 0, "kind %d, phase %d from %s: lost" % [kind, phase, at])
	_teardown()


func test_the_player_does_not_crush_pieces_through_a_wall() -> void:
	await _setup()
	for kind: int in Debris.Kind.values():
		var piece: Debris = _add_debris(kind, Vector3(0, 0.6, 27.5))
		_player.teleport(Vector3(0, 0, 24))
		_player.look_yaw = PI
		_player.intent.move = Vector2(0, 1)
		await _ticks(90)
		check(piece.position.z < Arena.HALF_SIZE, "kind %d stays inside, got %s" % [kind, piece.position])
		piece.free()
	var crate: Debris = _add_debris(Debris.Kind.CRATE, Vector3(0, 0.4, 5))
	_player.teleport(Vector3.ZERO)
	await _ticks(60)
	check(crate.position.distance_to(Vector3(0, 0.4, 5)) > 1.0, "pieces on the way are pushed")
	_teardown()


func test_shots_cross_the_crosshair() -> void:
	await _setup()
	_player.look_pitch = 0.05
	_player.teleport(Vector3(0, 0, 18))
	for distance: float in [10.0, 30.0] as Array[float]:
		# Something to aim at, too thin to stop the pieces beside the point.
		var at: Vector3 = CameraRig.aim_origin(_player) + _player.aim_direction() * distance
		var marker: StaticBody3D = StaticBody3D.new()
		var collider: CollisionShape3D = CollisionShape3D.new()
		var sphere: SphereShape3D = SphereShape3D.new()
		sphere.radius = 0.05
		collider.shape = sphere
		marker.add_child(collider)
		marker.position = at
		tree.root.add_child(marker)
		for phase: int in 4:
			var piece: Debris = await _capture(Debris.Kind.CRATE)
			await _ticks(10 + phase * 25)
			_player.intent.launch = true
			await _until(func() -> bool: return piece.state == Debris.State.LAUNCHED, 20)
			_player.intent.launch = false
			var course: Vector3 = piece.linear_velocity.normalized()
			var miss: float = (at - piece.position).cross(course).length()
			check(miss < 0.3, "at %s m, phase %d: misses by %s" % [distance, phase, miss])
			piece.free()
		marker.free()
	_teardown()


func test_does_not_assist_towards_a_hidden_target() -> void:
	await _setup()
	# The stairwell stands between the player and the target.
	_player.teleport(Vector3(-19, 0, -10))
	_player.look_pitch = 0.0
	_player.look_yaw = deg_to_rad(15)
	_add_target(Vector3(-19, 1.5, -24))
	var piece: Debris = await _capture(Debris.Kind.CRATE)
	_player.intent.launch = true
	await _until(func() -> bool: return piece.state == Debris.State.LAUNCHED, 20)
	var seen: Vector3 = CameraRig.aim_point(_player, 60.0, Level.LAYER_WORLD)
	var error: float = rad_to_deg(piece.linear_velocity.angle_to(seen - piece.position))
	check(error < 3.0, "goes to the crosshair, got %s degrees off" % error)
	_teardown()


func test_does_not_launch_while_bursting() -> void:
	await _setup()
	_vortex.overloaded.connect(func(_at: Vector3) -> void: _overloads += 1)
	var launches: Array[Debris] = []
	_vortex.launched.connect(func(piece: Debris) -> void: launches.append(piece))
	for i: int in 6:
		await _capture(Debris.Kind.CAR)
	# physics_frame comes before the nodes of that tick: the next one bursts.
	await _until(func() -> bool: return _vortex.model.overload_progress() > 1.0 - 1.5 / 120.0, 150)
	_player.intent.launch = true
	await _ticks(1)
	_player.intent.launch = false
	check_eq(_overloads, 1, "burst in that tick")
	check_eq(launches.size(), 0, "and nothing was launched")
	_teardown()


func test_scrap_from_an_impact_can_replace_the_emitter() -> void:
	await _setup()
	var spawner: DebrisSpawner = DebrisSpawner.new()
	spawner.arena = _arena
	spawner.player = _player
	spawner.max_count = 0
	tree.root.add_child(spawner)
	spawner.max_count = 2
	var piece: Debris = Debris.create(Debris.Kind.CRATE)
	piece.position = Vector3(0, 3, -20)
	spawner.add_child(piece)
	spawner.spawn_scrap(Vector3(2, 1, 0))
	var seen: Array = []
	piece.impacted.connect(func(emitter: Debris, _target: Node3D, _at: Vector3) -> void:
		spawner.spawn_scrap(Vector3(3, 1, 0))
		spawner.spawn_scrap(Vector3(-3, 1, 0))
		seen.append_array([is_instance_valid(emitter), emitter.is_queued_for_deletion()]))
	await _ticks(1)
	piece.launch(piece.global_transform, Vector3.FORWARD, 10.0)
	await _ticks(40)
	check_eq(seen, [true, true], "alive during the signal, and gone later")
	check(not is_instance_valid(piece), "it was the farthest one")
	check_eq(spawner.get_child_count(), 2, "respects the cap")
	spawner.free()
	_teardown()


## A thin piece can go through a wall. It comes back somewhere else, so that there is
## always something to absorb.
func test_lost_pieces_come_back() -> void:
	await _setup()
	var spawner: DebrisSpawner = DebrisSpawner.new()
	spawner.arena = _arena
	spawner.player = _player
	spawner.max_count = 0
	tree.root.add_child(spawner)
	spawner.max_count = 4
	var kinds: Array[Debris.Kind] = [Debris.Kind.SCRAP, Debris.Kind.CAR, Debris.Kind.BARREL]
	var lost: Array[Debris] = []
	for i: int in 3:
		var piece: Debris = Debris.create(kinds[i])
		# Two beyond the limit, and one under the floor.
		piece.position = [Vector3(33, 1, 0), Vector3(0, 1, -33), Vector3(3, -1.5, 3)][i]
		piece.gravity_scale = 0.0
		spawner.add_child(piece)
		lost.append(piece)
	var held: Debris = Debris.create(Debris.Kind.CRATE)
	held.position = Vector3(0, 1, 33)
	spawner.add_child(held)
	held.capture(Vector3.ZERO)
	await _ticks(60)
	for piece: Debris in lost:
		check(is_instance_valid(piece), "not at once")
	await _ticks(120)
	for piece: Variant in lost:
		check(not is_instance_valid(piece), "gone from there")
	check(is_instance_valid(held), "what is held stays")
	check_eq(spawner.get_child_count(), 4, "as many as before")
	var back: Array[Debris.Kind] = []
	for node: Node in spawner.get_children():
		if node != held:
			back.append((node as Debris).kind)
			check(_arena.is_inside((node as Debris).position), "inside, at %s" % (node as Debris).position)
	back.sort()
	kinds.sort()
	check_eq(back, kinds, "the same things")
	spawner.free()
	_teardown()


## In a real room, with its own idea of what is inside.
func test_pieces_lost_behind_the_wall_of_a_room_come_back() -> void:
	await _setup()
	var room: Reactor = Reactor.new()
	tree.root.add_child(room)
	var spawner: DebrisSpawner = DebrisSpawner.new()
	spawner.arena = room
	spawner.player = _player
	spawner.max_count = 0
	tree.root.add_child(spawner)
	spawner.max_count = 1
	var piece: Debris = Debris.create(Debris.Kind.SCRAP)
	piece.position = Vector3(27, 0.5, 27)
	piece.gravity_scale = 0.0
	spawner.add_child(piece)
	check(not room.is_inside(piece.position), "behind the wall")
	await _ticks(200)
	check_eq(spawner.get_child_count(), 1)
	check(room.is_inside((spawner.get_child(0) as Debris).position), "back in the room")
	spawner.free()
	room.free()
	_teardown()


func test_damage_is_only_for_the_shot() -> void:
	await _setup()
	var piece: Debris = _add_debris(Debris.Kind.CRATE, Vector3(0, 3, -20))
	var seen: Array[float] = []
	piece.impacted.connect(func(emitter: Debris, _target: Node3D, _at: Vector3) -> void:
		seen.append(emitter.damage))
	piece.launch(piece.global_transform, Vector3.FORWARD, 10.0)
	await _ticks(40)
	check_eq(seen, [10.0] as Array[float])
	check_eq(piece.damage, 0.0, "after an impact")
	piece.launch(Transform3D(Basis.IDENTITY, Vector3(0, 40, 0)), Vector3.UP, 10.0)
	await _ticks(185)
	check_eq(piece.damage, 0.0, "after flying for too long")
	_teardown()


func test_spawned_pieces_do_not_touch() -> void:
	await _setup()
	var touching: int = 0
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.collision_mask = Level.LAYER_WORLD | Level.LAYER_BARRIER | Debris.LAYER_DEBRIS
	for round_index: int in 5:
		var spawner: DebrisSpawner = DebrisSpawner.new()
		spawner.arena = _arena
		spawner.player = _player
		spawner.max_count = 80
		tree.root.add_child(spawner)
		await _ticks(1)
		for piece: Debris in Debris.active:
			# Covers the piece whichever way it is turned.
			var cylinder: CylinderShape3D = CylinderShape3D.new()
			cylinder.radius = Vector2(Debris.SIZES[piece.kind].x, Debris.SIZES[piece.kind].z).length() / 2.0
			cylinder.height = 0.4
			query.shape = cylinder
			query.transform.origin = piece.position
			query.exclude = [piece.get_rid()]
			if not _arena.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
				touching += 1
		spawner.free()
	check_eq(touching, 0)
	_teardown()


func test_freed_while_orbiting_or_attracted() -> void:
	await _setup()
	var orbiting: Debris = await _capture(Debris.Kind.CAR)
	var kept: Debris = await _capture(Debris.Kind.CRATE)
	var attracted: Debris = _add_debris(Debris.Kind.CRATE, Vector3(0, 0.4, -8))
	_player.intent.absorb = true
	await _ticks(3)
	orbiting.queue_free()
	attracted.queue_free()
	await _ticks(5)
	check_eq(_vortex.model.load_mass(), kept.mass_value, "no ghost mass")
	check_eq(Debris.active, [kept] as Array[Debris])
	kept.free()
	check_eq(_vortex.model.load_mass(), 0.0, "also with free()")
	_player.intent.launch = true
	await _ticks(5)
	_teardown()


func test_overload_releases_everything_once() -> void:
	await _setup()
	_vortex.overloaded.connect(func(_at: Vector3) -> void: _overloads += 1)
	for i: int in 6:
		await _capture(Debris.Kind.CAR)
	_player.intent.absorb = true
	await _until(func() -> bool: return _overloads > 0, 150)
	check_eq(_vortex.model.load_mass(), 0.0)
	for piece: Debris in Debris.active:
		check_eq(piece.state, Debris.State.LOOSE)
	await _ticks(30)
	check_eq(_vortex.model.load_mass(), 0.0, "does not swallow it all again at once")
	check_eq(_overloads, 1)
	_teardown()


func test_running_pushes_pieces_out_of_the_way() -> void:
	await _setup()
	for kind: int in Debris.Kind.values():
		_player.teleport(Vector3.ZERO)
		var piece: Debris = _add_debris(kind, Vector3(0.1, Debris.SIZES[kind].y / 2.0, -6))
		_player.intent.move = Vector2(0, 1)
		var least: float = await _nearest_while_running(piece)
		check(least > Debris.footprint_radius(kind) + PLAYER_RADIUS,
				"kind %d: %.2f m from its middle" % [kind, least])
		piece.free()
	_teardown()


func test_a_full_vortex_still_pushes_pieces_away() -> void:
	await _setup()
	for i: int in VortexModel.MAX_ITEMS:
		_vortex.call("_capture", _add_debris(Debris.Kind.CRATE, _player.vortex_center() + Vector3(0, 0, 1)))
	var piece: Debris = _add_debris(Debris.Kind.CRATE, Vector3(0.1, 0.375, -3))
	_player.intent.absorb = true
	_player.intent.move = Vector2(0, 1)
	var least: float = await _nearest_while_running(piece)
	check_eq(piece.state, Debris.State.LOOSE, "there is no room for it")
	check(least > Debris.footprint_radius(Debris.Kind.CRATE) + PLAYER_RADIUS, "%.2f m from its middle" % least)
	_teardown()


func test_shield_spends_the_lightest() -> void:
	await _setup()
	check(not _vortex.try_shield(), "nothing to spend")
	var car: Debris = await _capture(Debris.Kind.CAR)
	var crate: Debris = await _capture(Debris.Kind.CRATE)
	var shields: Array[Vector3] = []
	_vortex.shielded.connect(func(at: Vector3) -> void: shields.append(at))
	var expected: Vector3 = crate.global_position
	check(_vortex.try_shield(), "stops the hit")
	check_eq(shields, [expected] as Array[Vector3])
	check_eq(_vortex.model.load_mass(), car.mass_value)
	await _ticks(2)
	check(not is_instance_valid(crate), "the piece is destroyed")
	_teardown()


func test_spawner_fills_up_away_from_the_player() -> void:
	await _setup()
	var spawner: DebrisSpawner = DebrisSpawner.new()
	spawner.arena = _arena
	spawner.player = _player
	spawner.max_count = 30
	tree.root.add_child(spawner)
	check_eq(spawner.get_child_count(), 30, "starts full")
	for piece: Debris in Debris.active:
		check(Vector2(piece.position.x, piece.position.z).length() >= 6.0, "not on top of the player")
	for i: int in 5:
		spawner.get_child(i).queue_free()
	await _ticks(100)
	check_eq(spawner.get_child_count(), 30, "refilled")
	spawner.spawn_scrap(Vector3(1, 3, 1))
	await _ticks(2)
	check_eq(spawner.get_child_count(), 30, "scrap replaces another piece")
	var scrap: Debris = spawner.get_child(29)
	check_eq(scrap.mass_value, 4.0)
	check(scrap.position.distance_to(Vector3(1, 3, 1)) < 1.0, "right where it was asked")
	spawner.free()
	check_eq(Debris.active.size(), 0)
	_teardown()


func test_the_bot_absorbs_and_launches() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	var player: Player = main.get_node("World/Player")
	var vortex: Vortex = main.get_node("World/Vortex")
	var counts: Array[int] = [0, 0]
	vortex.absorbed.connect(func(_piece: Debris) -> void: counts[0] += 1)
	vortex.launched.connect(func(_piece: Debris) -> void: counts[1] += 1)
	var bot: BotInput = BotInput.new()
	bot.player = player
	bot.vortex = vortex
	# Replaces the desktop input that main creates.
	main.set("_input_source", bot)
	main.add_child(bot)
	main.call("start_endless")
	await _ticks(900)
	check(counts[0] >= 8, "absorbed %d pieces in 15 s" % counts[0])
	check(counts[1] >= 5, "launched %d pieces in 15 s" % counts[1])
	main.free()


func _setup() -> void:
	_arena = Arena.new()
	_player = Player.new()
	_vortex = Vortex.new()
	_vortex.player = _player
	_vortex.target_provider = func() -> Array[Node3D]: return _targets
	tree.root.add_child(_arena)
	tree.root.add_child(_player)
	tree.root.add_child(_vortex)
	await _ticks(5)
	_player.teleport(Vector3.ZERO)


func _teardown() -> void:
	_vortex.free()
	for piece: Debris in Debris.active.duplicate() as Array[Debris]:
		piece.free()
	for target: Node3D in _targets:
		target.free()
	_targets.clear()
	_player.free()
	_arena.free()


func _add_debris(kind: Debris.Kind, at: Vector3) -> Debris:
	var piece: Debris = Debris.create(kind)
	piece.position = at
	tree.root.add_child(piece)
	return piece


## Puts a piece next to the player and waits until it orbits.
func _capture(kind: Debris.Kind) -> Debris:
	var piece: Debris = _add_debris(kind, _player.position + CENTER_HEIGHT + Vector3(0, 0, 2.2))
	_player.intent.absorb = true
	await _until(func() -> bool: return piece.state == Debris.State.ORBITING, 60)
	_player.intent.absorb = false
	return piece


## Seen from above, over a second and a half.
func _nearest_while_running(piece: Debris) -> float:
	var least: float = INF
	for i: int in 90:
		await tree.physics_frame
		var offset: Vector3 = piece.global_position - _player.global_position
		least = minf(least, Vector2(offset.x, offset.z).length())
	return least


func _add_target(at: Vector3) -> CharacterBody3D:
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = 0.6
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = sphere
	var body: CharacterBody3D = CharacterBody3D.new()
	body.collision_layer = Debris.LAYER_TARGET
	body.collision_mask = 0
	body.position = at
	body.add_child(collider)
	tree.root.add_child(body)
	_targets.append(body)
	return body


func _on_impacted(_piece: Debris, target: Node3D, _at: Vector3) -> void:
	_impacts.append(target)


func _until(condition: Callable, max_ticks: int) -> void:
	for i: int in max_ticks:
		if condition.call():
			return
		await tree.physics_frame


func _ticks(count: int) -> void:
	for i: int in count:
		await tree.physics_frame
	await tree.process_frame

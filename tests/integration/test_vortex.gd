extends TestCase

const CENTER_HEIGHT: Vector3 = Vector3(0, 1.4, 0)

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
	check(rad_to_deg(piece.linear_velocity.angle_to(_player.aim_direction())) < 6.0, "towards the aim")
	check_near(piece.damage, 6.0 * 2.0 * 1.06, 0.001)
	check_eq(_vortex.model.load_mass(), 0.0)
	_teardown()


func test_hits_a_target_inside_the_cone() -> void:
	await _setup()
	_player.look_pitch = 0.0
	for degrees: float in [-17.0, 17.0] as Array[float]:
		var direction: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(degrees))
		var target: Node3D = _add_target(direction * 14.0 + Vector3.UP * 3.0)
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

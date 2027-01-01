extends StationCase
## Whoever falls between solid things and gets caught, comes out; and nobody else is moved.

const GAP: float = 0.72


## Walks towards somewhere, whichever way they look.
class Hand extends InputSource:
	var way: Vector3 = Vector3.ZERO
	var player: Player

	func poll(_delta: float) -> PlayerIntent:
		var intent: PlayerIntent = PlayerIntent.new()
		var local: Vector3 = way.rotated(Vector3.UP, -player.look_yaw)
		intent.move = Vector2(local.x, -local.z)
		return intent


var _wedges: int = 0


func _open_place(place: StringName = &"reactor") -> void:
	await _setup(place)
	_session.is_harmless = true
	_session.spawner.set_physics_process(false)
	_session.director.set("_to_spawn", 0)
	_calm_enemy()
	_wedges = 0
	_player.wedged.connect(func() -> void: _wedges += 1)


## Two low things with that much between them, one lower than the other (on two alike they stand), over a free place of the floor. Returns its middle.
func _trap(gap: float, low: float = 0.55, tall: float = 0.9) -> Vector3:
	var at: Vector3 = _session.ground().nearest(Station.middle_of(_session.ground()))
	for side: float in [-1.0, 1.0] as Array[float]:
		var body: StaticBody3D = StaticBody3D.new()
		body.collision_layer = Level.LAYER_WORLD
		var high: float = tall if side < 0.0 else low
		var shape: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(0.6, high, 2.0)
		shape.shape = box
		body.add_child(shape)
		body.position = at + Vector3(side * (gap + box.size.x) / 2.0, high / 2.0, 0.0)
		_session.arena.add_child(body)
	return at


func test_who_is_caught_comes_out() -> void:
	await _open_place()
	var at: Vector3 = _trap(GAP)
	await _ticks(3)
	_player.teleport(at + Vector3.UP * 3.0)
	await _ticks(50)
	check(not _player.is_on_floor() and _player.global_position.y > 0.1, "it is a trap: %s" % _player.global_position)
	var rig: CameraRig = _main.find_children("*", "CameraRig", true, false)[0]
	var before: Vector3 = rig.camera.global_position
	var eye: float = _player.eye_y
	var fastest: float = 0.0
	var deepest: float = 0.0
	for i: int in 120:
		await tree.physics_frame
		rig._process(0.0)
		fastest = maxf(fastest, rig.camera.global_position.distance_to(before))
		fastest = maxf(fastest, absf(_player.eye_y - eye))
		before = rig.camera.global_position
		eye = _player.eye_y
		deepest = minf(deepest, _player.velocity.y)
	check(_wedges == 1, "once: %d" % _wedges)
	check(_player.is_on_floor(), "on the floor, at %s" % _player.global_position)
	check(_session.ground().is_free(_player.global_position) and _flat(_player.global_position, at) < 4.0, "beside it: %s" % _player.global_position)
	check(fastest < 0.45, "the camera does not jump: %.2f m in a tick" % fastest)
	check(deepest > -Player.FALL_SPEED, "the fall does not add up: %.1f" % deepest)
	await _teardown()


func test_the_fall_has_a_limit() -> void:
	await _open_place()
	_session.arena.process_mode = Node.PROCESS_MODE_DISABLED
	_player.collision_mask = 0
	_player.teleport(Vector3.UP * 400.0)
	await _ticks(400)
	check_near(_player.velocity.y, -Player.FALL_SPEED, 0.01)
	check(_wedges == 0, "who falls for real is left alone")
	await _teardown()


## With the least weight, at the top of a leap, held up in every kind of zone, carried, on something low and against a wall.
func test_nobody_else_is_moved() -> void:
	await _open_place()
	var at: Vector3 = _session.ground().nearest(Station.middle_of(_session.ground()))
	for weight: float in [0.4 * Beach.GRAVITY, 0.4, 1.0, 2.4] as Array[float]:
		for up: float in [0.0, 3.0, 6.5] as Array[float]:
			_player.teleport(at + Vector3.UP * 2.0)
			_player.velocity.y = up
			for i: int in 300:
				_player.weight = weight
				await tree.physics_frame
			check(_wedges == 0, "falls with weight %.1f from a speed of %.1f" % [weight, up])
	for hold: float in [0.3, 4.5] as Array[float]:
		for i: int in 150:
			_player.lift = GravityField.held_speed(_player.velocity.y, _player.global_position.y - at.y, hold, 1.0, i / 60.0, 1.0 / 60.0)
			await tree.physics_frame
		check(_wedges == 0 and _player.global_position.y > at.y + hold - 0.4, "held at %.1f" % hold)
	_player.is_carried = true
	_player.global_position = at + Vector3.UP * 3.0
	await _ticks(90)
	check(_wedges == 0 and is_equal_approx(_player.global_position.y, at.y + 3.0), "carried, and still")
	_player.is_carried = false
	await _ticks(90)
	check(_wedges == 0 and _player.is_on_floor(), "let go")
	tree.paused = true
	_player.teleport(at + Vector3.UP * 3.0)
	for i: int in 90:
		await tree.physics_frame
	tree.paused = false
	await _ticks(90)
	check(_wedges == 0, "in a pause")
	await _teardown()


func test_a_ride_takes_over_from_it() -> void:
	await _open_place()
	var at: Vector3 = _session.ground().nearest(Station.middle_of(_session.ground()))
	_player.come_out(at + Vector3.RIGHT * 2.0)
	await _ticks(5)
	_player.is_carried = true
	_player.global_position = at + Vector3.UP * 2.0
	await _ticks(60)
	check(is_equal_approx(_player.global_position.y, at.y + 2.0), "it goes no further")
	_player.is_carried = false
	_player.come_out(at + Vector3.RIGHT * 2.0)
	_player.teleport(at)
	await _ticks(30)
	check(_flat(_player.global_position, at) < 0.05, "nor after a teleport")
	await _teardown()


func test_enemies_come_out_too() -> void:
	await _open_place()
	for kind: StringName in [&"walker", &"hunter"] as Array[StringName]:
		var radius: float = 0.0
		var enemy: Enemy = _session.spawn_enemy(kind, Vector3.UP * 3.0)
		for shape: Node in enemy.find_children("*", "CollisionShape3D", false, false):
			if (shape as CollisionShape3D).shape is SphereShape3D:
				radius = ((shape as CollisionShape3D).shape as SphereShape3D).radius
			elif (shape as CollisionShape3D).shape is CapsuleShape3D:
				radius = ((shape as CollisionShape3D).shape as CapsuleShape3D).radius
		check(radius > 0.0, "the shape of %s" % kind)
		var at: Vector3 = _trap(radius * 1.76, radius * 0.7, 4.0)
		await _ticks(3)
		enemy.global_position = at + Vector3.UP * 5.0
		_player.teleport(_session.ground().nearest(at + Vector3.BACK * 6.0))
		var was_caught: bool = false
		for i: int in 120:
			await tree.physics_frame
			was_caught = was_caught or enemy._wedged_time > 0.3 and _flat(enemy.global_position, at) < 0.5
		check(was_caught, "%s is caught: state %s at %s" % [kind, enemy.get("state"), enemy.global_position - at])
		await _ticks(240)
		check(enemy.get("state") != 0, "%s gets to the floor: %s" % [kind, enemy.global_position - at])
		_session.enemies.erase(enemy)
		enemy.free()
		for body: Node in _session.arena.get_children():
			if body is StaticBody3D and body.scene_file_path.is_empty() and body.name.begins_with("@StaticBody3D"):
				body.free()
	await _teardown()


## Up the first column of the hangar and out of it, towards the crate, the drum and the case: whoever came down between the
## last two stayed there.
func test_nothing_catches_who_leaves_the_column_of_the_hangar() -> void:
	await _open_place(&"hangar")
	var hand: Hand = Hand.new()
	hand.player = _player
	_main.add_child(hand)
	_main.set("_input_source", hand)
	# Which of them are there depends on where the generator is.
	var its: Dictionary = (_session.arena as Level).gravity(&"")[0]
	var zone: GravityZone = GravityZone.new(its["kind"], its["radius"], its["height"])
	zone.session = _session
	zone.position = its["at"]
	_session.arena.add_child(zone)
	for d: int in 24:
		_player.teleport(zone.global_position + Vector3(0.0, 0.05, 2.0))
		hand.way = Vector3.FORWARD
		await _ticks(14)
		hand.way = Vector3.ZERO
		await _ticks(150)
		hand.way = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(20.0 + d))
		await _ticks(130)
		check(_wedges == 0, "caught at %s, going at %d degrees" % [_player.global_position, 20 + d])
		_wedges = 0
	await _teardown()

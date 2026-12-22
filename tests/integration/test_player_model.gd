extends TestCase
## What is seen of the character and of the debris.

var _floor: StaticBody3D
var _player: Player
var _model: PlayerModel
var _toes: Array[BoneAttachment3D] = []


## Half the time that a foot is on the floor, it slides less than this part of the speed.
func test_the_feet_do_not_slide() -> void:
	await _setup()
	for way: Vector2 in [Vector2(0, 0.25), Vector2(0, 0.6), Vector2(0, 1), Vector2(1, 0), Vector2(-0.7, -0.7)] as Array[Vector2]:
		for absorbs: bool in [false, true] as Array[bool]:
			_player.intent.move = way
			_player.intent.absorb = absorbs
			await _frames(45)
			var slides: Array[float] = await _slides()
			@warning_ignore("integer_division")
			var usual: float = slides[slides.size() / 2]
			var speed: float = _player.velocity.length()
			check(usual < speed * 0.12 + 0.1, "%s, absorbing %s: slides at %.2f of %.1f m/s" % [
					way, absorbs, usual, speed])
	_teardown()


func test_control_does_not_wait_for_the_animation() -> void:
	await _setup()
	_player.intent.move = Vector2(0, 1)
	await _frames(30)
	_player.intent.move = Vector2(0, -1)
	await _frames(13)
	check(_player.velocity.z > 8.9, "turns around in 0.2 s, got %s" % _player.velocity)
	_teardown()


func test_the_arm_goes_to_the_aim_whatever_the_legs_do() -> void:
	await _setup()
	var hand: BoneAttachment3D = _follow_bone("cannon.R")
	var shoulder: BoneAttachment3D = _follow_bone("upper_arm.R")
	for yaw: float in [0.0, 2.0] as Array[float]:
		for pitch: float in [-0.5, 0.3] as Array[float]:
			for way: Vector2 in [Vector2.ZERO, Vector2(0, 1), Vector2(1, 0), Vector2(0, -1)] as Array[Vector2]:
				_player.look_yaw = yaw
				_player.look_pitch = pitch
				_player.intent.move = way
				await _frames(40)
				_player.show_launch()
				# The recoil is over, and the arm still up.
				await _frames(30)
				var arm: Vector3 = hand.global_position - shoulder.global_position
				var off: float = rad_to_deg(arm.angle_to(_player.aim_direction()))
				check(off < 12.0, "yaw %.1f, pitch %.1f, moving %s: %.0f degrees off" % [yaw, pitch, way, off])
	_teardown()


func test_standing_it_ends_up_looking_where_the_player_does() -> void:
	await _setup()
	_player.intent.move = Vector2(0, -1)
	await _frames(30)
	check(absf(angle_difference(_model.rotation.y, PI)) < 0.1, "runs back facing back")
	_player.intent.move = Vector2.ZERO
	await _frames(90)
	check(absf(_model.rotation.y) < PlayerModel.STANDING_TWIST, "and turns again, got %.2f" % _model.rotation.y)
	_player.look_yaw = 2.0
	_player.teleport(Vector3.ZERO)
	check_near(_model.rotation.y, 2.0, 0.001, "at once after a teleport")
	_teardown()


func test_without_the_glove_nothing_shines_nor_aims() -> void:
	await _setup()
	var cuff: MeshInstance3D = _model.get("_cuff")
	check(cuff.is_visible_in_tree(), "it is there")
	_player.has_glove = false
	_player.intent.absorb = true
	_player.show_launch()
	await _frames(30)
	check(not cuff.is_visible_in_tree(), "gone")
	check(not (_model.get("_light") as Light3D).is_visible_in_tree(), "and its light")
	check_near(_model.get("_aim") as float, 0.0, 0.01, "the arm stays down")
	_player.has_glove = true
	check(cuff.is_visible_in_tree(), "back again")
	_teardown()


func test_the_glove_tells_the_load_and_the_overload() -> void:
	await _setup()
	var glow: StandardMaterial3D = _model.get("_cuff_material")
	var reduced: bool = Settings.data.reduce_flashes
	_player.show_load(0.0, 0.0)
	await _frames(40)
	var calm: Color = glow.emission
	_player.show_load(1.0, 0.0)
	await _frames(40)
	var full: Color = glow.emission
	check(calm.b > calm.r and full.r > full.g * 2.0 and full.b > 0.8, "from cyan %s to pink %s" % [calm, full])
	for soft: bool in [false, true] as Array[bool]:
		Settings.data.reduce_flashes = soft
		_player.show_load(1.2, 1.0)
		await _frames(40)
		var beats: int = 0
		var last: float = glow.emission_energy_multiplier
		var rising: bool = false
		for frame: int in 120:
			await _frames(1)
			var now: float = glow.emission_energy_multiplier
			if now > last + 0.01 and not rising:
				beats += 1
				rising = true
			elif now < last - 0.01:
				rising = false
			last = now
		# Three flashes a second is the limit.
		check(beats <= 1 if soft else (beats >= 4 and beats <= 6), "%d beats in 2 s, soft %s" % [beats, soft])
	Settings.data.reduce_flashes = reduced
	_teardown()


func test_every_model_of_debris_fits_its_kind() -> void:
	var seen: Dictionary[Debris.Kind, int] = {}
	for index: int in Debris.VARIANTS.size():
		var kind: Debris.Kind = Debris.VARIANTS[index]["kind"]
		var piece: Debris = Debris.create(kind, index)
		var limit: Vector3 = Debris.SIZES[kind] + Vector3.ONE * 0.01
		check(piece.size.x <= limit.x and piece.size.y <= limit.y and piece.size.z <= limit.z,
				"%s: %s is within %s" % [Debris.VARIANTS[index]["model"], piece.size, limit])
		check_eq(piece.mass_value, Debris.MASSES[kind])
		seen[kind] = seen.get(kind, 0) + 1
		piece.free()
	check_eq(seen.size(), Debris.Kind.size(), "all the kinds")
	check(seen.values().min() >= 2, "each with more than one model")


func test_all_the_debris_is_drawn_in_a_few_calls() -> void:
	var view: DebrisView = DebrisView.new()
	tree.root.add_child(view)
	var pieces: Array[Debris] = []
	for i: int in 40:
		pieces.append(Debris.create((i % Debris.Kind.size()) as Debris.Kind))
		pieces[i].position = Vector3(i * 3.0, 0.5, 0)
		tree.root.add_child(pieces[i])
	await _frames(2)
	var groups: int = 0
	var drawn: int = 0
	for node: Node in view.get_children():
		var group: MultiMesh = (node as MultiMeshInstance3D).multimesh
		groups += 1
		if group.use_custom_data:
			drawn += group.visible_instance_count
	check_eq(drawn, 40, "all of them")
	check(groups <= 17, "%d draw calls at most" % groups)
	pieces[7].free()
	await _frames(2)
	check_eq((view.get("_models") as Array[MultiMesh]).reduce(
			func(sum: int, group: MultiMesh) -> int: return sum + group.visible_instance_count, 0), 39)
	for piece: Debris in Debris.active.duplicate() as Array[Debris]:
		piece.free()
	view.free()


## How fast each foot moves over the floor while it is on it, from least to most.
func _slides() -> Array[float]:
	var rows: Array[Vector2] = []
	var last: Array[Vector3] = [_toes[0].global_position, _toes[1].global_position]
	for frame: int in 50:
		await _frames(1)
		for i: int in 2:
			var now: Vector3 = _toes[i].global_position
			rows.append(Vector2(now.y, Vector2(now.x - last[i].x, now.z - last[i].z).length() * 60.0))
			last[i] = now
	var lowest: float = rows.reduce(func(least: float, row: Vector2) -> float: return minf(least, row.x), INF)
	var slides: Array[float] = []
	for row: Vector2 in rows:
		if row.x < lowest + 0.03:
			slides.append(row.y)
	slides.sort()
	return slides


func _follow_bone(bone: String) -> BoneAttachment3D:
	var skeleton: Skeleton3D = _model.get_node("Robot").get_node(PlayerModel.SKELETON)
	var follower: BoneAttachment3D = BoneAttachment3D.new()
	follower.bone_name = bone
	skeleton.add_child(follower)
	return follower


func _setup() -> void:
	_floor = StaticBody3D.new()
	_floor.collision_layer = Arena.LAYER_WORLD
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = WorldBoundaryShape3D.new()
	_floor.add_child(collider)
	tree.root.add_child(_floor)
	_player = Player.new()
	tree.root.add_child(_player)
	_model = _player.get("_body")
	_toes = [_follow_bone("toe.L"), _follow_bone("toe.R")]
	await _frames(5)


func _teardown() -> void:
	_player.free()
	_floor.free()


## With the same number of ticks and of frames.
func _frames(count: int) -> void:
	for i: int in count:
		await tree.physics_frame
		await tree.process_frame


func test_a_blow_burns_and_goes_and_death_does_not_stay() -> void:
	await _setup()
	var reduced: bool = Settings.data.reduce_flashes
	var lamp: StandardMaterial3D = (_model.get("_lamps") as Array[StandardMaterial3D])[0]
	var calm: Color = lamp.emission
	var white: Color = lamp.albedo_color
	for reduced_flashes: bool in [true, false] as Array[bool]:
		Settings.data.reduce_flashes = reduced_flashes
		_player.show_hurt(Vector3(0, 0, -3))
		await _frames(3)
		check(lamp.albedo_color.r > lamp.albedo_color.g * 3.0, "turns red, got %s" % lamp.albedo_color)
		check_eq(lamp.emission.r > calm.r + 0.05, not reduced_flashes, "shines unless reduced, got %s" % lamp.emission)
		await _frames(60)
		check(lamp.emission.is_equal_approx(calm) and lamp.albedo_color.is_equal_approx(white), "and it goes")
	# Hit on every frame, which the game never does.
	var rises: int = 0
	var last: Color = lamp.albedo_color
	for frame: int in 120:
		_player.show_hurt(Vector3(0, 0, -3))
		await _frames(1)
		rises += int(last.g - lamp.albedo_color.g > 0.1)
		last = lamp.albedo_color
	check(rises >= 3 and rises <= 5, "two flashes a second at most, got %d in 2 s" % rises)
	_player.show_swallowed(0.8, Vector3(0, 2, -1))
	await _frames(10)
	_player.show_swallowed(0.0, Vector3.ZERO)
	await _frames(60)
	check_near(_model.global_position.distance_to(_player.global_position), 0.0, 0.01, "back on its feet")
	check(_model.scale.is_equal_approx(Vector3.ONE), "and whole, got %s" % _model.scale)
	Settings.data.reduce_flashes = reduced
	_teardown()

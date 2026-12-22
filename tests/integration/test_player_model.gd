extends TestCase
## What is seen of the character and of the debris.

## Remembers what it drew in the last frame.
class RecordedView extends DebrisView:
	var drawn: Array[Array] = []


	func _process(delta: float) -> void:
		drawn.clear()
		super(delta)


	func _draw(model: int, index: int, at: Transform3D, data: Color) -> void:
		drawn.append([model, at, data])
		super(model, index, at, data)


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


## Backing away while it shoots, swaying the aim across the exact opposite of the course.
func test_nothing_snaps_while_retreating_and_shooting() -> void:
	await _setup()
	var bones: Array[BoneAttachment3D] = [_follow_bone("neck.001"), _follow_bone("chest")]
	for course: int in 8:
		var angle: float = course * TAU / 8.0
		_player.look_yaw = 0.0
		_player.teleport(Vector3.ZERO)
		var last: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
		var worst: Array[float] = [0.0, 0.0]
		var turned: float = 0.0
		var facing: float = _model.rotation.y
		for frame: int in 240:
			_player.look_yaw = 0.35 * sin(frame * 0.07)
			_player.intent.move = Vector2(sin(angle), cos(angle)).rotated(_player.look_yaw)
			_player.intent.absorb = frame > 150 and frame < 190
			# One shot each 1.2 s: the arm comes down in between.
			if frame % 72 == 20:
				_player.show_launch()
			await _frames(1)
			for i: int in 2:
				var now: Vector3 = bones[i].global_basis.z.normalized()
				if frame > 1:
					worst[i] = maxf(worst[i], rad_to_deg(now.angle_to(last[i])))
				last[i] = now
			if frame > 60:
				turned += absf(angle_difference(facing, _model.rotation.y))
			facing = _model.rotation.y
			# The about-face of the first shot is over. From here on it only retreats.
			if frame == 60:
				check(worst[0] < 12.0 and worst[1] < 23.0, "course %d, turning around: the neck %.0f and the chest %.0f degrees" % [
						rad_to_deg(angle), worst[0], worst[1]])
				worst = [0.0, 0.0]
		check(worst[0] < 12.0 and worst[1] < 18.0, "course %d: the neck turns %.0f and the chest %.0f degrees in a frame" % [
				rad_to_deg(angle), worst[0], worst[1]])
		# The sway itself is a bit over 4 rad.
		check(turned < 7.0, "course %d: the legs keep their way, they turned %.1f rad" % [rad_to_deg(angle), turned])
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
	var cuff: MeshInstance3D = (_model.get("_glove") as Node3D).get_child(0)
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


## With it, that forearm is much thicker than the other. Without it, much thinner.
func test_the_glove_changes_the_silhouette() -> void:
	await _setup()
	var glove: Gauntlet = _model.get("_glove")
	var triangles: int = TriangleCount.whole(glove)
	check(triangles > 600 and triangles <= 1800, "%d triangles" % triangles)
	var width: float = (glove.get_child(0) as MeshInstance3D).get_aabb().size.x * PlayerModel.SCALE
	# The forearm of the robot is 0.22 m wide.
	check(width > 0.4, "%.2f m wide" % width)
	var pose: PlayerModel.Pose = _model.get("_pose")
	check_near(pose.bareness, 0.0, 0.001)
	_player.has_glove = false
	check_near(pose.bareness, 1.0, 0.001)
	check_eq(TriangleCount.whole(glove), 0, "nothing of it")
	_teardown()


func test_a_teleport_leaves_nothing_from_before() -> void:
	await _setup()
	_player.intent.move = Vector2(0.3, -1)
	_player.intent.absorb = true
	_player.show_launch()
	_player.show_hurt(Vector3(0, 0, -3))
	await _frames(12)
	_player.intent = PlayerIntent.new()
	_player.teleport(Vector3(5, 0, 5))
	for value: StringName in [&"_aim", &"_charge", &"_run", &"_move", &"_hurt", &"_kick", &"_twist", &"_aim_time", &"_speed"] as Array[StringName]:
		check_near(_model.get(value) as float, 0.0, 0.0001, value)
	var pose: PlayerModel.Pose = _model.get("_pose")
	check_near(absf(pose.waist) + absf(pose.neck) + pose.recoil + pose.hurt, 0.0, 0.0001, "the pose")
	_teardown()


func test_the_glove_tells_the_load_and_the_overload() -> void:
	await _setup()
	var glow: StandardMaterial3D = (_model.get("_glove") as Gauntlet).glow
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


func test_all_the_debris_is_drawn_and_costs_little() -> void:
	var view: DebrisView = DebrisView.new()
	tree.root.add_child(view)
	var eye: Camera3D = Camera3D.new()
	tree.root.add_child(eye)
	eye.make_current()
	# As in a fight: 24 around the vortex, and the rest over the floor.
	for i: int in 40:
		var piece: Debris = Debris.create([0, 1, 0, 2, 0, 1, 3, 0][i % 8] as Debris.Kind)
		piece.position = Vector3(i % 6 - 3.0, 0.5, -5.0) if i < 24 else Vector3(i - 32.0, 0.5, -20.0)
		tree.root.add_child(piece)
	await _frames(2)
	var calls: int = 0
	for node: Node in view.get_children():
		calls += int(TriangleCount.instances((node as MultiMeshInstance3D).multimesh) > 0)
	check(calls <= 31, "%d draw calls" % calls)
	check_eq(_drawn_pieces(view), 40, "all of them")
	var triangles: int = TriangleCount.whole(view)
	check(triangles > 4000 and triangles <= 12000, "%d triangles with their shadows" % triangles)
	Debris.active[7].free()
	await _frames(2)
	check_eq(_drawn_pieces(view), 39)
	_free_debris()
	eye.free()
	view.free()


## The model of each piece is where its body is, whatever happens to it: loose, in orbit
## and flying, through the real vortex.
func test_every_piece_is_drawn_where_its_body_is() -> void:
	await _setup()
	var view: RecordedView = RecordedView.new()
	tree.root.add_child(view)
	var vortex: Vortex = Vortex.new()
	vortex.player = _player
	tree.root.add_child(vortex)
	for i: int in 6:
		var piece: Debris = Debris.create((i % 5) as Debris.Kind)
		piece.position = Vector3(i * 1.6 - 4.0, 1.0, -4.5)
		piece.rotation = Vector3(i, i * 0.7, 0)
		tree.root.add_child(piece)
	await _frames(5)
	_check_places(view, Debris.State.LOOSE, 0.0)
	_player.intent.absorb = true
	await _frames(120)
	_player.intent.absorb = false
	await _frames(20)
	check(vortex.model.item_ids().size() >= 4, "some in orbit")
	_check_places(view, Debris.State.ORBITING, 1.0)
	_player.intent.launch = true
	await _frames(1)
	_player.intent.launch = false
	await _frames(12)
	_check_places(view, Debris.State.LAUNCHED, 0.0)
	vortex.free()
	_free_debris()
	view.free()
	_teardown()


## The robot is told everything by the real game.
func test_the_game_tells_the_robot_what_happens() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	await _frames(4)
	var player: Player = main.get_node("World/Player")
	var vortex: Vortex = main.get_node("World/Vortex")
	var session: GameSession = main.get_node("World/GameSession")
	var model: PlayerModel = player.get("_body")
	session.is_waiting = true
	session.is_harmless = false
	check(not model.get("_is_absorbing") as bool, "at rest")
	var input: PlayerIntent = PlayerIntent.new()
	player.intent = input
	main.set_physics_process(false)
	for node: Node in main.find_children("*", "", true, false):
		if node is TouchInput or node is DesktopInput or node is BotInput:
			node.process_mode = Node.PROCESS_MODE_DISABLED
	var piece: Debris = Debris.create(Debris.Kind.CAR)
	piece.position = player.vortex_center() + Vector3(0, 0, -1.5)
	main.get_node("World/DebrisSpawner").add_child(piece)
	input.absorb = true
	await _frames(20)
	check(model.get("_is_absorbing") as bool, "absorbs")
	check_near(model.load_ratio, vortex.model.load_ratio(), 0.001, "the load")
	check(model.load_ratio > 0.0, "something in it")
	input.absorb = false
	input.launch = true
	await _frames(1)
	input.launch = false
	check(model.get("_aim_time") as float > 0.0, "launches")
	await _frames(4)
	session.call("_hurt", 10.0, GameSession.HurtCause.SHOT, player.global_position + Vector3(0, 0, -5))
	check(model.get("_hurt") as float > 0.9, "is hurt")
	main.free()


## Backwards, the knees go before the body as when running forwards, but the cycle turns
## the other way; and dying, the robot is off its feet.
func test_the_poses_of_the_backwards_run_and_of_death() -> void:
	await _setup()
	_player.intent.absorb = true
	_player.intent.move = Vector2(0, -1)
	await _frames(40)
	check(absf(angle_difference(_model.rotation.y, 0.0)) < 0.15, "still faces the aim, got %.2f" % _model.rotation.y)
	# The foot that is on the floor goes forwards under a body that goes back.
	var forwards: int = 0
	var standing_on: int = 0
	var last: Array[Vector3] = [_toes[0].global_position, _toes[1].global_position]
	for frame: int in 40:
		await _frames(1)
		var low: int = 0 if _toes[0].global_position.y < _toes[1].global_position.y else 1
		var step: float = _toes[low].global_position.z - last[low].z - _player.velocity.z / 60.0
		if _toes[low].global_position.y < 0.05:
			standing_on += 1
			forwards += int(step < 0.0)
		last = [_toes[0].global_position, _toes[1].global_position]
	check(standing_on > 8 and forwards >= standing_on * 0.9, "the feet push the right way, %d of %d" % [
			forwards, standing_on])
	_player.intent = PlayerIntent.new()
	await _frames(60)
	var standing: float = minf(_toes[0].global_position.y, _toes[1].global_position.y)
	for frame: int in 30:
		_player.show_swallowed(frame / 60.0, _player.position + Vector3(0, 2.0, -1.0))
		await _frames(1)
	check(minf(_toes[0].global_position.y, _toes[1].global_position.y) > standing + 0.15, "off the floor")
	check(_model.rotation.x < -0.2, "falls into it, got %.2f" % _model.rotation.x)
	_teardown()


func _check_places(view: RecordedView, state: Debris.State, in_orbit: float) -> void:
	var checked: int = 0
	# The last frame was drawn before the last tick.
	view._process(0.0)
	for piece: Debris in Debris.active:
		if piece.state != state:
			continue
		checked += 1
		var wanted: Transform3D = piece.get_global_transform_interpolated()
		wanted.basis = wanted.basis.scaled_local(Vector3.ONE * piece.visual_scale)
		wanted = wanted * piece.placement()
		var closest: float = INF
		var data: Color = Color.BLACK
		for spot: Array in view.drawn:
			if spot[0] as int % Debris.VARIANTS.size() != piece.variant:
				continue
			var at: Transform3D = spot[1]
			var off: float = at.origin.distance_to(wanted.origin) + at.basis.x.distance_to(wanted.basis.x) \
					+ at.basis.y.distance_to(wanted.basis.y)
			if off < closest:
				closest = off
				data = spot[2]
		check(closest < 0.02, "state %d: drawn %.3f away" % [state, closest])
		check_near(data.r, in_orbit, 0.001, "state %d: whether it thins out" % state)
		check_near(data.g, piece.glow, 0.01, "state %d: its glow" % state)
	check(checked > 0, "some in state %d" % state)


func _drawn_pieces(view: DebrisView) -> int:
	var sum: int = 0
	for group: MultiMesh in view.get("_models") as Array[MultiMesh]:
		sum += group.visible_instance_count
	return sum


func _free_debris() -> void:
	for piece: Debris in Debris.active.duplicate() as Array[Debris]:
		piece.free()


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

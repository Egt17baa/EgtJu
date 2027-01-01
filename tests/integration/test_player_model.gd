extends TestCase
## What is seen of the character and of the debris.

## By kind, in metres, how large the bodies of the first debris were: see _mean_radius().
const HIT_RADII: Array[float] = [0.477, 0.387, 0.607, 0.779, 0.336]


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
	# It is what is looked at the most: as many as a small enemy, and fewer from far away.
	check(triangles > 3000 and triangles <= 14000, "%d triangles" % triangles)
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
	check_near(absf(pose.waist) + absf(pose.neck) + pose.recoil + pose.flinch.length(), 0.0, 0.0001, "the pose")
	_teardown()


## Whenever the second blow comes, and from the other side.
func test_blows_in_a_row_do_not_snap() -> void:
	await _setup()
	var chest: BoneAttachment3D = _follow_bone("chest")
	for wait: int in [3, 6, 10, 15, 20, 26] as Array[int]:
		for second: Vector3 in [Vector3(0, 0, 3), Vector3(3, 0, 0), Vector3(0, 0, -3)] as Array[Vector3]:
			_player.teleport(Vector3.ZERO)
			await _frames(30)
			var last: Basis = chest.global_basis.orthonormalized()
			var place: Vector3 = chest.global_position
			var worst: float = 0.0
			var jump: float = 0.0
			var bent: float = 0.0
			var calm: Basis = last
			_player.show_hurt(Vector3(0, 0, -3))
			for frame: int in wait + 40:
				if frame == wait:
					_player.show_hurt(second)
				await _frames(1)
				var now: Basis = chest.global_basis.orthonormalized()
				worst = maxf(worst, rad_to_deg(last.get_rotation_quaternion().angle_to(now.get_rotation_quaternion())))
				jump = maxf(jump, place.distance_to(chest.global_position))
				bent = maxf(bent, rad_to_deg(calm.get_rotation_quaternion().angle_to(now.get_rotation_quaternion())))
				last = now
				place = chest.global_position
			check(worst < 20.0, "again after %d frames, from %s: the chest turns %.0f degrees in one" % [wait, second, worst])
			check(jump < 0.15, "again after %d frames, from %s: it jumps %.2f m in one" % [wait, second, jump])
			check(bent > 25.0, "and it is still a blow, it bends %.0f degrees" % bent)
	_teardown()


## The armour of that forearm goes with the glove. The hand keeps its size.
func test_the_forearm_is_bare_without_the_glove() -> void:
	await _setup()
	var arm: BoneAttachment3D = _follow_bone("forearm.R.003")
	var hand: BoneAttachment3D = _follow_bone("hand.R")
	await _frames(2)
	var with_it: Vector3 = arm.global_basis.get_scale()
	var hand_size: Vector3 = hand.global_basis.get_scale()
	_player.has_glove = false
	await _frames(2)
	var without: Vector3 = arm.global_basis.get_scale()
	check_near(without.x / with_it.x, PlayerModel.Pose.BARE / PlayerModel.Pose.ARMOUR, 0.01, "thinner")
	check_near(without.z / with_it.z, PlayerModel.Pose.BARE / PlayerModel.Pose.ARMOUR, 0.01, "both ways")
	check_near(without.y / with_it.y, 1.0, 0.01, "as long")
	check((hand.global_basis.get_scale() / hand_size - Vector3.ONE).length() < 0.03, "the same hand, %s and %s" % [hand_size, hand.global_basis.get_scale()])
	_teardown()


## They are anywhere in the room: the engine must never leave a group out for its place.
func test_no_group_of_debris_is_culled_nor_drawn_empty() -> void:
	var view: DebrisView = DebrisView.new()
	tree.root.add_child(view)
	await _frames(2)
	var room: AABB = AABB(Vector3(-60, -5, -60), Vector3(120, 40, 120))
	for node: Node in view.get_children():
		var group: MultiMeshInstance3D = node as MultiMeshInstance3D
		check(group.custom_aabb.encloses(room), "covers the room")
		check(not group.visible, "nothing in it, not drawn")
	var piece: Debris = Debris.create(Debris.Kind.CRATE, 0)
	tree.root.add_child(piece)
	await _frames(2)
	var shown: int = 0
	for node: Node in view.get_children():
		var group: MultiMeshInstance3D = node as MultiMeshInstance3D
		check_eq(group.visible, group.multimesh.visible_instance_count > 0)
		shown += int(group.visible)
	check_eq(shown, 3, "its model, its shadow and its contact")
	piece.free()
	view.free()


## Around the limit it keeps the mesh that it had, and in orbit it has the good one.
func test_the_detail_of_a_piece_does_not_flicker() -> void:
	var view: RecordedView = RecordedView.new()
	tree.root.add_child(view)
	var eye: Camera3D = Camera3D.new()
	tree.root.add_child(eye)
	eye.make_current()
	var piece: Debris = Debris.create(Debris.Kind.CRATE, 0)
	piece.freeze = true
	tree.root.add_child(piece)
	var limit: float = DebrisView.FAR_DISTANCE
	var far: int = Debris.VARIANTS.size()
	for step: Vector2 in [Vector2(-1.0, 0), Vector2(0.2, 0), Vector2(1.0, far), Vector2(-0.2, far), Vector2(0.2, far),
			Vector2(-1.0, 0)] as Array[Vector2]:
		eye.position = piece.position + Vector3(0, 0, limit + step.x)
		view._process(0.0)
		check_eq(view.drawn[0][0] as int, int(step.y), "%.1f m from the limit" % step.x)
	eye.position = piece.position + Vector3(0, 0, limit + 4.0)
	piece.capture(Vector3.ZERO)
	view._process(0.0)
	check_eq(view.drawn[0][0] as int, 0, "in orbit")
	piece.free()
	eye.free()
	view.free()


## What comes out of a robot lies among its wreck, and has to be known as something to take.
func test_scrap_is_told_from_the_wreck() -> void:
	await _setup()
	var view: RecordedView = RecordedView.new()
	tree.root.add_child(view)
	for kind: Debris.Kind in [Debris.Kind.SCRAP, Debris.Kind.CRATE] as Array[Debris.Kind]:
		var piece: Debris = Debris.create(kind)
		piece.position = Vector3(0, 1, -4.5)
		tree.root.add_child(piece)
		await _frames(2)
		check_eq((view.drawn[0][2] as Color).b, 1.0 if kind == Debris.Kind.SCRAP else 0.0)
		_free_debris()
		await _frames(1)
	view.free()
	_teardown()


## It shrinks in orbit and shines, more or less, for as long as the vortex has to do with it.
func test_a_piece_shrinks_and_shines_in_the_vortex() -> void:
	await _setup()
	var view: DebrisView = DebrisView.new()
	tree.root.add_child(view)
	var vortex: Vortex = Vortex.new()
	vortex.player = _player
	tree.root.add_child(vortex)
	var piece: Debris = Debris.create(Debris.Kind.CRATE)
	piece.position = Vector3(0, 1, -4.5)
	tree.root.add_child(piece)
	await _frames(20)
	check_near(piece.glow, 0.0, 0.001, "dark when loose")
	check_near(piece.visual_scale, 1.0, 0.001, "whole when loose")
	_player.intent.absorb = true
	var pulled: float = 0.0
	for frame: int in 120:
		await _frames(1)
		if piece.state != Debris.State.LOOSE:
			break
		pulled = maxf(pulled, piece.glow)
	check(pulled > 0.1 and pulled <= DebrisView.PULLED_GLOW, "a bit while it comes, got %.2f" % pulled)
	await _frames(90)
	check_near(piece.glow, 1.0, 0.001, "in orbit")
	check_near(piece.visual_scale, Debris.ORBIT_SCALES[piece.kind], 0.02, "smaller in orbit")
	_player.intent.absorb = false
	_player.intent.launch = true
	await _frames(1)
	_player.intent.launch = false
	await _frames(1)
	check_eq(piece.state, Debris.State.LAUNCHED)
	check_near(piece.visual_scale, 1.0, 0.001, "whole again")
	await _frames(6)
	check_near(piece.glow, DebrisView.FLYING_GLOW, 0.001, "flying")
	piece.cancel_launch()
	await _frames(20)
	check_near(piece.glow, 0.0, 0.001, "and dark again")
	vortex.free()
	_free_debris()
	view.free()
	_teardown()


## The shader is told what the orbit must not hide.
func test_the_orbit_is_told_what_to_keep_clear() -> void:
	await _setup()
	var view: DebrisView = DebrisView.new()
	tree.root.add_child(view)
	var enemies: Array[Node3D] = []
	for i: int in DebrisView.MAX_TARGETS + 2:
		var enemy: Node3D = Node3D.new()
		enemy.position = Vector3(i, 2, -9)
		tree.root.add_child(enemy)
		enemies.append(enemy)
	var vortex: Vortex = Vortex.new()
	vortex.player = _player
	var amount: Array[int] = [2]
	vortex.target_provider = func() -> Array[Node3D]: return enemies.slice(0, amount[0])
	tree.root.add_child(vortex)
	var piece: Debris = Debris.create(Debris.Kind.CRATE)
	piece.position = Vector3(0, 1, -2.5)
	tree.root.add_child(piece)
	_player.intent.absorb = true
	await _frames(60)
	check_eq(piece.state, Debris.State.ORBITING)
	_player.teleport(Vector3(4, 0, 3))
	await _frames(3)
	var materials: Dictionary = DebrisView._materials
	check(materials.size() > 0, "some material")
	for expected: int in [2, DebrisView.MAX_TARGETS] as Array[int]:
		amount[0] = enemies.size() if expected > 2 else expected
		await _frames(2)
		for material: ShaderMaterial in materials:
			check_near((material.get_shader_parameter(&"focus") as Vector3).distance_to(vortex.global_position), 0.0, 0.05, "the player")
			check_eq(material.get_shader_parameter(&"target_count") as int, expected, "the enemies")
			var spots: PackedVector4Array = material.get_shader_parameter(&"targets")
			for i: int in expected:
				check(spots[i].is_equal_approx(Vector4(i, 2, -9, DebrisView.TARGET_RADIUS)), "enemy %d, got %s" % [i, spots[i]])
	vortex.free()
	for enemy: Node3D in enemies:
		enemy.free()
	_free_debris()
	view.free()
	_teardown()


func test_the_glove_tells_the_load_and_the_overload() -> void:
	await _setup()
	var glow: Gauntlet.Glow = (_model.get("_glove") as Gauntlet).glow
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


## Its petals open and light up with what it carries, and the overload comes down each one from its tip.
func test_the_petals_of_the_glove_open_with_the_load() -> void:
	await _setup()
	var glove: Gauntlet = _model.get("_glove")
	var reduced: bool = Settings.data.reduce_flashes
	var last: float = -1.0
	for load_ratio: float in [0.0, 0.5, 1.0] as Array[float]:
		_player.show_load(load_ratio, 0.0)
		await _frames(60)
		check(glove.opening > last + 0.2, "with %.1f they are open %.2f, after %.2f" % [load_ratio, glove.opening, last])
		check_near(glove.glow.get_shader_parameter(&"load") as float, load_ratio, 0.02, "and lit as much")
		check_near(glove.glow.get_shader_parameter(&"danger") as float, 0.0, 0.001, "nothing to fear")
		last = glove.opening
	for soft: bool in [false, true] as Array[bool]:
		Settings.data.reduce_flashes = soft
		_player.show_load(1.2, 0.5)
		await _frames(60)
		check_near(glove.glow.get_shader_parameter(&"danger") as float, 0.5, 0.001, "half of the way to the overload")
		check(glove.opening > last + 0.05 and glove.opening <= 1.0, "they open more, %.2f" % glove.opening)
	_player.has_glove = false
	_player.show_load(0.0, 0.0)
	await _frames(60)
	check(glove.opening < 0.2, "and close, %.2f" % glove.opening)
	Settings.data.reduce_flashes = reduced
	_teardown()


## They go out from the feet up, and turn red when there are few left.
func test_the_lines_of_its_body_tell_its_health() -> void:
	await _setup()
	var armour: ShaderMaterial = _model.get("_armour")
	var reduced: bool = Settings.data.reduce_flashes
	for soft: bool in [false, true] as Array[bool]:
		Settings.data.reduce_flashes = soft
		for ratio: float in [1.0, 0.6, 0.2, 1.0] as Array[float]:
			_player.show_health(ratio)
			await _frames(90)
			check_near(armour.get_shader_parameter(&"health") as float, ratio, 0.01, "what is lit")
			var least: float = 1.0
			var most: float = 0.0
			for frame: int in 90:
				await _frames(1)
				least = minf(least, armour.get_shader_parameter(&"need") as float)
				most = maxf(most, armour.get_shader_parameter(&"need") as float)
			if ratio > PlayerModel.LOW_HEALTH.y:
				check_near(most, 0.0, 0.001, "with %.1f they are not red" % ratio)
			else:
				check(most > 0.9 and least > 0.5, "with %.1f they are, from %.2f to %.2f" % [ratio, least, most])
				check_eq(most - least < 0.01, soft, "and beat unless flashes are reduced")
	Settings.data.reduce_flashes = reduced
	_teardown()


## The skeleton is the one of its animations: what covers it must hang from bones that are there.
func test_its_armour_hangs_from_its_skeleton() -> void:
	await _setup()
	var skeleton: Skeleton3D = _model.get_node("Robot").get_node(PlayerModel.SKELETON)
	for i: int in PlayerModel.SKIN.get_bind_count():
		check(skeleton.find_bone(PlayerModel.SKIN.get_bind_name(i)) >= 0, "there is a bone %s" % PlayerModel.SKIN.get_bind_name(i))
	for mesh: Mesh in [PlayerModel.ARMOUR, PlayerModel.SHADOW] as Array[Mesh]:
		check_eq(mesh.get_surface_count(), 1, "one draw each")
	var armour: Mesh = PlayerModel.ARMOUR
	var triangles: float = armour.surface_get_array_index_len(0) / 3.0
	check(triangles > 20000.0 and triangles < 45000.0, "%d triangles" % triangles)
	# The scenes of the story are framed for its height: 2.09 with the aerial, 1.91 without it.
	check_near(armour.get_aabb().end.y, 2.09, 0.02, "as tall as it was")
	_teardown()


## It is always near the camera: its body and its glove are a draw each, with the same textures, and no more triangles than a
## phone can take.
func test_its_body_is_cheap_to_draw() -> void:
	await _setup()
	var drawn: Array[ShaderMaterial] = []
	var triangles: float = 0.0
	for part: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		var painted: ShaderMaterial = part.get_active_material(0) as ShaderMaterial
		if painted == null or painted.shader.resource_path.get_file() not in ["vega.gdshader", "gauntlet.gdshader"]:
			continue
		check_eq(part.mesh.get_surface_count(), 1, "%s is one draw" % part.name)
		check(part.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_TANGENT != 0, "%s has what its relief needs" % part.name)
		check(ImporterMesh.from_mesh(part.mesh).get_surface_lod_count(0) >= 2, "%s gets simpler when it is far" % part.name)
		triangles += part.mesh.surface_get_array_index_len(0) / 3.0
		drawn.append(painted)
	check_eq(drawn.size(), 2, "its body and its glove")
	check(triangles < 58000.0, "%d triangles" % triangles)
	for map: StringName in [&"albedo_map", &"orm_map", &"normal_map"] as Array[StringName]:
		var texture: CompressedTexture2D = drawn[0].get_shader_parameter(map)
		check(texture != null, "%s is there" % map)
		if texture != null:
			check(texture.get_width() <= 2048, "%s is not too large" % map)
			check_eq(drawn[1].get_shader_parameter(map), texture, "%s is the same one for both" % map)
	var hung: Array[Mesh] = []
	for part: Node in _model.get_node("Robot").get_node(PlayerModel.SKELETON).get_children():
		if part is MeshInstance3D:
			hung.append((part as MeshInstance3D).mesh)
	check_eq(hung, [PlayerModel.ARMOUR, PlayerModel.SHADOW] as Array[Mesh], "nothing else hangs from its skeleton")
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


## How easy it is to hit with a piece is how large its body is seen, from any side. When the models change, each
## kind has to stay as it was, or the game would be another: see Debris.VARIANTS.
func test_the_bodies_of_debris_are_as_large_as_ever() -> void:
	var sums: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
	var counts: Array[int] = [0, 0, 0, 0, 0]
	for index: int in Debris.VARIANTS.size():
		var kind: Debris.Kind = Debris.VARIANTS[index]["kind"]
		var piece: Debris = Debris.create(kind, index)
		var radius: float = _mean_radius(piece.shape())
		check(radius > HIT_RADII[kind] * 0.8, "%s: %.3f m, too small" % [Debris.VARIANTS[index]["model"], radius])
		sums[kind] += radius
		counts[kind] += 1
		piece.free()
	for kind: int in Debris.Kind.values():
		var mean: float = sums[kind] / counts[kind]
		check(absf(mean / HIT_RADII[kind] - 1.0) <= 0.05, "kind %d: %.3f m, and it was %.3f" % [kind, mean, HIT_RADII[kind]])


## None of them floats nor sinks: what is seen of each one ends where its body does.
func test_the_debris_rests_on_the_floor() -> void:
	await _setup()
	for index: int in Debris.VARIANTS.size():
		var piece: Debris = Debris.create(Debris.VARIANTS[index]["kind"] as Debris.Kind, index)
		# As the spawner leaves them, over the floor by a little.
		piece.position = Vector3(index % 7 * 3.0 - 9.0, piece.size.y / 2.0 + 0.02, -6.0 - 3.0 * float(index > 6))
		tree.root.add_child(piece)
	await _frames(90)
	for piece: Debris in Debris.active:
		var title: String = Debris.VARIANTS[piece.variant]["model"]
		for is_far: bool in [false, true] as Array[bool]:
			var seen: AABB = piece.global_transform * piece.placement() * Debris.variant_mesh(piece.variant, is_far).get_aabb()
			check(absf(seen.position.y) < 0.04, "%s: its lowest point is at %.3f m, far %s" % [title, seen.position.y, is_far])
	_free_debris()
	_teardown()


## Of the disc as large as its shadow, on average over all the directions: a quarter of its surface.
func _mean_radius(shape: Shape3D) -> float:
	var surface: float
	if shape is CylinderShape3D:
		var cylinder: CylinderShape3D = shape
		surface = TAU * cylinder.radius * (cylinder.radius + cylinder.height)
	else:
		var size: Vector3 = (shape as BoxShape3D).size
		surface = 2.0 * (size.x * size.y + size.y * size.z + size.z * size.x)
	return sqrt(surface / 4.0 / PI)


## They are real things, but there are many of them.
func test_no_model_of_debris_is_heavy() -> void:
	var materials: Dictionary[Material, bool] = {}
	for index: int in Debris.VARIANTS.size():
		var most: int = 3000 if Debris.VARIANTS[index]["kind"] == Debris.Kind.CAR else 1500
		var near: Mesh = Debris.variant_mesh(index)
		var far: Mesh = Debris.variant_mesh(index, true)
		var title: String = Debris.VARIANTS[index]["model"]
		check(near.get_faces().size() / 3 <= most, "%s: %d triangles" % [title, near.get_faces().size() / 3])
		check(far.get_faces().size() <= near.get_faces().size(), "%s: no more of them from afar" % title)
		check_eq(near.get_surface_count() + far.get_surface_count(), 2, "%s: one draw call each" % title)
		var body: Vector3 = (Debris.VARIANTS[index]["size"] as Vector3) - near.get_aabb().size
		check(body.abs()[body.abs().max_axis_index()] < 0.02, "%s: it fills its body, %s" % [title, body])
		check((near.get_aabb().size - far.get_aabb().size).abs()[(near.get_aabb().size - far.get_aabb().size).abs().max_axis_index()] < 0.12,
				"%s: the same size from afar" % title)
		materials[near.surface_get_material(0)] = true
	check_eq(materials.size(), 2, "the textures of all of them are in two sets")


## What is loose, as a lid, is not on all of them. Without it, a piece is still as large as its body.
func test_the_debris_can_lose_what_is_loose() -> void:
	var with_some: int = 0
	for index: int in Debris.VARIANTS.size():
		for is_far: bool in [false, true] as Array[bool]:
			var arrays: Array = Debris.variant_mesh(index, is_far).surface_get_arrays(0)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var places: PackedByteArray = arrays[Mesh.ARRAY_CUSTOM0]
			var kept: AABB = AABB(points[0], Vector3.ZERO)
			var loose: int = 0
			for i: int in points.size():
				if places.decode_half(i * 8 + 6) > 0.5:
					loose += 1
				else:
					kept = kept.expand(points[i])
			with_some += int(loose > 0 and not is_far)
			var lost: Vector3 = (Debris.VARIANTS[index]["size"] as Vector3) - kept.size
			check(lost[lost.max_axis_index()] < (0.08 if is_far else 0.05), "%s, far %s: without what is loose it lacks %s" % [Debris.VARIANTS[index]["model"], is_far, lost])
	check(with_some >= 8, "%d of them have something loose" % with_some)


## Not all alike: each one has its own look, and those of the same model that lie together are told apart by it.
func test_each_piece_of_debris_has_its_own_look() -> void:
	var looks: Dictionary[float, bool] = {}
	for i: int in 12:
		var piece: Debris = Debris.create(Debris.Kind.CRATE, 0)
		check(piece.look >= 0.0 and piece.look <= 1.0, "%.2f" % piece.look)
		looks[piece.look] = true
		piece.free()
	check(looks.size() > 6, "%d looks" % looks.size())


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
	check(triangles > 4000 and triangles <= 48000, "%d triangles with their shadows" % triangles)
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
	for i: int in 20:
		await _frames(1)
		if not is_equal_approx(model.load_ratio, vortex.model.load_ratio()):
			check(false, "late in frame %d, also when it captures" % i)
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
	_floor.collision_layer = Level.LAYER_WORLD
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
	var body: ShaderMaterial = _model.get("_armour")
	for reduced_flashes: bool in [true, false] as Array[bool]:
		Settings.data.reduce_flashes = reduced_flashes
		_player.show_hurt(Vector3(0, 0, -3))
		await _frames(3)
		check((body.get_shader_parameter(&"burn") as float) > 0.9, "turns red")
		check_eq((body.get_shader_parameter(&"shine") as float) > 0.05, not reduced_flashes, "shines unless reduced")
		await _frames(60)
		check_eq([body.get_shader_parameter(&"burn"), body.get_shader_parameter(&"shine")], [0.0, 0.0], "and it goes")
	# Hit on every frame, which the game never does.
	var rises: int = 0
	var last: float = body.get_shader_parameter(&"burn")
	for frame: int in 120:
		_player.show_hurt(Vector3(0, 0, -3))
		await _frames(1)
		var burn: float = body.get_shader_parameter(&"burn")
		rises += int(burn - last > 0.12)
		last = burn
	check(rises >= 3 and rises <= 5, "two flashes a second at most, got %d in 2 s" % rises)
	_player.show_swallowed(0.8, Vector3(0, 2, -1))
	await _frames(10)
	_player.show_swallowed(0.0, Vector3.ZERO)
	await _frames(60)
	check_near(_model.global_position.distance_to(_player.global_position), 0.0, 0.01, "back on its feet")
	check(_model.scale.is_equal_approx(Vector3.ONE), "and whole, got %s" % _model.scale)
	Settings.data.reduce_flashes = reduced
	_teardown()


## Once its round edges are gone, a box that kept their normals would look like a cushion.
func test_the_debris_has_flat_faces_from_afar() -> void:
	for index: int in Debris.VARIANTS.size():
		for is_far: bool in [false, true] as Array[bool]:
			var arrays: Array = Debris.variant_mesh(index, is_far).surface_get_arrays(0)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var all: float = 0.0
			var bent: float = 0.0
			for i: int in range(0, order.size(), 3):
				var face: Vector3 = (points[order[i + 2]] - points[order[i]]).cross(points[order[i + 1]] - points[order[i]])
				all += face.length()
				for k: int in 3:
					if face.normalized().dot(normals[order[i + k]]) < cos(deg_to_rad(35.0)):
						bent += face.length() / 3.0
			check(bent < all * 0.1, "%s, far %s: %.0f%% of it is bent" % [Debris.VARIANTS[index]["model"], is_far, 100.0 * bent / all])


## Or each new look would change who comes next, and from where.
func test_the_look_of_a_piece_does_not_change_the_luck_of_the_game() -> void:
	seed(5)
	var next: int = randi()
	seed(5)
	Debris.create(Debris.Kind.CRATE, 0).free()
	check_eq(randi(), next)
	seed(1)

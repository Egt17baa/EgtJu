extends TestCase
## The body of the Guardian: a machine of its own on the skeleton, the weak points and the hit boxes that it had.

const RECORD_PATH: String = "user://test_guardian_record.cfg"

var _main: Node
var _session: GameSession
var _player: Player


func test_it_is_a_machine_of_its_own() -> void:
	await _setup()
	var boss: Guardian = _boss()
	var skin: MeshInstance3D = boss.get("_skin")
	check_eq(skin.mesh.get_surface_count(), 1, "one draw")
	check(skin.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_TANGENT != 0, "with its small detail in textures")
	var triangles: float = (skin.mesh as ArrayMesh).surface_get_array_index_len(0) / 3.0
	check(triangles > 15000.0 and triangles <= 45000.0, "%d triangles" % triangles)
	for state: Guardian.State in [Guardian.State.RESTING, Guardian.State.VENTING] as Array[Guardian.State]:
		boss.call("_enter", state)
		boss.call("_shine")
		var drawn: int = 0
		for part: GeometryInstance3D in boss.find_children("*", "GeometryInstance3D", true, false) as Array[Node]:
			drawn += int(part.is_visible_in_tree() and part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
		check(drawn <= 4, "%d draws" % drawn)
	var skeleton: Skeleton3D = skin.get_parent()
	var names: Array[StringName] = Guardian.bone_names()
	check_eq(skeleton.get_bone_count(), names.size())
	for i: int in names.size():
		check_eq(skeleton.get_bone_name(i), String(names[i]))
	# The tool that models it cannot ask the game for them.
	var told: String = FileAccess.get_file_as_string("res://tools/assetlib/guardian.py").get_slice("BONES = [", 1).get_slice("]\n", 0)
	var last: int = -1
	for title: StringName in names.filter(func(one: StringName) -> bool: return not one.begins_with("petal_")):
		var at: int = told.find('"%s"' % title)
		check(at > last, "%s, in its order" % title)
		last = at
	_teardown()


## The hits fall where they did, and count for the same.
func test_its_weak_points_are_where_they_were() -> void:
	await _setup()
	var boss: Guardian = _boss()
	var box: AABB = (boss.get("_skin") as MeshInstance3D).mesh.get_aabb()
	# What is hit goes from hand to hand, from the floor to its cannons and from its heart to its back.
	check(absf(box.end.x - 5.4) < 0.4 and absf(box.position.x + 5.4) < 0.4, "as wide as it was: %s" % box)
	check(absf(box.position.y) < 0.1 and box.end.y > 6.6 and box.end.y < 8.0, "as tall: %s" % box)
	check(box.end.z > 2.4 and box.end.z < 3.8 and box.position.z < -3.2, "as deep: %s" % box)
	check_eq([Guardian.CORE, Guardian.HEART_RADIUS, Guardian.VENT_PLACE, Guardian.VENT_RADIUS, Guardian.MUZZLE],
			[Vector3(0, 4.05, 2.15), 1.95, Vector3(0, 0.25, 1.3), 2.0, Vector3(0, 0.2, 2.15)])
	var sizes: Array[Variant] = []
	for collider: CollisionShape3D in (boss.get("_hit_body") as Node).get_children() as Array[Node]:
		var shape: Shape3D = collider.shape
		sizes.append(shape.get("size") if shape is BoxShape3D else snappedf(shape.get("radius") as float, 0.001))
	check_eq(sizes, [1.35, 1.0, 1.0, 2.1, Vector3(2.4, 4.4, 4.0), Vector3(2.4, 4.4, 4.0)] as Array[Variant])
	_teardown()


## The covers of its cannons open with what can be hurt under them, and only then.
func test_the_covers_open_when_its_cannons_can_be_hurt() -> void:
	await _setup()
	var boss: Guardian = _boss()
	var skeleton: Skeleton3D = (boss.get("_skin") as Node).get_parent()
	var skin: MeshInstance3D = boss.get("_skin")
	var cover: int = skeleton.find_bone(&"hatch_l")
	var open: Callable = func() -> float: return skeleton.get_bone_pose_rotation(cover).get_angle()
	await _ticks(20)
	check(open.call() < 0.01, "closed: %.2f" % open.call())
	boss.can_fire = true
	boss.sees_player = true
	boss.call("_begin", Guardian.Attack.VOLLEY)
	await _until(func() -> bool: return boss.state == Guardian.State.VENTING, 600)
	check_eq(boss.state, Guardian.State.VENTING)
	boss.can_fire = false
	check(open.call() < 0.4, "not before: %.2f" % open.call())
	await _ticks(25)
	check(open.call() > 0.9, "open: %.2f" % open.call())
	check(skin.get_instance_shader_parameter(&"vent") as float > 0.5, "and hot")
	await _until(func() -> bool: return boss.state != Guardian.State.VENTING, 400)
	await _ticks(25)
	check(open.call() < 0.01, "closed again: %.2f" % open.call())
	check_near(skin.get_instance_shader_parameter(&"vent") as float, 0.0)
	_teardown()


## What it is going to strike with is what warns: its cannons, its heart or its hands.
func test_it_tells_what_it_will_strike_with() -> void:
	await _setup()
	var boss: Guardian = _boss()
	var skin: MeshInstance3D = boss.get("_skin")
	var weapons: Dictionary[Guardian.Attack, Guardian.Weapon] = {
		Guardian.Attack.VOLLEY: Guardian.Weapon.CANNONS, Guardian.Attack.STRIKES: Guardian.Weapon.HANDS,
		Guardian.Attack.STORM: Guardian.Weapon.HEART, Guardian.Attack.STOMP: Guardian.Weapon.HANDS,
	}
	for attack: Guardian.Attack in weapons:
		boss.can_fire = true
		boss.sees_player = true
		boss.call("_begin", attack)
		check_near(skin.get_instance_shader_parameter(&"weapon") as float, float(weapons[attack]), 0.001, "attack %d" % attack)
		var last: float = 0.0
		while boss.state == Guardian.State.CHARGING:
			await _ticks(1)
			if boss.state == Guardian.State.CHARGING:
				var charge: float = skin.get_instance_shader_parameter(&"charge")
				check(charge >= last, "it only goes on: %.2f" % charge)
				last = charge
		check(last > 0.9, "until it strikes: %.2f" % last)
		boss.can_fire = false
		await _until(func() -> bool: return boss.state == Guardian.State.RESTING, 600)
	_teardown()


## What falls is what is missing from it, and from where it was.
func test_what_it_loses_is_what_falls() -> void:
	await _setup()
	var boss: Guardian = _boss()
	var skeleton: Skeleton3D = (boss.get("_skin") as Node).get_parent()
	var torn: Array[StringName] = []
	boss.torn.connect(func(piece: StringName, from: Transform3D, count: int) -> void:
		torn.append(piece)
		check(Wreckage.has_piece(piece), piece)
		check_eq(count, 1)
		var held: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(1) * skeleton.get_bone_global_rest(1).affine_inverse()
		check(Guardian.whole(piece, from).is_equal_approx(held), "from where it was"))
	for stage: int in [1, 2, 3] as Array[int]:
		boss.call("_lose", stage)
	check_eq(torn, [&"guardian_plate_l", &"guardian_plate_r", &"guardian_pack_l", &"guardian_pack_r"] as Array[StringName])
	_teardown()


func _boss() -> Guardian:
	var boss: Guardian = _session.spawn_enemy(&"guardian")
	boss.can_fire = false
	return boss


func _setup() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("campaign_path", "user://test_guardian_campaign.cfg")
	(_main.get_node("World/GameSession") as GameSession).record_path = RECORD_PATH
	tree.root.add_child(_main)
	while not _main.get("is_loaded"):
		await tree.process_frame
	_session = _main.get_node("World/GameSession")
	_player = _main.get_node("World/Player")
	_main.call("start_endless")
	Arena.enter(_session)
	_session.set_physics_process(false)
	_session.clear_enemies()
	(_main.get_node("UI/Hud") as Hud).announce("")
	_session.is_harmless = true
	_main.set_physics_process(false)
	_player.teleport(Vector3.ZERO)
	_player.look_yaw = 0.0
	_player.intent = PlayerIntent.new()
	await _ticks(3)


func _teardown() -> void:
	_session.set_paused(false)
	_main.free()
	DirAccess.remove_absolute(RECORD_PATH)


func _ticks(count: int) -> void:
	for i: int in count:
		await tree.physics_frame


func _until(done: Callable, most: int) -> void:
	for i: int in most:
		if done.call():
			return
		await tree.physics_frame

extends TestCase
## The bodies of the drone, the hunter, the sniper and the escort: each one is its own, fits what the game counts on, tells
## what it is about to do, and breaks into what it was made of.

const RECORD_PATH: String = "user://test_enemy_bodies_record.cfg"
const KINDS: Array[StringName] = [&"drone", &"hunter", &"sniper", &"escort"]
## Near, each one draws at most so many triangles.
const MOST_TRIANGLES: float = 22000.0
const MOST_BYTES: int = 2_500_000

var _main: Node
var _session: GameSession
var _player: Player
var _settings: SettingsData


func test_each_one_is_one_draw_with_its_detail_in_textures() -> void:
	await _setup()
	var materials: Array[Material] = []
	for kind: StringName in KINDS:
		var skin: MeshInstance3D = _spawn(kind).get("_skin")
		var mesh: Mesh = skin.mesh
		check_eq(mesh.get_surface_count(), 1, "%s: one draw" % kind)
		var triangles: float = mesh.surface_get_array_index_len(0) / 3.0
		check(triangles > 4000.0 and triangles <= MOST_TRIANGLES, "%s: %d triangles" % [kind, triangles])
		var lods: Array = RenderingServer.mesh_get_surface(mesh.get_rid(), 0).get("lods", [])
		check(lods.size() >= 2, "%s: %d simpler ones" % [kind, lods.size()])
		var shadow: MeshInstance3D = _shadow_of(skin)
		check(shadow.mesh.surface_get_array_index_len(0) / 3.0 < 2600.0, "%s: a simple shadow" % kind)
		check(skin.material_override == null, "%s: nothing is painted over it" % kind)
		var material: ShaderMaterial = mesh.surface_get_material(0)
		check(material not in materials, "%s: its own" % kind)
		materials.append(material)
		for title: StringName in [&"albedo_map", &"orm_map", &"normal_map"] as Array[StringName]:
			var map: Texture2D = material.get_shader_parameter(title)
			check(map != null and map.get_width() <= 1024, "%s: its %s" % [kind, title])
	_teardown()


func test_none_of_them_weighs_too_much() -> void:
	for kind: StringName in KINDS:
		var total: int = 0
		for file: String in DirAccess.get_files_at("res://assets/vortice/characters"):
			if file.begins_with(kind):
				total += FileAccess.get_file_as_bytes("res://assets/vortice/characters/" + file).size()
		check(total > 0 and total <= MOST_BYTES, "%s: %d bytes" % [kind, total])


## Their shots leave from where they are seen to leave, and none of them is larger than what can be hit.
func test_their_muzzles_are_where_the_game_shoots_from() -> void:
	await _setup()
	for kind: StringName in [&"drone", &"sniper"] as Array[StringName]:
		var enemy: Enemy = _spawn(kind)
		var skin: MeshInstance3D = enemy.get("_skin")
		var muzzle: Vector3 = Drone.MUZZLE if kind == &"drone" else Sniper.MUZZLE / Sniper.SIZE
		check(_nearest(skin.mesh, muzzle) < 0.12, "%s: %.2f m from its barrel" % [kind, _nearest(skin.mesh, muzzle)])
	# In the space of the robot that moves it, that looks to +Z. The shots of the walkers leave a little ahead of their guns.
	var ahead: float = _nearest(Escort.ESCORT_MESH, Walker.TURRET + Walker.MUZZLE * Vector3(1, 1, -1))
	check(ahead < _nearest(Walker.MESH, Walker.TURRET + Walker.MUZZLE * Vector3(1, 1, -1)) + 0.1, "escort: %.2f m" % ahead)
	_teardown()


func test_the_hunter_touches_the_floor_and_does_not_sink() -> void:
	var low: float = Hunter.MESH.get_aabb().position.y * Hunter.SIZE
	check_near(low, -Hunter.CENTER, 0.03, "its skates")


## Each one is two bones that go away from each other as the arm moves: no pose can take the rod out of its sleeve.
func test_the_pistons_of_the_walkers_never_come_apart() -> void:
	await _setup()
	for kind: StringName in [&"walker", &"escort"] as Array[StringName]:
		var walker: Walker = _spawn(kind)
		var animator: AnimationPlayer = walker.get("_animator")
		var skeleton: Skeleton3D = walker.get("_skeleton")
		var skin: MeshInstance3D = walker.get("_skin")
		animator.stop()
		for side: String in ["L", "R"] as Array[String]:
			for number: int in [1, 2] as Array[int]:
				var sleeve: int = skeleton.find_bone("%s-PistonArm%da" % [side, number])
				var rod: int = skeleton.find_bone("%s-PistonArm%db" % [side, number])
				var of_sleeve: PackedVector3Array = _points_of(skin, skeleton, sleeve)
				var of_rod: PackedVector3Array = _points_of(skin, skeleton, rod)
				check(not of_sleeve.is_empty() and not of_rod.is_empty(), "%s: it has pistons" % kind)
				var worst: float = -INF
				for title: StringName in [&"Walk-cycle", &"Idle-cycle", &"TurnLeft-cycle", &"TurnRight-cycle", &"Damage_take1", &"Damage_heavy"] as Array[StringName]:
					animator.play(title)
					for step: int in 24:
						animator.seek(animator.current_animation_length * step / 24.0, true)
						var a: Transform3D = skeleton.get_bone_global_pose(sleeve) * skeleton.get_bone_global_rest(sleeve).affine_inverse()
						var b: Transform3D = skeleton.get_bone_global_pose(rod) * skeleton.get_bone_global_rest(rod).affine_inverse()
						var way: Vector3 = skeleton.get_bone_global_pose(sleeve).origin.direction_to(skeleton.get_bone_global_pose(rod).origin)
						var end: float = -INF
						for point: Vector3 in of_sleeve:
							end = maxf(end, (a * point).dot(way))
						var start: float = INF
						for point: Vector3 in of_rod:
							start = minf(start, (b * point).dot(way))
						worst = maxf(worst, start - end)
				check(worst < 0.0, "%s, %s %d: %.2f m out of its sleeve" % [kind, side, number, worst])
	_teardown()


## The engine would take them away first, as they are small. In the last of the simpler ones, those of the weapon can be missing.
func test_their_lights_are_seen_from_afar() -> void:
	for mesh: Mesh in [Drone.MESH, Hunter.MESH, Sniper.MESH, Escort.ESCORT_MESH] as Array[Mesh]:
		var glow: PackedVector2Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
		var near: Dictionary[int, int] = _lamps(glow, mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array)
		check(near.size() >= 4, "%s: %s" % [mesh.resource_path, near])
		var lods: Array = RenderingServer.mesh_get_surface(mesh.get_rid(), 0).get("lods", [])
		for i: int in lods.size():
			var data: PackedByteArray = (lods[i] as Dictionary)["index_data"]
			var points: PackedInt32Array = []
			# It keeps them in two bytes each, if they fit.
			for at: int in range(0, data.size(), 2):
				points.append(data.decode_u16(at))
			var far: Dictionary[int, int] = _lamps(glow, points)
			for order: int in near:
				if order > 0 or i < lods.size() - 1:
					check_eq(far.get(order, 0), near[order], "%s, simpler %d: its lights %d" % [mesh.resource_path, i + 1, order])


## In black, from the front, what tells one from another: how wide each one is for how tall it is.
func test_their_shapes_are_not_alike() -> void:
	var wide: Dictionary[StringName, float] = {}
	for mesh: Array in [[&"drone", Drone.MESH], [&"hunter", Hunter.MESH], [&"sniper", Sniper.MESH], [&"escort", Escort.ESCORT_MESH], [&"walker", Walker.MESH]] as Array[Array]:
		var size: Vector3 = (mesh[1] as Mesh).get_aabb().size
		wide[mesh[0] as StringName] = size.x / size.y
	check(wide[&"drone"] > 2.4, "the drone is all wings: %.2f" % wide[&"drone"])
	check(wide[&"hunter"] > 1.8, "the hunter is low: %.2f" % wide[&"hunter"])
	check(wide[&"sniper"] < 0.45, "the sniper is thin: %.2f" % wide[&"sniper"])
	check(Escort.ESCORT_MESH.get_aabb().size.y > Walker.MESH.get_aabb().size.y + 0.5, "what throws the dome stands out")


## Off or half lit, it tells how long is left. All of them go dark if it does not come.
func test_their_weapons_light_up_with_the_warning() -> void:
	await _setup()
	_session.is_harmless = true
	_player.teleport(Vector3(0, 0, 8))
	for kind: StringName in [&"drone", &"hunter", &"sniper"] as Array[StringName]:
		var enemy: Enemy = _spawn(kind)
		if kind == &"hunter":
			enemy.set("_cool", 0.0)
		var skin: MeshInstance3D = enemy.get("_skin")
		await _until(func() -> bool: return enemy.is_charging(), 1500)
		check(enemy.is_charging(), "%s: it warns" % kind)
		var last: float = 0.0
		while enemy.is_charging() and last < 0.9:
			await tree.physics_frame
			var charge: float = skin.get_instance_shader_parameter(&"charge")
			if not enemy.is_charging():
				break
			check(charge >= last, "%s: it only grows, %.2f after %.2f" % [kind, charge, last])
			last = charge
		check(last >= 0.9, "%s: all of it, %.2f" % [kind, last])
		enemy.can_fire = false
		await _ticks(2)
		check_near(skin.get_instance_shader_parameter(&"charge") as float, 0.0, 0.001, "%s: dark again" % kind)
		_session.clear_enemies()
		await _ticks(2)
	_teardown()


func test_they_break_into_what_they_were_made_of() -> void:
	await _setup()
	for kind: StringName in KINDS:
		var enemy: Enemy = _spawn(kind)
		var parts: Array[StringName] = enemy.wreck_parts()
		check(parts.size() >= 5, "%s: %d parts" % [kind, parts.size()])
		var skin: MeshInstance3D = enemy.get("_skin")
		var to_skin: Transform3D = skin.global_transform.affine_inverse() * enemy.wreck_transform()
		var whole: AABB = AABB()
		var seen: Dictionary[Color, bool] = {}
		for part: StringName in parts:
			check(part.begins_with(kind + "_") and Wreckage.has_piece(part), "%s has its %s" % [kind, part])
			if not Wreckage.has_piece(part):
				continue
			var mesh: Mesh = Wreckage.mesh_of(part)
			var box: AABB = to_skin * Transform3D(Basis.IDENTITY, Wreckage.origin_of(part)) * mesh.get_aabb()
			whole = box if whole.size == Vector3.ZERO else whole.merge(box)
			for color: Color in mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] as PackedColorArray:
				check(color.a < 0.5, "%s: it says its color" % part)
				if color.a >= 0.5:
					break
				seen[color] = true
		check(seen.size() >= 4, "%s: of %d things" % [kind, seen.size()])
		var body: AABB = skin.mesh.get_aabb()
		check(whole.position.distance_to(body.position) < 0.1 and whole.end.distance_to(body.end) < 0.1, "%s: where they were: %s, %s" % [kind, whole, body])
	_teardown()


func _spawn(kind: StringName) -> Enemy:
	var enemy: Enemy = _session.spawn_enemy(kind, Vector3(6, 3, -8))
	return enemy


func _shadow_of(skin: MeshInstance3D) -> MeshInstance3D:
	for node: Node in skin.get_children() + skin.get_parent().get_children():
		var other: MeshInstance3D = node as MeshInstance3D
		if other != null and other.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			return other
	return null


## The points of the mesh that a bone moves, at rest.
func _points_of(skin: MeshInstance3D, skeleton: Skeleton3D, bone: int) -> PackedVector3Array:
	var arrays: Array = skin.mesh.surface_get_arrays(0)
	var found: PackedVector3Array = []
	for i: int in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
		var bind: int = (arrays[Mesh.ARRAY_BONES] as PackedInt32Array)[i * 4]
		var moves: int = skin.skin.get_bind_bone(bind) if skin.skin != null else bind
		if moves < 0:
			moves = skeleton.find_bone(skin.skin.get_bind_name(bind))
		if moves == bone:
			found.append((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)[i])
	return found


## How many triangles there are of each kind of light; 0 are those of its weapon.
func _lamps(glow: PackedVector2Array, points: PackedInt32Array) -> Dictionary[int, int]:
	var found: Dictionary[int, int] = {}
	for i: int in range(0, points.size(), 3):
		var lamp: Vector2 = glow[points[i]]
		if lamp.x > 0.01:
			var order: int = floori(lamp.y) if lamp.y > 1.25 else 0
			found[order] = found.get(order, 0) + 1
	return found


func _nearest(mesh: Mesh, at: Vector3) -> float:
	var least: float = INF
	for point: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
		least = minf(least, point.distance_to(at))
	return least


func _setup() -> void:
	_settings = Settings.data
	Settings.data = SettingsData.new()
	Settings.data.hands_asked = true
	DirAccess.remove_absolute(RECORD_PATH)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_main.set("campaign_path", "user://test_enemy_bodies_campaign.cfg")
	_session = _main.get_node("World/GameSession")
	_player = _main.get_node("World/Player")
	_session.record_path = RECORD_PATH
	tree.root.add_child(_main)
	await _until(func() -> bool: return _main.get("is_loaded"), 60)
	_main.call("start_endless")
	_session.is_endless = false
	Arena.enter(_session)
	await _ticks(3)
	_session.restart()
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

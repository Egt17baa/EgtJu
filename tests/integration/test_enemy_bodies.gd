extends TestCase
## The bodies of the drone, the hunter, the sniper and the escort: each one is its own, fits what the game counts on, tells
## what it is about to do, and breaks into what it was made of.

const RECORD_PATH: String = "user://test_enemy_bodies_record.cfg"
const KINDS: Array[StringName] = [&"drone", &"hunter", &"sniper", &"escort"]
## Near, each one draws at most so many triangles.
const MOST_TRIANGLES: float = 22000.0
## What its files take. The escort is twice as large as the others.
const MOST_BYTES: Dictionary[StringName, int] = {&"drone": 2_000_000, &"hunter": 2_000_000, &"sniper": 2_000_000, &"escort": 3_000_000}
## Of all that each one breaks into: many of them can be on the floor.
const MOST_PIECES: Dictionary[StringName, float] = {&"drone": 5100.0, &"hunter": 5500.0, &"sniper": 3400.0, &"escort": 11400.0}
## Of the escort: over this there is only its cannon, and what the cannon has to turn inside of.
const OVER_SHELL: float = 1.82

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
		check(total > 0 and total <= MOST_BYTES[kind], "%s: %d bytes" % [kind, total])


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


## What pushes their arms and what holds their shields goes between two bones that are up to a meter apart in some poses. It is
## fixed to both, so none can take it out of its place.
func test_the_joints_of_the_walkers_never_come_apart() -> void:
	await _setup()
	for kind: StringName in [&"walker", &"escort"] as Array[StringName]:
		var walker: Walker = _spawn(kind)
		var skeleton: Skeleton3D = walker.get("_skeleton")
		var skin: MeshInstance3D = walker.get("_skin")
		var movers: PackedInt32Array = _movers(skin, skeleton)
		var points: PackedInt32Array = skin.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
		for side: String in ["L", "R"] as Array[String]:
			for joint: Array in [["PistonArm1a", "PistonArm1b"], ["PistonArm2a", "PistonArm2b"], ["Hand", "Shield"]] as Array[Array]:
				var from: int = skeleton.find_bone("%s-%s" % [side, joint[0]])
				var to: int = skeleton.find_bone("%s-%s" % [side, joint[1]])
				var shared: int = 0
				for at: int in range(0, points.size(), 3):
					var bones: Array[int] = [movers[points[at]], movers[points[at + 1]], movers[points[at + 2]]]
					shared += int(from in bones and to in bones)
				check(shared >= 16, "%s, %s: %d triangles from %s to %s" % [kind, side, shared, joint[0], joint[1]])
	_teardown()


## It turns all around, and the arch that throws the dome is behind it. As all turns are looked at, only how far and how high
## each point is matters.
func test_the_cannon_of_the_escort_goes_through_nothing_over_its_shell() -> void:
	await _setup()
	var walker: Walker = _spawn(&"escort")
	var skeleton: Skeleton3D = walker.get("_skeleton")
	var skin: MeshInstance3D = walker.get("_skin")
	var movers: PackedInt32Array = _movers(skin, skeleton)
	var arrays: Array = skin.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var points: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var pivot: Vector3 = skeleton.get_bone_global_rest(skeleton.find_bone(&"Cannon-TrackTurret")).origin
	var body: int = skeleton.find_bone(&"Body")
	var cannon: PackedInt32Array = [skeleton.find_bone(&"Cannon_TrackElevation"), skeleton.find_bone(&"CannonAnimRecoil")]
	# Its cannon, by how far from the pivot each step is: how low and how high it gets there.
	var step: float = 0.04
	var low: PackedFloat32Array = []
	var high: PackedFloat32Array = []
	low.resize(60)
	high.resize(60)
	low.fill(INF)
	high.fill(-INF)
	for at: int in range(0, points.size(), 3):
		if movers[points[at]] in cannon:
			for point: Vector3 in _spread(vertices[points[at]], vertices[points[at + 1]], vertices[points[at + 2]], step):
				var part: int = floori((point.z - pivot.z) / step)
				if part >= 0:
					low[part] = minf(low[part], point.y - pivot.y)
					high[part] = maxf(high[part], point.y - pivot.y)
	var struck: Dictionary[float, Vector3] = {}
	for at: int in range(0, points.size(), 3):
		if movers[points[at]] != body:
			continue
		for point: Vector3 in _spread(vertices[points[at]], vertices[points[at + 1]], vertices[points[at + 2]], step):
			if point.y < OVER_SHELL:
				continue
			var away: Vector2 = Vector2(Vector2(point.x, point.z - pivot.z).length(), point.y - pivot.y)
			for pitch: float in [-0.5, -0.25, 0.0, 0.2, 0.4, 0.6] as Array[float]:
				var there: Vector2 = away.rotated(-pitch)
				var part: int = floori(there.x / step)
				if part >= 0 and part < low.size() and there.y > low[part] and there.y < high[part]:
					struck[pitch] = point
	check(high[floori(1.2 / step)] > 0.0, "it has a cannon")
	check(struck.is_empty(), "what it strikes at each height: %s" % struck)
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


## What was inside shows when it breaks, and no light had reached it: it would be a black hole in the floor.
func test_no_wreck_is_black_inside() -> void:
	for library: MeshLibrary in Wreckage.PIECES:
		for id: int in library.get_item_list():
			var material: ShaderMaterial = library.get_item_mesh(id).surface_get_material(0)
			var title: String = library.get_item_name(id)
			check(material.shader.code.get_slice("const float DARKEST = ", 1).to_float() >= 0.03, "%s: no darker than dark metal" % title)
			check(material.shader.code.get_slice("const float LEAST_OPEN = ", 1).to_float() >= 0.3, "%s: light gets inside" % title)


## The same paint and the same metal that each one wore, and something that glows where one was torn from the rest.
func test_they_break_into_what_they_were_made_of() -> void:
	await _setup()
	for kind: StringName in MOST_PIECES:
		var enemy: Enemy = _spawn(kind)
		var parts: Array[StringName] = enemy.wreck_parts()
		check(parts.size() >= 5, "%s: %d parts" % [kind, parts.size()])
		var skin: MeshInstance3D = enemy.get("_skin")
		var to_skin: Transform3D = skin.global_transform.affine_inverse() * enemy.wreck_transform()
		var whole: AABB = AABB()
		var worn: ShaderMaterial = skin.mesh.surface_get_material(0)
		var total: float = 0.0
		for part: StringName in parts:
			check(part.begins_with(kind + "_") and Wreckage.has_piece(part), "%s has its %s" % [kind, part])
			if not Wreckage.has_piece(part):
				continue
			var mesh: Mesh = Wreckage.mesh_of(part)
			var box: AABB = to_skin * Transform3D(Basis.IDENTITY, Wreckage.origin_of(part)) * mesh.get_aabb()
			whole = box if whole.size == Vector3.ZERO else whole.merge(box)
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
		check(total < MOST_PIECES[kind], "%s: no more than it had, %d triangles in its pieces" % [kind, total])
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


## The bone that moves each point of its mesh.
func _movers(skin: MeshInstance3D, skeleton: Skeleton3D) -> PackedInt32Array:
	var found: PackedInt32Array = []
	var bones: PackedInt32Array = skin.mesh.surface_get_arrays(0)[Mesh.ARRAY_BONES]
	for i: int in range(0, bones.size(), 4):
		var moves: int = skin.skin.get_bind_bone(bones[i]) if skin.skin != null else bones[i]
		found.append(moves if moves >= 0 else skeleton.find_bone(skin.skin.get_bind_name(bones[i])))
	return found


## Points all over a triangle, no further from each other than that.
func _spread(a: Vector3, b: Vector3, c: Vector3, step: float) -> PackedVector3Array:
	var found: PackedVector3Array = []
	var count: int = maxi(1, ceili(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / step))
	for i: int in count + 1:
		for k: int in count + 1 - i:
			found.append(a + (b - a) * i / count + (c - a) * k / count)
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
	Settings.data.notice_read = true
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

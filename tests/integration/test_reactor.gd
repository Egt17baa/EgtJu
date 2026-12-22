extends TestCase
## The reactor room, as any other level will have to be.

const ASSETS: String = "res://assets"
const MAX_FILE: int = 50_000_000
const MAX_ASSETS: int = 120_000_000
const MAX_TEXTURE: int = 1024
## The scene has to leave room for the characters: the budget of a view is 300 and 500,000.
const MAX_ROOM_SURFACES: int = 100
const MAX_ROOM_TRIANGLES: int = 340_000

var _level: Reactor


func test_has_places_for_everybody() -> void:
	await _setup()
	check(_level is Level, "it is a Level")
	check(_level.player_start != null, "the player has a start")
	check(_level.enemy_spawns.size() >= 6, "enemies have places")
	check(_level.debris_spawns.size() >= 10, "debris has places")
	check(_level.is_inside(_level.player_start.global_position), "the player starts inside")
	for marker: Marker3D in _level.enemy_spawns + _level.debris_spawns:
		check(_level.is_inside(marker.global_position), "%s at %s is free" % [marker.name, marker.position])
		check(not _hits_solid(marker.global_position), "%s at %s does not touch a solid" % [marker.name, marker.position])
	_teardown()


func test_player_starts_looking_at_the_core() -> void:
	await _setup()
	var ahead: Vector3 = -_level.player_start.global_basis.z
	var to_core: Vector3 = _level.core.global_position - _level.player_start.global_position
	to_core.y = 0.0
	check(ahead.dot(to_core.normalized()) > 0.99, "looks at the core")
	_teardown()


func test_is_inside_knows_the_limits() -> void:
	await _setup()
	check(not _level.is_inside(Vector3(0, 0, -19)), "the pit is outside")
	check(not _level.is_inside(Vector3(0, 0, 40)), "beyond the wall is outside")
	check(not _level.is_inside(Vector3(27, 0, 27)), "the corners of the box are outside")
	check(not _level.is_inside(Vector3(0, -5, 10)), "below the floor is outside")
	check(not _level.is_inside(Vector3(-9.5, 0.5, 6.5)), "the inside of a cover is outside")
	check(_level.is_inside(Vector3(-9.5, 4.0, 6.5)), "above a cover is inside")
	_teardown()


func test_nobody_leaves_the_room() -> void:
	await _setup()
	var player: Player = Player.new()
	_level.add_child(player)
	for i: int in 8:
		player.teleport(_level.player_start.global_position)
		player.look_yaw = TAU * i / 8.0
		player.intent.move = Vector2(0, 1)
		for tick: int in 420:
			await tree.physics_frame
		check(_level.bounds.has_point(player.global_position) and absf(player.global_position.y) < 0.2,
				"still on the floor of the room going to %d degrees: %s" % [i * 45, player.global_position])
		check(Vector2(player.global_position.x, player.global_position.z + 19.0).length() > 17.0, "not in the pit")
	_teardown()


func test_has_the_shots_of_the_story() -> void:
	await _setup()
	for id: StringName in [&"reactor_wide", &"reactor_cage", &"guardian_rises", &"guardian_down", &"reactor_heart",
			&"glove_in_cage", &"vega_face", &"reactor_dims", &"reactor_dark", &"cage_opens", &"reactor_free"]:
		var view: Transform3D = _level.shot(id)
		check(view != Transform3D.IDENTITY, "%s exists" % id)
		check(_level.is_inside(view.origin), "%s is filmed from inside, not from %s" % [id, view.origin])
	check_eq(_level.shot(&"nothing"), Transform3D.IDENTITY, "unknown shots are the identity")
	_teardown()


func test_quality_changes_the_cost() -> void:
	await _setup()
	_level.apply_quality(&"low")
	check(not _level.look.key.shadow_enabled, "no shadows in low")
	check(not _level.look.environment.glow_enabled, "no glow in low")
	_level.apply_quality(&"medium")
	check(_level.look.key.shadow_enabled, "shadows in medium")
	check(_level.look.environment.glow_enabled, "glow in medium")
	check(not _level.look.environment.volumetric_fog_enabled, "no volumetric fog in medium")
	_level.apply_quality(&"high")
	check(_level.look.key.shadow_enabled, "shadows in high")
	_teardown()


func test_room_keeps_to_its_budget() -> void:
	await _setup()
	var surfaces: int = 0
	var triangles: int = 0
	for node: Node in _level.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		for surface: int in part.mesh.get_surface_count():
			surfaces += 1
			var arrays: Array = part.mesh.surface_get_arrays(surface)
			triangles += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	check(surfaces <= MAX_ROOM_SURFACES, "%d surfaces" % surfaces)
	check(triangles <= MAX_ROOM_TRIANGLES, "%d triangles" % triangles)
	_teardown()


func test_assets_are_credited_and_light() -> void:
	var notices: String = FileAccess.get_file_as_string("res://THIRD_PARTY_LICENSES.txt")
	for folder: String in DirAccess.get_directories_at(ASSETS):
		var source: String = FileAccess.get_file_as_string(ASSETS.path_join(folder).path_join("SOURCE.txt")).strip_edges()
		check(source.contains("http"), "%s says where it comes from" % folder)
		if folder == "vortice":
			check(source.contains("AGPL-3.0"), "our own work, with the license of the game")
			continue
		check(FileAccess.file_exists(ASSETS.path_join(folder).path_join("LICENSE")), "%s has its license" % folder)
		check(not source.is_empty() and notices.contains(source),
				"THIRD_PARTY_LICENSES.txt credits %s; run tools/third_party_licenses.gd" % folder)
	var total: int = _check_files(ASSETS)
	check(total > 0 and total < MAX_ASSETS, "assets/ has %d bytes" % total)


func _check_files(dir: String) -> int:
	var total: int = 0
	for file: String in DirAccess.get_files_at(dir):
		var path: String = dir.path_join(file)
		var size: int = FileAccess.get_size(path)
		total += size
		check(size < MAX_FILE, "%s has %d bytes" % [path, size])
		if file.get_extension() in ["png", "hdr"]:
			var texture: Texture2D = load(path)
			check(texture != null and maxi(texture.get_width(), texture.get_height()) <= MAX_TEXTURE,
					"%s is too big or cannot be loaded" % path)
	for subdir: String in DirAccess.get_directories_at(dir):
		total += _check_files(dir.path_join(subdir))
	return total


func _hits_solid(at: Vector3) -> bool:
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = Level.BODY_RADIUS
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform.origin = at + Vector3.UP * (Level.BODY_RADIUS + 0.1)
	query.collision_mask = Level.LAYER_WORLD | Level.LAYER_BARRIER
	for hit: Dictionary in _level.get_world_3d().direct_space_state.intersect_shape(query):
		# Not what another test left behind if it ran out of time.
		if _level.is_ancestor_of(hit["collider"] as Node):
			return true
	return false


func _setup() -> void:
	_level = Reactor.new()
	tree.root.add_child(_level)
	await tree.physics_frame
	await tree.physics_frame


func _teardown() -> void:
	_level.free()


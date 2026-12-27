extends TestCase
## What only the reactor room has, and the files of assets/. The rest is in test_levels.gd.

const ASSETS: String = "res://assets"
const MAX_FILE: int = 50_000_000
## The 194.3 MB of all the places and characters, the 24.0 of the voices, and 5 % more.
const MAX_ASSETS: int = 229_000_000
## The two large machines have the largest ones.
const MAX_TEXTURE: int = 1536
## What holds the textures of many things.
const MAX_ATLAS: int = 2048

var _level: Reactor


func test_player_starts_looking_at_the_core() -> void:
	await _setup()
	var ahead: Vector3 = -_level.player_start().basis.z
	var to_core: Vector3 = _level.core.global_position - _level.player_start().origin
	to_core.y = 0.0
	check(ahead.dot(to_core.normalized()) > 0.99, "looks at the core")
	_teardown()


func test_the_entrances_stop_the_player() -> void:
	await _setup()
	var player: Player = Player.new()
	_level.add_child(player)
	for side: float in [-1.0, 1.0] as Array[float]:
		player.teleport(Vector3(side * 8.0, 0.0, 8.0))
		player.look_yaw = Vector3.FORWARD.signed_angle_to(Vector3(side * 21.0, 0.0, 10.0) - player.position, Vector3.UP)
		player.intent.move = Vector2(0, 1)
		for tick: int in 180:
			await tree.physics_frame
		check(player.position.length() > 12.0, "they walk up to it, to %s" % player.position)
		check(player.position.length() < 18.5, "and do not go in, to %s" % player.position)
	_teardown()


func test_the_reactor_stays_asleep() -> void:
	await _setup()
	_level.begin_shot(&"reactor_dark", &"close")
	var lying: Transform3D = _level.shot(&"glove_in_cage")
	_level.begin_shot(&"glove_in_cage", &"close")
	check(_level.shot(&"glove_in_cage") == lying and (_level.get_node("Glove") as Node3D).visible, "the glove is in its place")
	_level.end_shots()
	check(_level.shot(&"glove_in_cage") != lying and not (_level.get_node("Glove") as Node3D).visible, "as before")
	_teardown()


## It goes out before the eyes of the player, and then there is nothing orange left.
func test_the_core_goes_out_while_it_is_watched() -> void:
	await _setup()
	_level.begin_shot(&"reactor_heart", &"close")
	check_eq(_asleep(), 0.0, "awake")
	_level.begin_shot(&"reactor_dims", &"close")
	check_eq(_asleep(), 0.0, "it has not begun")
	await _seconds(1.0)
	check(_asleep() > 0.1 and _asleep() < 0.4, "little by little: %.2f" % _asleep())
	await _seconds(1.2)
	check_eq(_asleep(), 0.5, "halfway")
	_level.begin_shot(&"reactor_dark", &"close")
	check_eq(_asleep(), 0.5, "from there")
	await _seconds(2.2)
	_check_out()
	_level.begin_shot(&"glove_in_cage", &"close")
	_check_out()
	_level.end_shots()
	_check_awake()
	_teardown()


## After the credits it is already out, also in the first frame.
func test_the_core_is_already_out_in_a_new_room() -> void:
	for id: StringName in [&"reactor_dark", &"sentinel_visits"] as Array[StringName]:
		await _setup()
		_check_awake()
		_level.begin_shot(id, &"close")
		_check_out()
		_level.end_shots()
		_check_awake()
		_teardown()


## What the player does to the core only makes it weaker.
func test_a_weaker_core_is_still_orange() -> void:
	await _setup()
	var energy: float = _core(&"energy")
	for dim: float in [0.1, 0.2, 0.3] as Array[float]:
		_level.dim = dim
		check_near(_core(&"energy"), energy * (1.0 - 0.9 * dim), 0.001, "weaker")
		check_eq(_asleep(), 0.0, "awake")
		check_eq(_fire_lost(), 0.0, "and so is its light")
	_teardown()


func test_the_sentinel_only_visits_in_its_shot() -> void:
	await _setup()
	var visitor: Node3D = _level.get("_visitor")
	check(not visitor.is_visible_in_tree(), "not while they play")
	for id: StringName in [&"reactor_dark", &"sentinel_visits", &"glove_in_cage"] as Array[StringName]:
		_level.begin_shot(id, &"close")
		check_eq(visitor.is_visible_in_tree(), id == &"sentinel_visits", id)
		if visitor.is_visible_in_tree():
			_check_visit(visitor)
	_level.begin_shot(&"sentinel_visits", &"close")
	_level.end_shots()
	check(not visitor.is_visible_in_tree(), "gone")
	_teardown()


## On its feet before the cage, and its light is in the picture, over the words.
func _check_visit(visitor: Node3D) -> void:
	var camera: Camera3D = Camera3D.new()
	camera.fov = Cutscene.FOV
	_level.add_child(camera)
	camera.global_transform = _level.shot(&"sentinel_visits")
	camera.make_current()
	var light: CalmLight = visitor.find_children("*", "CalmLight", true, false)[0]
	check(light.power == 1.0 and light.is_visible_in_tree(), "its light is on")
	var size: Vector2 = tree.root.get_visible_rect().size
	var at: Vector2 = camera.unproject_position(light.global_position)
	check(not camera.is_position_behind(light.global_position) and Rect2(Vector2.ZERO, size * Vector2(1.0, 0.76)).has_point(at),
			"seen at %s of %s" % [at, size])
	camera.free()


func _check_out() -> void:
	check_eq(_asleep(), 1.0, "out")
	check_eq(_core(&"energy"), 0.0, "no fire")
	check_eq((_level.get("_halo_material") as ShaderMaterial).get_shader_parameter(&"strength"), 0.0, "no halo")
	check_eq(_fire_lost(), 1.0, "nor its light on the room")
	check_eq((_level.get("_core_lamp") as OmniLight3D).light_energy, 0.0, "nor on who is there")
	check(_mirrored().is_equal_approx(Color(0.0, 0.0, 0.0, _mirrored().a)), "nor in the shine of the floor")
	check(_level.look.key.light_energy >= Reactor.KEY_ENERGY, "but it is not dark")


func _check_awake() -> void:
	check_eq(_asleep(), 0.0, "awake")
	check_near(_core(&"energy"), Reactor.CORE_ENERGY, 0.001, "its fire")
	check_eq(_fire_lost(), 0.0, "its light")
	check(_mirrored().r > 1.0, "the floor shows it")
	check_near((_level.get("_core_lamp") as OmniLight3D).light_energy, Reactor.CORE_LAMP_ENERGY, 0.001)


func _asleep() -> float:
	return _core(&"asleep")


func _core(value: StringName) -> float:
	return (_level.get("_core_material") as ShaderMaterial).get_shader_parameter(value)


func _mirrored() -> Color:
	return (_level.look.get("_floors") as Array[ShaderMaterial])[0].get_shader_parameter(&"ball_light")


## The same in all the materials of the room and in its lines of light.
func _fire_lost() -> float:
	var found: Array = []
	var materials: Array[ShaderMaterial] = []
	materials.append_array(_level.look.get("_materials") as Array[ShaderMaterial])
	materials.append_array(_level.look.get("_neons") as Array[ShaderMaterial])
	for material: ShaderMaterial in materials:
		if material.get_shader_parameter(&"fire_lost") not in found:
			found.append(material.get_shader_parameter(&"fire_lost"))
	check_eq(found.size(), 1, "all the same")
	return found[0]


func _seconds(seconds: float) -> void:
	for i: int in roundi(seconds * 60.0):
		await tree.process_frame


func test_is_inside_knows_the_limits() -> void:
	await _setup()
	check(not _level.is_inside(Vector3(0, 0, -19)), "the pit is outside")
	check(not _level.is_inside(Vector3(0, 0, 40)), "beyond the wall is outside")
	check(not _level.is_inside(Vector3(27, 0, 27)), "the corners of the box are outside")
	check(not _level.is_inside(Vector3(0, -5, 10)), "below the floor is outside")
	check(not _level.is_inside(Vector3(-9.5, 0.5, 6.5)), "the inside of a cover is outside")
	check(_level.is_inside(Vector3(-9.5, 4.0, 6.5)), "above a cover is inside")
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
		if file.get_extension() in ["png", "jpg", "hdr"]:
			var texture: Texture2D = load(path)
			check(texture != null and maxi(texture.get_width(), texture.get_height())
					<= (MAX_ATLAS if file.begins_with("debris_") else MAX_TEXTURE),
					"%s is too big or cannot be loaded" % path)
	for subdir: String in DirAccess.get_directories_at(dir):
		total += _check_files(dir.path_join(subdir))
	return total


func _setup() -> void:
	_level = Reactor.new()
	tree.root.add_child(_level)
	await tree.physics_frame
	await tree.physics_frame


func _teardown() -> void:
	_level.free()

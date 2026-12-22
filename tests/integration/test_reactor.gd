extends TestCase
## What only the reactor room has, and the files of assets/. The rest is in test_levels.gd.

const ASSETS: String = "res://assets"
const MAX_FILE: int = 50_000_000
const MAX_ASSETS: int = 120_000_000
const MAX_TEXTURE: int = 1024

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
		if file.get_extension() in ["png", "hdr"]:
			var texture: Texture2D = load(path)
			check(texture != null and maxi(texture.get_width(), texture.get_height()) <= MAX_TEXTURE,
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

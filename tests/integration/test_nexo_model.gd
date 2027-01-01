extends TestCase
## The body of the companion: what is seen of it, for each thing that it is told.

const EVERY: float = 1.0 / 60.0

var _nexo: NexoModel


func test_it_is_cheap_to_draw() -> void:
	_show()
	var drawn: int = 0
	for part: MeshInstance3D in _nexo.find_children("*", "MeshInstance3D", true, false) as Array[Node]:
		check(part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "it casts no shadow")
		drawn += int(part.is_visible_in_tree())
	check(drawn == 1, "all of it is a draw, and there are %d" % drawn)
	var mesh: ArrayMesh = NexoModel.MESH
	@warning_ignore("integer_division")
	var triangles: int = mesh.surface_get_array_index_len(0) / 3
	check(mesh.get_surface_count() == 1 and triangles < 6000, "it has %d triangles" % triangles)
	for map: StringName in [&"albedo_map", &"orm_map", &"normal_map"] as Array[StringName]:
		var texture: Texture2D = NexoModel.BASE.get_shader_parameter(map)
		check(texture != null and texture.get_width() <= 512, "%s is small" % map)
	var size: Vector3 = mesh.get_aabb().size * NexoModel.SIZE
	check(size.x < 0.7 and size.y < 0.35, "it is small: %s" % size)
	_nexo.free()


func test_each_mood_is_seen_from_the_front_and_from_behind() -> void:
	_show()
	var seen: Dictionary[String, StringName] = {}
	for mood: StringName in NexoModel.MOODS:
		_nexo.show_mood(mood)
		_pass(2.0)
		var eye: String = "%.1f %.1f %.1f %.1f" % [_nexo.now(NexoModel.EYE), _nexo.now(NexoModel.LID), _nexo.now(NexoModel.SMILE), _nexo.now(NexoModel.OPEN)]
		var pose: String = "%.1f %.1f" % [_nexo.now(NexoModel.FIN), _nexo.now(NexoModel.TAIL)]
		check(not seen.has(eye), "%s has the eye of %s" % [mood, seen.get(eye)])
		check(not seen.has(pose), "%s has the pose of %s" % [mood, seen.get(pose)])
		seen[eye] = mood
		seen[pose] = mood
	_nexo.free()


func test_it_is_never_red_nor_as_an_enemy() -> void:
	for mood: StringName in NexoModel.MOODS:
		var color: Color = NexoModel.MOODS[mood]["color"]
		check(color.g >= 0.6, "%s is not red, violet nor pink: %s" % [mood, color])
		check(color.b >= 0.6 or color.r >= 0.9, "%s is not green: %s" % [mood, color])


func test_an_unknown_mood_is_calm() -> void:
	_show()
	_nexo.show_mood(&"happy")
	_nexo.show_mood(&"nonsense")
	_pass(2.0)
	check_near(_nexo.now(NexoModel.EYE), NexoModel.MOODS[&"calm"][NexoModel.EYE] as float, 0.02)
	_nexo.free()


func test_it_looks_where_it_is_told() -> void:
	_show()
	for at: Vector3 in [Vector3(5.0, 0.0, 0.0), Vector3(-3.0, 1.0, 4.0), Vector3(0.0, 0.0, -6.0)] as Array[Vector3]:
		_nexo.look_at_point(at)
		_pass(2.0)
		var way: Vector3 = _nexo.facing()
		check(Vector2(way.x, way.z).normalized().dot(Vector2(at.x, at.z).normalized()) > 0.97, "it looks to %s: %s" % [at, way])
	_nexo.look_at_point(_nexo.global_position)
	_nexo.look_at_point(Vector3.INF)
	_pass(1.0)
	check(_nexo.facing().is_finite(), "looking nowhere is no trouble")
	_nexo.free()


func test_it_points_and_carries_only_if_told() -> void:
	_show()
	_nexo.point_at(Vector3(4.0, 0.0, 0.0))
	_pass(0.1)
	check(_nexo.pointer.visible, "it points")
	check((-_nexo.pointer.global_basis.z).dot(Vector3.RIGHT) > 0.99, "and there")
	_nexo.point_at(_nexo.global_position + Vector3.UP * 5.0)
	_pass(0.1)
	check((-_nexo.pointer.global_basis.z).dot(Vector3.UP) > 0.99, "also right up")
	_nexo.point_at(Vector3.INF)
	_pass(0.1)
	check(not _nexo.pointer.visible, "no more")
	var piece: Debris = Debris.new()
	_nexo.carry(piece)
	check(_nexo.cord.visible, "it holds it")
	_nexo.carry(null)
	check(not _nexo.cord.visible, "it lets it go")
	piece.free()
	_nexo.free()


func _show() -> void:
	_nexo = NexoModel.new()
	tree.root.add_child(_nexo)


func _pass(seconds: float) -> void:
	for i: int in roundi(seconds / EVERY):
		_nexo._physics_process(EVERY)

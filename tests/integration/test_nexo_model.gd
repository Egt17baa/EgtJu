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
	check(size.x < 0.8 and size.y < 0.35, "it is small: %s" % size)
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


## However far behind it has to look: as a head turns, and it does not go past.
func test_it_turns_without_a_jerk() -> void:
	_show()
	_nexo.look_at_point(Vector3(0.0, 0.0, -9.0))
	_pass(1.0)
	var behind: Vector3 = Vector3(0.5, 2.0, 9.0)
	_nexo.look_at_point(behind)
	var last: Vector3 = _nexo.facing()
	var before: float = 0.0
	var fastest: float = 0.0
	var sharpest: float = 0.0
	var furthest: float = 0.0
	for i: int in 60:
		_pass(EVERY)
		var turned: float = last.angle_to(_nexo.facing()) / EVERY
		fastest = maxf(fastest, turned)
		sharpest = maxf(sharpest, absf(turned - before))
		before = turned
		last = _nexo.facing()
		furthest = maxf(furthest, wrapf(atan2(-last.x, -last.z), -TAU, 0.0))
	check(fastest < 8.5 and fastest > 4.0, "%.1f radians per second" % fastest)
	check(sharpest < 2.5, "it starts and stops little by little: %.1f" % sharpest)
	check(Vector2(last.x, last.z).normalized().dot(Vector2(behind.x, behind.z).normalized()) > 0.99, "it is there: %s" % last)
	_nexo.free()


## Eager, proud and happy look the same from behind in a still picture: each one has a gesture of its own.
func test_each_joy_has_its_gesture() -> void:
	_show()
	var hops: Dictionary[StringName, float] = {}
	var sides: Dictionary[StringName, float] = {}
	var wags: Dictionary[StringName, int] = {}
	var rolls: Dictionary[StringName, float] = {}
	var head: Node3D = _nexo.get(&"_head")
	for mood: StringName in NexoModel.MOODS:
		_nexo.show_mood(&"calm")
		_nexo.look_at_point(Vector3(0.0, 0.0, -9.0))
		_pass(3.0)
		_nexo.show_mood(mood)
		var way: float = 0.0
		var rolled: float = 0.0
		var last: float = head.rotation.z
		for i: int in 90:
			_pass(EVERY)
			hops[mood] = maxf(hops.get(mood, 0.0), head.position.y)
			sides[mood] = maxf(sides.get(mood, 0.0), absf(head.position.x))
			var yaw: float = -_nexo.facing().x
			if absf(yaw) > 0.25 and signf(yaw) != way:
				way = signf(yaw)
				wags[mood] = wags.get(mood, 0) + 1
			rolled += angle_difference(last, head.rotation.z)
			last = head.rotation.z
		rolls[mood] = absf(rolled)
	for mood: StringName in NexoModel.MOODS:
		check_eq(wags.get(mood, 0) >= 4, mood == &"eager", "%s wags all of it %d times" % [mood, wags.get(mood, 0)])
		check_eq(hops[mood] > 0.15 and sides[mood] < 0.05, mood == &"proud", "%s hops %.2f" % [mood, hops[mood]])
		check_eq(rolls[mood] > 5.5 and hops[mood] > 0.25 and sides[mood] > 0.12, mood == &"happy", "%s loops: %.1f" % [mood, rolls[mood]])
	_nexo.free()


## The same gestures, without what would bother who is easily dizzy.
func test_in_the_comfort_mode_it_is_calmer() -> void:
	_show()
	var head: Node3D = _nexo.get(&"_head")
	for comfort: bool in [true, false] as Array[bool]:
		Settings.data.comfort = comfort
		var moved: Dictionary[StringName, float] = {}
		for mood: StringName in [&"eager", &"proud", &"happy"] as Array[StringName]:
			_nexo.show_mood(&"calm")
			_nexo.look_at_point(Vector3(0.0, 0.0, -9.0))
			_pass(3.0)
			_nexo.show_mood(mood)
			for i: int in 90:
				_pass(EVERY)
				moved[mood] = maxf(moved.get(mood, 0.0), head.position.length() if mood != &"eager" else absf(_nexo.facing().x))
				check(not comfort or absf(head.rotation.z) < 0.3, "it does not roll")
		check(moved[&"proud"] > 0.07 and moved[&"happy"] > 0.07 and moved[&"eager"] > 0.12, "each one is seen: %s" % moved)
		for mood: StringName in moved:
			check_eq(moved[mood] < 0.24 and (mood != &"proud" or moved[mood] < 0.15), comfort, "%s moves %.2f" % [mood, moved[mood]])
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

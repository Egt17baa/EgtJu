extends TestCase
## What the first two rooms of the story, the dock and the cargo deck, have of their own. The rest is in test_levels.gd.

## Things of the demo, rusty or with words on them, that these rooms do without.
const OLD: Array[String] = ["door", "door_reactor", "set_asphalt", "tile_tech_panels", "trim_misc_2", "mi_paddedwall", "container2",
		"container3", "container4", "scifi_car", "reactor_emitter", "tile_simple_floor", "tile_default_metal", "tile_painted_gun_metal"]
## How far from where the reader is there has to be something of it.
const NEAR: float = 0.7
## The color of the lines of a room that does not say another: that of neon.gdshader.
const LINES: Color = Color(0.04, 0.72, 1.0)

var _level: Level


## Each one has lines of light of its own color, so that they are told apart from each other and from the rest.
func test_each_room_has_its_color() -> void:
	var colors: Array[Color] = []
	for script: GDScript in [Dock, CargoDeck, Reactor] as Array[GDScript]:
		_setup(script)
		var lines: ShaderMaterial = _material("neon")
		check(lines != null, "%s has lines of light" % script.get_global_name())
		if lines != null:
			var cold: Variant = lines.get_shader_parameter(&"cold")
			colors.append(cold as Color if cold != null else LINES)
		_level.free()
	for i: int in colors.size():
		for j: int in i:
			var apart: Vector3 = Vector3(colors[i].r, colors[i].g, colors[i].b) - Vector3(colors[j].r, colors[j].g, colors[j].b)
			check(apart.length() > 0.2, "%s and %s are told apart" % [colors[i], colors[j]])


func test_nothing_of_the_old_rooms_is_left() -> void:
	for script: GDScript in [Dock, CargoDeck, Reactor] as Array[GDScript]:
		_setup(script)
		for title: String in OLD:
			for floor_too: String in ["", "_floor"] as Array[String]:
				check(_material(title + floor_too) == null, "%s without %s" % [script.get_global_name(), title + floor_too])
		_level.free()


## The way into the reactor is closed, and what opens it is beside it, where one can walk up to it.
func test_the_door_to_the_reactor_has_a_reader() -> void:
	_setup(CargoDeck)
	var limits: AABB = _level.bounds
	check(CargoDeck.DOOR.z < limits.position.z, "the door is beyond where one walks")
	check(CargoDeck.READER.x > CargoDeck.DOOR.x + 4.0 and CargoDeck.READER.x < limits.end.x, "the reader is to its right")
	check(CargoDeck.READER.distance_to(Vector3(CargoDeck.READER.x, CargoDeck.READER.y, limits.position.z)) < 2.5, "and one gets near it")
	for at: Vector3 in [CargoDeck.DOOR, CargoDeck.READER] as Array[Vector3]:
		check(_nearest(at) < NEAR, "there is something at %s" % at)
	_level.free()


func _setup(script: GDScript) -> void:
	_level = script.new()
	tree.root.add_child(_level)


func _material(title: String) -> ShaderMaterial:
	for mesh: MeshInstance3D in _level.find_children("*", "MeshInstance3D", true, false) as Array[Node]:
		for surface: int in mesh.mesh.get_surface_count():
			var material: Material = mesh.mesh.surface_get_material(surface)
			if material != null and material.resource_path.get_file() == title + ".tres":
				return mesh.get_active_material(surface) as ShaderMaterial
	return null


func _nearest(at: Vector3) -> float:
	var nearest: float = INF
	for mesh: MeshInstance3D in _level.find_children("*", "MeshInstance3D", true, false) as Array[Node]:
		for point: Vector3 in mesh.mesh.get_faces():
			nearest = minf(nearest, (mesh.global_transform * point).distance_to(at))
	return nearest

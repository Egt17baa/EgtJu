class_name TestLevel
extends Level
## A plain place that answers to every name that the story uses, for the tests: boxes and flat
## colours, without anything of the real ones. The hangar, the square and the rock are three of them;
## enter() puts them in the place of the real ones, whatever these have by then.

const FLOOR: Color = Color(0.62, 0.66, 0.7)

## What has happened here, in order, and what was only put back.
var acts: Array[StringName] = []
var restored: Array[StringName] = []
var is_story: bool = false
var _loads: Dictionary[StringName, Node3D] = {}
## Of each load, its body, and where it is solid: nobody bumps into it while it is towed.
var _load_bodies: Dictionary[StringName, StaticBody3D] = {}
var _load_places: Dictionary[StringName, Transform3D] = {}


## From here on, and until leave(), the game goes to these.
static func enter() -> void:
	Place.guests[&"hangar"] = load("res://tests/places/test_hangar.gd")
	Place.guests[&"plaza"] = load("res://tests/places/test_plaza.gd")
	Place.guests[&"beach"] = load("res://tests/places/test_beach.gd")


## Only where the real one does not know the names of the story yet: once it does, it is the one that
## has to pass.
static func enter_where_missing(root: Node) -> void:
	enter()
	var known: Dictionary[StringName, StringName] = {&"hangar": &"lane", &"plaza": &"blanket", &"beach": &"stones"}
	for id: StringName in known:
		var guest: GDScript = Place.guests[id]
		Place.guests.erase(id)
		if Place.resolve(id) == id:
			var real: Level = Place.create(id) as Level
			root.add_child(real)
			var is_ready: bool = real.point(known[id]).is_finite()
			real.free()
			if is_ready:
				continue
		Place.guests[id] = guest


static func leave() -> void:
	Place.guests.clear()


func apply_quality(_quality: SettingsData.Quality) -> void:
	pass


func begin_act(id: StringName) -> void:
	acts.append(id)
	_change(id)


func restore_acts(ids: Array[StringName]) -> void:
	restored.append_array(ids)
	for id: StringName in ids:
		_change(id)


func set_story(is_on: bool) -> void:
	is_story = is_on


func forget() -> void:
	acts.clear()
	restored.clear()


func tow_load(id: StringName) -> Node3D:
	return _loads.get(id)


func _physics_process(_delta: float) -> void:
	for id: StringName in _loads:
		if not _loads[id].transform.is_equal_approx(_load_places[id]):
			_load_bodies[id].collision_layer = 0


## Put down there, or put back. turn: its yaw.
func _put_load(id: StringName, at: Vector3, turn: float = 0.0) -> void:
	_loads[id].transform = Transform3D(Basis(Vector3.UP, turn), at)
	_load_places[id] = _loads[id].transform
	_load_bodies[id].collision_layer = LAYER_WORLD


## What an act leaves behind.
func _change(_id: StringName) -> void:
	pass


# ---- To build it

func _add_world(sky: Color, light: Color) -> void:
	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = light
	environment.ambient_light_energy = 0.7
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var lamp: DirectionalLight3D = DirectionalLight3D.new()
	lamp.light_color = light
	lamp.shadow_enabled = true
	add_child(lamp)
	lamp.look_at_from_position(Vector3(4, 12, 6), Vector3.ZERO)


func _add_points(points: Dictionary[StringName, Vector2]) -> void:
	for id: StringName in points:
		_points[id] = Vector3(points[id].x, 0.0, points[id].y)


func _add_block(at: Vector2, size: Vector3, color: Color = Color(0.4, 0.45, 0.55)) -> void:
	var middle: Transform3D = Transform3D(Basis.IDENTITY, Vector3(at.x, size.y / 2.0, at.y))
	_add_solid(middle, size)
	_paint(self, middle, size, color)


func _add_load(id: StringName, at: Vector2, size: Vector3, color: Color) -> void:
	var node: Node3D = Node3D.new()
	node.position = Vector3(at.x, 0.0, at.y)
	add_child(node)
	var middle: Transform3D = Transform3D(Basis.IDENTITY, Vector3.UP * size.y / 2.0)
	_paint(node, middle, size, color)
	_loads[id] = node
	_load_places[id] = node.transform
	_load_bodies[id] = _add_body(LAYER_WORLD, String(id))
	_load_bodies[id].reparent(node, false)
	_add_box(_load_bodies[id], middle, size)


func _add_floor(outline: Rect2) -> void:
	var middle: Vector3 = Vector3(outline.get_center().x, -1.0, outline.get_center().y)
	var size: Vector3 = Vector3(outline.size.x, 2.0, outline.size.y)
	_add_box(_solids, Transform3D(Basis.IDENTITY, middle), size)
	_paint(self, Transform3D(Basis.IDENTITY, middle), size, FLOOR)
	# To see how fast one goes.
	for x: int in range(ceili(outline.position.x / 4.0), floori(outline.end.x / 4.0) + 1):
		for z: int in range(ceili(outline.position.y / 4.0), floori(outline.end.y / 4.0) + 1):
			_paint(self, Transform3D(Basis.IDENTITY, Vector3(x * 4.0, 0.005, z * 4.0)), Vector3(0.5, 0.01, 0.5), Color(0.35, 0.4, 0.5))


static func _paint(to: Node3D, at: Transform3D, size: Vector3, color: Color) -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_color = color
	box.material = paint
	var seen: MeshInstance3D = MeshInstance3D.new()
	seen.mesh = box
	seen.transform = at
	to.add_child(seen)


static func _outline(rect: Rect2) -> PackedVector2Array:
	return [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]

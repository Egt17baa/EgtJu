class_name BeachLife
extends Node3D
## What lives on the rock of the station: plants that shine, along the edge where nobody walks, the dust that the wind takes, and three medusas
## that cross the void, without haste, as large as houses. In a fight the flowers close and the medusas go dark; a heavy blow bends what is near
## it, and the dust runs. Once it is over they open again, and the medusas shine the more. Nobody can touch any of it. Low goes without it.
## tools/blender/beach_life.py makes what is seen.

const SCENE: PackedScene = preload("res://assets/vortice/places/beach_life.glb")
const SHADER: Shader = preload("res://src/levels/beach_life.gdshader")
const STREAM_SHADER: Shader = preload("res://src/levels/dust_stream.gdshader")

const CALM_SECONDS: float = 3.0
## Towards where it blows, x and z.
const WIND: Vector2 = Vector2(0.86, 0.50)
const PLANTS: int = 64
## How far out of where one walks they are, from the line that nobody crosses.
const PLANTS_OUT: Vector2 = Vector2(0.35, 0.75)
const PLANT_SCALE: Vector2 = Vector2(0.75, 1.35)
const THREADS: int = 54
const THREAD: Vector2 = Vector2(3.0, 0.20)
## Where they start, from the middle of the field.
const THREADS_FAR: Vector2 = Vector2(27.0, 34.0)
## Of each medusa: how far it is from the field, its height, how wide it is, and where it starts, in turns.
const MEDUSAS: Array[Vector4] = [Vector4(78.0, 21.0, 7.0, 0.0), Vector4(92.0, 33.0, 9.0, 0.36), Vector4(70.0, 12.0, 5.0, 0.68)]
const MIDDLE: Vector3 = Vector3(0.0, 0.0, -14.0)
## They go between these two turns, beside the hole and never before it: there is land to the east. In so many seconds.
const ARC: Vector2 = Vector2(-1.45, -0.42)
const ARC_SECONDS: float = 420.0

## There is a fight.
var is_alarmed: bool = false
## How closed the flowers are, and how strong the medusas shine.
var closed: float = 0.0
var pulse: float = 1.0
var shock: float = 0.0
var medusas: PackedVector3Array = []
var plants: PackedVector3Array = []

var _calm: float = CALM_SECONDS
var _gladness: float = 0.0
var _gust: float = 1.0
var _clock: float = 0.0
var _time: float = 0.0
var _material: ShaderMaterial = ShaderMaterial.new()
var _stream: ShaderMaterial = ShaderMaterial.new()
var _medusa_items: MultiMesh


## walk: what can be walked of the rock.
func _init(walk: PackedVector2Array) -> void:
	name = "BeachLife"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_material.shader = SHADER
	_material.set_shader_parameter(&"wind", WIND.normalized())
	_stream.shader = STREAM_SHADER
	_stream.set_shader_parameter(&"wind", WIND.normalized())
	_stream.set_shader_parameter(&"reach", THREADS_FAR.x * 2.0)
	var made: Node = SCENE.instantiate()
	_add_plants(walk, _mesh(made, "plant"))
	_medusa_items = _add("Medusas", _mesh(made, "medusa"), MEDUSAS.size(), _material, AABB(Vector3(-110, -30, -120), Vector3(220, 90, 220)))
	made.free()
	_add_threads()
	medusas.resize(MEDUSAS.size())
	_process(0.0)


func _add_plants(walk: PackedVector2Array, mesh: Mesh) -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 12
	var items: MultiMesh = _add("Plants", mesh, PLANTS, _material, AABB(Vector3(-32, -1, -66), Vector3(64, 4, 96)))
	var ring: Curve2D = Curve2D.new()
	for corner: Vector2 in walk:
		ring.add_point(corner)
	ring.add_point(walk[0])
	var long: float = ring.get_baked_length()
	# In tufts of four, that are not all as far from each other.
	@warning_ignore("integer_division")
	var tufts: int = PLANTS / 4
	while plants.size() < PLANTS:
		@warning_ignore("integer_division")
		var tuft: int = plants.size() / 4
		var along: float = fposmod((tuft + 0.35 * sin(tuft * 2.3)) / tufts * long + random.randf_range(-1.6, 1.6), long)
		var at: Vector2 = ring.sample_baked(along)
		var ahead: Vector2 = (ring.sample_baked(fposmod(along + 0.2, long)) - at).normalized()
		var out: Vector2 = Vector2(ahead.y, -ahead.x)
		if Geometry2D.is_point_in_polygon(at + out * 0.3, walk):
			out = -out
		at += out * random.randf_range(PLANTS_OUT.x, PLANTS_OUT.y)
		# In a nook of the edge, out of one side is within the other.
		if Geometry2D.is_point_in_polygon(at, walk) or ring.get_closest_point(at).distance_to(at) < PLANTS_OUT.x - 0.05:
			continue
		var scaled_by: float = random.randf_range(PLANT_SCALE.x, PLANT_SCALE.y)
		items.set_instance_transform(plants.size(), Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * scaled_by), Vector3(at.x, 0.0, at.y)))
		items.set_instance_custom_data(plants.size(), Color(random.randf(), 0.0, 0.0))
		plants.append(Vector3(at.x, 0.0, at.y))


func _add_threads() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 31
	var strip: PlaneMesh = PlaneMesh.new()
	strip.orientation = PlaneMesh.FACE_Z
	strip.size = THREAD
	strip.subdivide_width = 7
	var items: MultiMesh = _add("Threads", strip, THREADS, _stream, AABB(Vector3(-40, -1, -70), Vector3(80, 4, 110)))
	var ahead: Vector2 = WIND.normalized()
	for i: int in THREADS:
		var across: float = random.randf_range(-THREADS_FAR.y, THREADS_FAR.y)
		var from: Vector2 = Vector2(0.0, -16.0) - ahead * THREADS_FAR.x + Vector2(-ahead.y, ahead.x) * across
		items.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(from.x, 0.0, from.y)))
		items.set_instance_custom_data(i, Color(random.randf(), random.randf_range(0.085, 0.14), random.randf_range(0.10, 0.50)))


func _process(delta: float) -> void:
	_time += delta
	_calm = 0.0 if is_alarmed else _calm + delta
	var is_scared: bool = _calm < CALM_SECONDS
	_gladness = move_toward(_gladness, 0.0, delta / 7.0)
	shock = move_toward(shock, 0.0, delta * 1.3)
	_gust = lerpf(_gust, 1.0 + 1.6 * shock + 0.35 * sin(_time * 0.37) * sin(_time * 0.23), 1.0 - exp(-delta * 2.5))
	_clock += delta * _gust
	closed = move_toward(closed, 1.0 if is_scared else 0.0, delta * (2.2 if is_scared else 0.4))
	pulse = move_toward(pulse, 0.25 if is_scared else 1.0 + 0.9 * _gladness, delta * 0.5)
	_material.set_shader_parameter(&"gust", _gust)
	_material.set_shader_parameter(&"closed", smoothstep(0.0, 1.0, closed))
	_material.set_shader_parameter(&"shock", shock)
	_material.set_shader_parameter(&"pulse", pulse)
	_stream.set_shader_parameter(&"gust", _gust)
	_stream.set_shader_parameter(&"clock", _clock)
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera != null:
		var ahead: Vector3 = -camera.global_basis.z
		_material.set_shader_parameter(&"visitor", camera.global_position + Vector3(ahead.x, 0.0, ahead.z).normalized() * 3.0)
	for i: int in MEDUSAS.size():
		_drift(i)


## From one end of its arc to the other, and back.
func _drift(index: int) -> void:
	var one: Vector4 = MEDUSAS[index]
	medusas[index] = _medusa_at(one, _time)
	var ahead: Vector3 = _medusa_at(one, _time + 1.0) - medusas[index]
	# They lean to where they go.
	var turned: Basis = Basis(Vector3.UP, atan2(ahead.x, ahead.z)) * Basis(Vector3.RIGHT, 0.22)
	_medusa_items.set_instance_transform(index, Transform3D(turned.scaled(Vector3.ONE * one.z), medusas[index]))
	_medusa_items.set_instance_custom_data(index, Color(one.w, 0.0, 0.0))


static func _medusa_at(one: Vector4, time: float) -> Vector3:
	var part: float = 0.5 - 0.5 * cos((time / ARC_SECONDS + one.w) * TAU)
	var turn: float = lerpf(ARC.x, ARC.y, part)
	return MIDDLE + Vector3(sin(turn) * one.x, one.y + 2.0 * sin(time * 0.11 + one.w * 9.0), -cos(turn) * one.x)


## See Level.feel().
func feel(what: Level.Feeling, at: Vector3, strength: float) -> void:
	match what:
		Level.Feeling.WAVE:
			_calm = 0.0
		Level.Feeling.CALM:
			_gladness = 1.0
		Level.Feeling.BLOW:
			if strength >= shock:
				shock = strength
				_material.set_shader_parameter(&"blow", at)


static func _mesh(made: Node, title: String) -> Mesh:
	return (made.get_node(NodePath(title)) as MeshInstance3D).mesh


func _add(title: String, mesh: Mesh, count: int, material: ShaderMaterial, room: AABB) -> MultiMesh:
	var items: MultiMesh = MultiMesh.new()
	items.transform_format = MultiMesh.TRANSFORM_3D
	items.use_custom_data = true
	items.mesh = mesh
	items.instance_count = count
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.name = title
	node.multimesh = items
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = room
	add_child(node)
	return items

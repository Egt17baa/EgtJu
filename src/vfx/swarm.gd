class_name Swarm
extends MultiMeshInstance3D
## Many small things in a single draw. The processor writes each one once, when it is born:
## where it is from then on depends only on its age, and its shader works it out. There is a
## fixed number of them: before the new ones need the place of the oldest, those sink.

## What an item that stays until its place is needed has for an end.
const NEVER: float = 1.0e9
const SINK_SECONDS: float = 2.0
## Of all of them, how many are sinking or gone when the swarm is full.
const RETIRED: int = 8

## In seconds of game.
var clock: float = 0.0
## How many can be there at once, up to those that it was made with.
var limit: int = 0:
	set(value):
		if value != limit:
			limit = value
			clear()

var _items: Array[Transform3D] = []
var _next: int = 0
var _used: int = 0


func _init(mesh: Mesh, material: ShaderMaterial, count: int) -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	multimesh.instance_count = count
	# Its transforms are not really so: the engine cannot tell where anything is.
	custom_aabb = AABB(Vector3.ONE * -200.0, Vector3.ONE * 400.0)
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_items.resize(count)
	limit = count


func tick(delta: float) -> void:
	clock += delta
	if _used > 0:
		(material_override as ShaderMaterial).set_shader_parameter(&"clock", clock)


## The first and the third columns are whatever its shader expects. The second is its birth,
## its end and a random number.
func add(first: Vector3, third: Vector3, at: Vector3, seconds: float = NEVER, custom: Color = Color.BLACK) -> void:
	var end: float = NEVER if seconds >= NEVER else clock + seconds
	_items[_next] = Transform3D(Basis(first, Vector3(clock, end, randf()), third), at)
	multimesh.set_instance_transform(_next, _items[_next])
	multimesh.set_instance_custom_data(_next, custom)
	_next = (_next + 1) % limit
	if _used < limit:
		_used += 1
		multimesh.visible_instance_count = _used
		# Whatever is new has to know the time.
		(material_override as ShaderMaterial).set_shader_parameter(&"clock", clock)
	@warning_ignore("integer_division")
	_retire((_next + limit / RETIRED) % limit)


func clear() -> void:
	# From the beginning, so that it never gets too long to be exact.
	clock = 0.0
	_next = 0
	_used = 0
	multimesh.visible_instance_count = 0


## How many are there now.
func count() -> int:
	var total: int = 0
	for i: int in _used:
		if _items[i].basis.y.y > clock:
			total += 1
	return total


func item(i: int) -> Transform3D:
	return _items[i]


func _retire(i: int) -> void:
	if i >= _used or _items[i].basis.y.y <= clock + SINK_SECONDS:
		return
	var old: Transform3D = _items[i]
	old.basis.y.y = clock + SINK_SECONDS
	_items[i] = old
	multimesh.set_instance_transform(i, old)

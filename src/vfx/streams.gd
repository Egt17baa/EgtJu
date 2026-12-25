class_name Streams
extends MultiMeshInstance3D
## The threads of light between the hole and the pieces that it holds or pulls. All of them in a single draw.

const MAX: int = 14
const STEPS: int = 14
## Of those that it only pulls, how much is seen of theirs.
const PULLED_POWER: float = 0.55
## How fast each one comes and goes, by second.
const RATE: float = 5.0
## Ticks since the vortex pulled a piece for the last time.
const PULL_MEMORY: int = 3
const FLOW_SPEED: float = 0.7

var _material: ShaderMaterial = VfxKit.material("stream")
## By the id of its piece, which can be freed at any time, how much is seen of each thread.
var _power: Dictionary[int, float] = {}
var _flow: float = 0.0
## What each instance has: where it starts and how bright it is.
var _threads: Array[Vector4] = []


func _init() -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = VfxKit.strip(STEPS)
	multimesh.instance_count = MAX
	multimesh.visible_instance_count = 0
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	# They are already where each piece is seen.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Its shader bends each one: the engine cannot tell where they are.
	custom_aabb = AABB(Vector3.ONE * -200.0, Vector3.ONE * 400.0)


## center and radius: of the hole. amount: how much is seen of all of them, from 0 to 1.
func follow(center: Vector3, radius: float, amount: float, delta: float) -> void:
	_flow += delta * FLOW_SPEED
	var tick: int = Engine.get_physics_frames()
	for piece: Debris in Debris.active:
		if _power.size() < MAX and _wanted(piece, tick) > 0.0 and not _power.has(piece.get_instance_id()):
			_power[piece.get_instance_id()] = 0.0
	_threads.clear()
	for id: int in _power.keys() as Array[int]:
		var piece: Debris = instance_from_id(id) as Debris
		if piece != null and not piece.is_inside_tree():
			piece = null
		var power: float = 0.0 if piece == null else move_toward(_power[id], _wanted(piece, tick), RATE * delta)
		if piece == null or (power <= 0.0 and delta > 0.0):
			_power.erase(id)
			continue
		_power[id] = power
		_add(piece.get_global_transform_interpolated().origin, power * amount, fposmod(id * 0.37, 1.0))
	multimesh.visible_instance_count = _threads.size()
	visible = not _threads.is_empty()
	if visible:
		_material.set_shader_parameter(&"center", center)
		_material.set_shader_parameter(&"end_radius", radius)
		_material.set_shader_parameter(&"flow", _flow)


## One of them, so that it gets compiled.
func warm_up(at: Vector3) -> void:
	_threads.clear()
	_add(at, 1.0, 0.0)
	multimesh.visible_instance_count = 1
	show()


func clear() -> void:
	_power.clear()
	_threads.clear()
	multimesh.visible_instance_count = 0
	hide()


## How many there are now.
func count() -> int:
	return _threads.size()


## Where one starts and, in w, how bright it is.
func thread(i: int) -> Vector4:
	return _threads[i]


func _add(at: Vector3, power: float, seed_value: float) -> void:
	multimesh.set_instance_transform(_threads.size(), Transform3D(Basis.IDENTITY, at))
	multimesh.set_instance_custom_data(_threads.size(), Color(power, seed_value, 0.0))
	_threads.append(Vector4(at.x, at.y, at.z, power))


func _wanted(piece: Debris, tick: int) -> float:
	if piece.state == Debris.State.ORBITING:
		return 1.0
	return PULLED_POWER if piece.state == Debris.State.LOOSE and tick - piece.pulled_tick < PULL_MEMORY else 0.0

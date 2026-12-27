class_name BeeCloud
extends MultiMeshInstance3D
## A cloud of bees, which knows nothing of where it is: it can be put in any place. Its bees come in groups, each one
## waiting around its own point. join() makes a group fly with the swarm, which goes after target; settle() makes it
## come to rest on something, and enter() makes it go in somewhere until none is seen.
## For only a number of bees after a point: join(add_group(40, from)) and then set target every frame.

const SHADER: Shader = preload("res://src/levels/bee_cloud.gdshader")
## The same as in the shader.
const TRAIL: int = 8
const MAX_GROUPS: int = 12
## Seconds of the trail: the last bee is that late.
const TRAIL_TIME: float = 0.9
const JOIN_TIME: float = 1.1
const SETTLE_TIME: float = 1.6
const ENTER_TIME: float = 2.0
## Metres in each second that a group goes to another point where to wait.
const MOVE_SPEED: float = 2.5
## Of a bee, in metres. Larger than a real one, or it would not be seen.
const LENGTH: float = 0.10
const STRIPES: Array[Color] = [Color(0.10, 0.06, 0.03), Color(1.7, 0.95, 0.12), Color(0.16, 0.09, 0.03), Color(1.9, 1.15, 0.2), Color(0.12, 0.07, 0.03)]
const WINGS: Color = Color(0.85, 0.95, 1.1)

## What the swarm goes after: set it as often as wanted.
var target: Vector3 = Vector3.ZERO
## The fastest that it goes, in metres in each second.
var speed: float = 4.0

var _material: ShaderMaterial = ShaderMaterial.new()
var _amounts: PackedInt32Array = []
var _waits: PackedVector3Array = []
var _waits_at: PackedVector3Array = []
var _joining: PackedFloat32Array = []
var _is_joined: Array[bool] = []
var _center: Vector3 = Vector3.ZERO
var _has_center: bool = false
var _past: PackedVector3Array = []
var _past_times: PackedFloat32Array = []
var _time: float = 0.0
var _settled: float = 0.0
var _is_settled: bool = false
var _inside: float = 0.0
var _is_inside: bool = false


func _init() -> void:
	name = "BeeCloud"
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shader puts its bees anywhere.
	custom_aabb = AABB(Vector3(-200.0, -50.0, -200.0), Vector3(400.0, 200.0, 400.0))
	_material.shader = SHADER
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = _create_bee()
	material_override = _material


## Some more bees, that wait around a point. Returns the number of the group.
func add_group(amount: int, at: Vector3) -> int:
	if _amounts.size() >= MAX_GROUPS:
		push_error("A swarm has no more than %d groups" % MAX_GROUPS)
		return MAX_GROUPS - 1
	_amounts.append(amount)
	_waits.append(at)
	_waits_at.append(at)
	_joining.append(0.0)
	_is_joined.append(false)
	_spread_out()
	_update()
	return _amounts.size() - 1


## A group goes to wait to another point. at_once: it is already there.
func move_group(group: int, at: Vector3, at_once: bool = false) -> void:
	_waits_at[group] = at
	if at_once:
		_waits[group] = at


## The group flies with the swarm. The swarm starts where its first group was.
func join(group: int, at_once: bool = false) -> void:
	if not _has_center:
		put(_waits[group])
	_is_joined[group] = true
	if at_once:
		_joining[group] = 1.0
	_update()


func has_joined(group: int) -> bool:
	return _is_joined[group]


## How many bees fly with the swarm.
func count() -> int:
	var total: int = 0
	for i: int in _amounts.size():
		total += _amounts[i] if _is_joined[i] else 0
	return total


## The middle of the swarm.
func center() -> Vector3:
	return _center


## The swarm is there, at once.
func put(at: Vector3) -> void:
	_center = at
	target = at
	_has_center = true
	_past.clear()
	_past_times.clear()


## All of it comes to rest on something of that size, until release().
func settle(at: Vector3, size: Vector3 = Vector3(0.22, 0.17, 0.22), at_once: bool = false) -> void:
	_material.set_shader_parameter(&"seat", at)
	_material.set_shader_parameter(&"seat_size", size)
	_is_settled = true
	if at_once:
		_settled = 1.0
	_update()


func release() -> void:
	_is_settled = false


## All of it goes in at that point, and is not seen again.
func enter(at: Vector3, at_once: bool = false) -> void:
	_material.set_shader_parameter(&"door", at)
	_is_inside = true
	if at_once:
		_inside = 1.0
	_update()


## If the last one has gone in.
func is_inside() -> bool:
	return _is_inside and _inside >= 1.0


## Every group waits again where it was put the first time, and nothing has happened.
func reset(places: PackedVector3Array) -> void:
	for i: int in _amounts.size():
		_waits[i] = places[i]
		_waits_at[i] = places[i]
		_joining[i] = 0.0
		_is_joined[i] = false
	_has_center = false
	_is_settled = false
	_settled = 0.0
	_is_inside = false
	_inside = 0.0
	_update()


func _process(delta: float) -> void:
	_time += delta
	_settled = move_toward(_settled, 1.0 if _is_settled else 0.0, delta / SETTLE_TIME)
	_inside = move_toward(_inside, 1.0 if _is_inside else 0.0, delta / ENTER_TIME)
	for i: int in _amounts.size():
		_joining[i] = move_toward(_joining[i], 1.0 if _is_joined[i] else 0.0, delta / JOIN_TIME)
		_waits[i] = _waits[i].move_toward(_waits_at[i], MOVE_SPEED * delta)
	if _has_center:
		# Slower when it is almost there.
		var way: Vector3 = target - _center
		_center += way.limit_length(minf(speed, way.length() * 3.0) * delta)
	_update()


func _update() -> void:
	_past.insert(0, _center)
	_past_times.insert(0, _time)
	while _past_times.size() > 2 and _time - _past_times[_past_times.size() - 2] > TRAIL_TIME:
		_past.resize(_past.size() - 1)
		_past_times.resize(_past_times.size() - 1)
	var trail: PackedVector3Array = []
	var from: int = 0
	for i: int in TRAIL:
		var wanted: float = _time - TRAIL_TIME * i / (TRAIL - 1)
		while from < _past_times.size() - 1 and _past_times[from] > wanted:
			from += 1
		trail.append(_past[from])
	var groups: Array[Vector4] = []
	for i: int in MAX_GROUPS:
		groups.append(Vector4(_waits[i].x, _waits[i].y, _waits[i].z, _joining[i]) if i < _waits.size() else Vector4.ZERO)
	_material.set_shader_parameter(&"trail", trail)
	_material.set_shader_parameter(&"groups", groups)
	_material.set_shader_parameter(&"spread", 0.28 + 0.052 * sqrt(float(count())))
	_material.set_shader_parameter(&"settled", _settled)
	_material.set_shader_parameter(&"inside", _inside)


## Each bee gets its own numbers, always the same ones.
func _spread_out() -> void:
	var total: int = 0
	for amount: int in _amounts:
		total += amount
	multimesh.instance_count = total
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 41
	var i: int = 0
	for group: int in _amounts.size():
		for bee: int in _amounts[group]:
			multimesh.set_instance_transform(i, Transform3D.IDENTITY)
			multimesh.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), float(group)))
			i += 1


## A body of six sides, with its stripes, and two wings. It flies towards +Z.
static func _create_bee() -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[Vector2] = [Vector2(-0.5, 0.02), Vector2(-0.28, 0.17), Vector2(-0.02, 0.20), Vector2(0.18, 0.16), Vector2(0.36, 0.15), Vector2(0.5, 0.04)]
	for i: int in rings.size() - 1:
		for k: int in 6:
			var a: float = TAU * k / 6.0
			var b: float = TAU * (k + 1) / 6.0
			var corners: PackedVector3Array = [Vector3(cos(a) * rings[i].y, sin(a) * rings[i].y, rings[i].x), Vector3(cos(b) * rings[i].y, sin(b) * rings[i].y, rings[i].x),
					Vector3(cos(b) * rings[i + 1].y, sin(b) * rings[i + 1].y, rings[i + 1].x), Vector3(cos(a) * rings[i + 1].y, sin(a) * rings[i + 1].y, rings[i + 1].x)]
			for corner: int in [0, 1, 2, 0, 2, 3] as Array[int]:
				# Lighter from above.
				var light: float = 0.75 + 0.9 * corners[corner].y
				tool.set_color(Color(STRIPES[i].r * light, STRIPES[i].g * light, STRIPES[i].b * light, 0.0))
				tool.add_vertex(corners[corner] * LENGTH)
	tool.set_color(Color(WINGS, 1.0))
	for side: float in [-1.0, 1.0] as Array[float]:
		for corner: Vector3 in [Vector3(0.05, 0.18, 0.12), Vector3(0.62, 0.26, 0.10), Vector3(0.50, 0.24, -0.24)] as Array[Vector3]:
			tool.add_vertex(Vector3(corner.x * side, corner.y, corner.z) * LENGTH)
	return tool.commit()

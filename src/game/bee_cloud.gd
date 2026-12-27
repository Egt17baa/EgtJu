class_name BeeCloud
extends MultiMeshInstance3D
## A swarm of bees, which knows nothing of where it is. Its bees come in groups, each one waiting
## around its own point. join() makes a group fly with the swarm, which goes after target, and
## enter() makes all of it go in somewhere until none is seen.
## Only specks for now, for the plain place of the tests: the square brings the real ones.

const LENGTH: float = 0.09
const JOIN_TIME: float = 1.1
const ENTER_TIME: float = 2.0
const COLOR: Color = Color(1.0, 0.62, 0.08)
## What each bee turns in a second, in radians, and how far from the middle it goes.
const TURN: Vector2 = Vector2(2.4, 4.8)

## What the swarm goes after: set it as often as wanted.
var target: Vector3 = Vector3.ZERO
## The fastest that it goes, in metres in each second.
var speed: float = 4.0

var _amounts: PackedInt32Array = []
var _waits: PackedVector3Array = []
var _joining: PackedFloat32Array = []
var _is_joined: Array[bool] = []
var _center: Vector3 = Vector3.ZERO
var _has_center: bool = false
var _door: Vector3 = Vector3.ZERO
var _is_inside: bool = false
var _inside: float = 0.0
var _time: float = 0.0
## Of each bee, what makes it unlike the others.
var _whims: PackedVector4Array = []
var _group_of: PackedInt32Array = []


func _init() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-200.0, -50.0, -200.0), Vector3(400.0, 200.0, 400.0))
	var bee: SphereMesh = SphereMesh.new()
	bee.radius = LENGTH / 3.0
	bee.height = LENGTH
	bee.radial_segments = 6
	bee.rings = 3
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_color = COLOR
	paint.emission_enabled = true
	paint.emission = COLOR
	paint.emission_energy_multiplier = 0.8
	bee.material = paint
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = bee


## Some more bees, that wait around a point. Returns the number of the group.
func add_group(amount: int, at: Vector3) -> int:
	_amounts.append(amount)
	_waits.append(at)
	_joining.append(0.0)
	_is_joined.append(false)
	for i: int in amount:
		_whims.append(Vector4(randf(), randf(), randf(), randf()))
		_group_of.append(_amounts.size() - 1)
	multimesh.instance_count = _whims.size()
	_place_all()
	return _amounts.size() - 1


## The group flies with the swarm. The swarm starts where its first group was.
func join(group: int, at_once: bool = false) -> void:
	if not _has_center:
		put(_waits[group])
	_is_joined[group] = true
	if at_once:
		_joining[group] = 1.0


func has_joined(group: int) -> bool:
	return _is_joined[group]


## How many bees fly with the swarm.
func count() -> int:
	var total: int = 0
	for i: int in _amounts.size():
		total += _amounts[i] if _is_joined[i] else 0
	return total


func center() -> Vector3:
	return _center


## The swarm is there, at once.
func put(at: Vector3) -> void:
	_center = at
	target = at
	_has_center = true


## All of it goes in at that point, and is not seen again.
func enter(at: Vector3, at_once: bool = false) -> void:
	_door = at
	_is_inside = true
	if at_once:
		_inside = 1.0


## If the last one has gone in.
func is_inside() -> bool:
	return _is_inside and _inside >= 1.0


## A group goes to wait to another point.
func move_group(group: int, at: Vector3, _at_once: bool = false) -> void:
	_waits[group] = at


## Every group waits again where it was put the first time, and nothing has happened.
func reset(places: PackedVector3Array) -> void:
	_waits = places
	_joining.fill(0.0)
	_is_joined.fill(false)
	_has_center = false
	_is_inside = false
	_inside = 0.0


func _process(delta: float) -> void:
	_time += delta
	_inside = move_toward(_inside, 1.0 if _is_inside else 0.0, delta / ENTER_TIME)
	for i: int in _amounts.size():
		_joining[i] = move_toward(_joining[i], 1.0 if _is_joined[i] else 0.0, delta / JOIN_TIME)
	if _has_center:
		var way: Vector3 = target - _center
		_center += way.limit_length(minf(speed, way.length() * 3.0) * delta)
	_place_all()


func _place_all() -> void:
	var wide: float = 0.35 + 0.05 * sqrt(float(count()))
	for i: int in _whims.size():
		var whim: Vector4 = _whims[i]
		var angle: float = whim.x * TAU + _time * lerpf(TURN.x, TURN.y, whim.y)
		var away: Vector3 = Vector3(cos(angle), sin(angle * 0.7 + whim.z * TAU) * 0.7, sin(angle)) * lerpf(0.4, 1.0, whim.w)
		var group: int = _group_of[i]
		var at: Vector3 = _waits[group].lerp(_center, smoothstep(0.0, 1.0, _joining[group])) + away * lerpf(0.5, wide, _joining[group])
		var gone: float = clampf(_inside * 2.0 - whim.y, 0.0, 1.0)
		at = at.lerp(_door, gone)
		var heading: Basis = Basis(Vector3.UP, -angle) * Basis(Vector3.RIGHT, PI / 2.0)
		multimesh.set_instance_transform(i, Transform3D(heading.scaled(Vector3.ONE * maxf(1.0 - gone * gone, 0.001)), at))

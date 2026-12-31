class_name HangarCrew
extends Node3D
## Who works in the hangar, whoever comes in: service robots that carry boxes along the galleries, and a crane that takes a
## load from one end to the other. In a fight the robots drop everything, run to the nearest gate and wait there, crouched;
## the crane stops and its lamps blink. Nobody can reach any of it, so nothing of it has a body. Low goes without it.
## tools/blender/hangar_crew.py makes what is seen.

const SCENE: PackedScene = preload("res://assets/vortice/places/hangar_crew.glb")
const SHADER: Shader = preload("res://src/levels/crew.gdshader")
## The galleries: how far from the middle, how high, and from where to where.
const GALLERY_X: float = 27.3
const GALLERY_Y: float = 5.88
const GALLERY_Z: Vector2 = Vector2(-27.0, 26.0)
const ROBOT_SCALE: float = 1.25
## By robot: the side, where it starts, in z, and how fast it goes, in m/s.
const ROBOTS: Array[Vector3] = [Vector3(-1, 14, 1.9), Vector3(-1, -12, 2.4), Vector3(1, 4, 2.1), Vector3(1, -20, 1.7), Vector3(1, 21, 2.3)]
## Where they hide, in z, on both sides.
const GATES: Array[float] = [-22.0, 0.0, 22.0]
const SCARED_SPEED: float = 6.5
const CALM_SECONDS: float = 3.0
const TURN_RATE: float = 6.0
## At the end of the gallery they leave the box, or take another one, for so long.
const STOP_SECONDS: float = 1.4
const CRANE_Y: float = 13.4
const CRANE_Z: Vector2 = Vector2(1.5, 12.0)
const TROLLEY_X: Vector2 = Vector2(-15.0, 13.0)
## Of a whole way of each, there and back, in seconds.
const CRANE_SECONDS: float = 46.0
const TROLLEY_SECONDS: float = 31.0


class Robot:
	var side: float = 1.0
	var z: float = 0.0
	var pace: float = 2.0
	## Along the gallery: 1 to the south.
	var way: float = 1.0
	var yaw: float = 0.0
	var speed: float = 0.0
	var stop: float = 0.0
	var has_box: bool = true
	## From 0, on its way, to 1, hidden.
	var fear: float = 0.0


## There is a fight.
var is_alarmed: bool = false

var _robots: Array[Robot] = []
var _bodies: MultiMesh
var _boxes: MultiMesh
var _crane: MeshInstance3D
var _trolley: MeshInstance3D
var _material: ShaderMaterial = ShaderMaterial.new()
var _alarm: float = 0.0
var _calm: float = CALM_SECONDS
var _time: float = 0.0
## Of the crane, which stops little by little.
var _work_time: float = 6.0
var _work_speed: float = 1.0


func _ready() -> void:
	name = "Crew"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_material.shader = SHADER
	var made: Node = SCENE.instantiate()
	var mesh_of: Callable = func(title: String) -> Mesh: return (made.get_node(NodePath(title)) as MeshInstance3D).mesh
	_bodies = _items(mesh_of.call("robot") as Mesh, "Robots")
	_boxes = _items(mesh_of.call("box") as Mesh, "Boxes")
	_crane = _add(mesh_of.call("crane") as Mesh, "Crane")
	_trolley = _add(mesh_of.call("trolley") as Mesh, "Trolley")
	made.free()
	for about: Vector3 in ROBOTS:
		var one: Robot = Robot.new()
		one.side = about.x
		one.z = about.y
		one.pace = about.z
		one.way = 1.0 if _robots.size() % 2 == 0 else -1.0
		one.yaw = 0.0 if one.way > 0.0 else PI
		_robots.append(one)
	_pose()


func _process(delta: float) -> void:
	_time += delta
	_calm = 0.0 if is_alarmed else _calm + delta
	var is_scared: bool = _calm < CALM_SECONDS
	_alarm = move_toward(_alarm, 1.0 if is_scared else 0.0, delta * 2.0)
	_material.set_shader_parameter(&"alarm", _alarm)
	_material.set_shader_parameter(&"beat", 0.5 + 0.5 * sin(_time * 5.0))
	_work_speed = move_toward(_work_speed, 0.0 if is_scared else 1.0, delta * 0.7)
	_work_time += delta * _work_speed
	for one: Robot in _robots:
		if is_scared:
			_hide(one, delta)
		else:
			_work(one, delta)
	_pose()


## To the end of its gallery and back, and there it leaves its box or takes another one.
func _work(one: Robot, delta: float) -> void:
	one.fear = move_toward(one.fear, 0.0, delta)
	if one.fear > 0.0:
		return
	if one.stop > 0.0:
		one.stop -= delta
		one.speed = 0.0
		if one.stop <= 0.0:
			one.has_box = not one.has_box
			one.way = -one.way
		return
	_turn(one, 0.0 if one.way > 0.0 else PI, delta)
	one.speed = move_toward(one.speed, one.pace, delta * 3.0)
	one.z += one.way * one.speed * delta
	if (one.z - GALLERY_Z.y) * one.way >= 0.0 if one.way > 0.0 else one.z <= GALLERY_Z.x:
		one.stop = STOP_SECONDS


func _hide(one: Robot, delta: float) -> void:
	var gate: float = GATES[0]
	for at: float in GATES:
		if absf(at + one.pace - one.z) < absf(gate + one.pace - one.z):
			gate = at
	# Not two in the same place.
	gate += (one.pace - 2.0) * 4.0
	var left: float = gate - one.z
	if absf(left) > 0.1:
		_turn(one, 0.0 if left > 0.0 else PI, delta)
		one.speed = move_toward(one.speed, SCARED_SPEED, delta * 14.0)
		one.z += signf(left) * minf(one.speed * delta, absf(left))
		one.way = signf(left)
	else:
		one.speed = 0.0
		# Its back to the wall, to see what happens.
		_turn(one, -PI / 2.0 * one.side, delta)
		one.fear = move_toward(one.fear, 1.0, delta * 3.0)


func _turn(one: Robot, to: float, delta: float) -> void:
	one.yaw = rotate_toward(one.yaw, to, TURN_RATE * delta)


func _pose() -> void:
	for i: int in _robots.size():
		var one: Robot = _robots[i]
		var step: float = sin(_time * 9.0 + i) * 0.012 * minf(one.speed, 1.0)
		var shiver: float = sin(_time * 40.0 + i * 2.0) * 0.012 * one.fear
		var low: float = 1.0 - 0.28 * one.fear
		var turned: Basis = Basis(Vector3.UP, one.yaw).scaled(Vector3(1.0, low, 1.0) * ROBOT_SCALE)
		var at: Transform3D = Transform3D(turned, Vector3(one.side * GALLERY_X + shiver, GALLERY_Y + step, one.z))
		_bodies.set_instance_transform(i, at)
		var held: Vector3 = Vector3(0.0, 0.62, 0.92)
		_boxes.set_instance_transform(i, at.translated_local(held).scaled_local(Vector3.ONE * (1.0 if one.has_box else 0.001)))
	var there: float = 0.5 - 0.5 * cos(_work_time / CRANE_SECONDS * TAU)
	var across: float = 0.5 - 0.5 * cos(_work_time / TROLLEY_SECONDS * TAU)
	_crane.position = Vector3(0.0, CRANE_Y, lerpf(CRANE_Z.x, CRANE_Z.y, there))
	# What hangs stays behind a little.
	_trolley.position = Vector3(lerpf(TROLLEY_X.x, TROLLEY_X.y, across), CRANE_Y, _crane.position.z)
	_trolley.rotation = Vector3(-cos(_work_time / CRANE_SECONDS * TAU) * 0.012, 0.0, cos(_work_time / TROLLEY_SECONDS * TAU + 0.6) * 0.03)


func _items(mesh: Mesh, title: String) -> MultiMesh:
	var items: MultiMesh = MultiMesh.new()
	items.transform_format = MultiMesh.TRANSFORM_3D
	items.mesh = mesh
	items.instance_count = ROBOTS.size()
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = items
	_dress(node, title)
	node.custom_aabb = AABB(Vector3(-GALLERY_X - 1.5, GALLERY_Y, GALLERY_Z.x - 2.0), Vector3(GALLERY_X * 2.0 + 3.0, 3.0, GALLERY_Z.y - GALLERY_Z.x + 4.0))
	return items


func _add(mesh: Mesh, title: String) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = mesh
	_dress(node, title)
	return node


func _dress(node: GeometryInstance3D, title: String) -> void:
	node.name = title
	node.material_override = _material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

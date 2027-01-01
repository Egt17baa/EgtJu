class_name OutsideLife
extends Node3D
## What moves around the station when it is seen from space: its three large antennas, and the pods that go along its hull
## with their lamps on, with nobody in them. Everything is as small as the station is there: see Outside.STATION_SCALE. Low goes without the pods.
## The antennas follow the sky on their own: their cable was cut (docs/historia-biblia.md), so nothing goes out through them.

const SCENE: PackedScene = preload("res://assets/vortice/places/beach_life.glb")
const SHADER: Shader = preload("res://src/levels/beach_life.gdshader")

## The antennas, as tools/assetlib/outside.py has them: the turn around the top of the drum, in degrees, and the size.
const ANTENNAS: Array[Vector2] = [Vector2(40.0, 2.0), Vector2(165.0, 1.6), Vector2(290.0, 2.4)]
const ANTENNA_HIGH: float = 107.6
const ANTENNA_FAR: float = 19.5
const ANTENNA_AXIS: float = 4.2
## Seconds for each of them to look around, and how far up it looks.
const ANTENNA_SECONDS: float = 34.0
const ANTENNA_TURN: float = 1.3
const ANTENNA_UP: float = 0.5
const MIDDLE_HIGH: float = 66.0
const PODS: int = 7
const POD_SCALE: float = 2.6
## How far from the axis of the station, and how long a turn takes.
const POD_FAR: Vector2 = Vector2(36.0, 60.0)
const POD_SECONDS: Vector2 = Vector2(75.0, 130.0)

var _time: float = 0.0
var _forks: Array[Node3D] = []
var _dishes: Array[Node3D] = []
var _pods: MultiMesh
var _has_pods: bool = true
var _material: ShaderMaterial = ShaderMaterial.new()


## model: of the place, which has the antennas.
func _init(model: Node3D) -> void:
	name = "OutsideLife"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	position = Outside.STATION
	for i: int in ANTENNAS.size():
		_forks.append(model.get_node(NodePath("fork_%d" % i)) as Node3D)
		_dishes.append(model.get_node(NodePath("dish_%d" % i)) as Node3D)
	_material.shader = SHADER
	_material.set_shader_parameter(&"glow", 4.0)
	_pods = MultiMesh.new()
	_pods.transform_format = MultiMesh.TRANSFORM_3D
	_pods.use_custom_data = true
	var made: Node = SCENE.instantiate()
	_pods.mesh = (made.get_node(^"pod") as MeshInstance3D).mesh
	made.free()
	_pods.instance_count = PODS
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.name = "Pods"
	node.multimesh = _pods
	node.material_override = _material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-25, -25, -25), Vector3(50, 50, 50))
	add_child(node)
	_process(0.0)


func set_quality(quality: SettingsData.Quality) -> void:
	_has_pods = quality != SettingsData.Quality.LOW
	(get_child(0) as MultiMeshInstance3D).visible = _has_pods


func _process(delta: float) -> void:
	_time += delta * (HangarCrew.CALM_PACE if Settings.data.comfort else 1.0)
	for i: int in ANTENNAS.size():
		_look(i)
	for i: int in PODS if _has_pods else 0:
		var there: Vector3 = _pod_at(i, _time)
		var ahead: Vector3 = _pod_at(i, _time + 0.2) - there
		_pods.set_instance_transform(i, Transform3D(Basis.looking_at(ahead, Vector3.UP, true).scaled(Vector3.ONE * POD_SCALE * Outside.STATION_SCALE), there))
		_pods.set_instance_custom_data(i, Color(0.0, 0.0, 0.0))


## Where its foot is, in the metres of the place.
static func foot_of(index: int) -> Vector3:
	var turned: float = deg_to_rad(ANTENNAS[index].x)
	return Outside.STATION + Vector3(sin(turned) * ANTENNA_FAR, ANTENNA_HIGH - MIDDLE_HIGH, cos(turned) * ANTENNA_FAR) * Outside.STATION_SCALE


func _look(index: int) -> void:
	var foot: Vector3 = foot_of(index)
	var axis: Vector3 = foot + Vector3.UP * ANTENNA_AXIS * ANTENNAS[index].y * Outside.STATION_SCALE
	var phase: float = _time / ANTENNA_SECONDS * TAU + index * 2.1
	var turned: Basis = Basis(Vector3.UP, sin(phase) * ANTENNA_TURN)
	_forks[index].transform = _around(turned, foot)
	# It tips around the axis that its fork holds.
	var side: Vector3 = turned * Basis(Vector3.UP, deg_to_rad(ANTENNAS[index].x)).x
	_dishes[index].transform = _around(Basis(side, -ANTENNA_UP * (0.7 + 0.3 * sin(phase * 0.6))) * turned, axis)


static func _around(turned: Basis, middle: Vector3) -> Transform3D:
	return Transform3D(turned, middle - turned * middle)


func _pod_at(index: int, time: float) -> Vector3:
	var own: float = fposmod(index * 0.618034, 1.0)
	var turn: float = (1.0 if index % 2 == 0 else -1.0) * time / lerpf(POD_SECONDS.x, POD_SECONDS.y, own) * TAU + own * TAU
	var far: float = lerpf(POD_FAR.x, POD_FAR.y, fposmod(own * 7.3, 1.0))
	var high: float = lerpf(-34.0, 30.0, fposmod(own * 3.1, 1.0)) + 6.0 * sin(time * 0.06 + own * 20.0)
	return Vector3(sin(turn) * far, high, cos(turn) * far) * Outside.STATION_SCALE

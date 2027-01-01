class_name CompanionStandIn
extends CompanionBody
## A plain body for the companion, until it has its own: a ball a palm and a half wide with an eye that tells its mood, and
## a finger of light.

const RADIUS: float = 0.14
const EYE_RADIUS: float = 0.062
const FINGER: Vector3 = Vector3(0.025, 0.025, 0.34)
## Of the light that joins it to what it carries.
const CORD: Vector3 = Vector3(0.03, 0.36, 0.03)
const TURN_RATE: float = 9.0
const BOB: float = 0.05
const ENERGY: float = 1.6
## By mood: its light, how fast it bobs and how much it leans forward.
const MOODS: Dictionary[StringName, Array] = {
	&"calm": [Color(0.35, 0.85, 1.0), 2.0, 0.0],
	&"alert": [Color(1.0, 0.45, 0.1), 9.0, 0.35],
	&"eager": [Color(0.5, 1.0, 0.45), 5.0, 0.25],
	&"proud": [Color(1.0, 0.8, 0.3), 3.5, -0.2],
	&"curious": [Color(0.75, 0.6, 1.0), 3.0, 0.3],
	&"scared": [Color(0.9, 0.9, 1.0), 14.0, -0.35],
	&"sleepy": [Color(0.12, 0.3, 0.42), 1.0, 0.45],
	&"happy": [Color(1.0, 0.55, 0.85), 8.0, -0.3],
}

var _mood: Array = MOODS[&"calm"]
var _look: Vector3 = Vector3.INF
var _point: Vector3 = Vector3.INF
var _time: float = 0.0
var _head: Node3D = Node3D.new()
var _finger: MeshInstance3D
var _cord: MeshInstance3D
var _light: StandardMaterial3D = StandardMaterial3D.new()


func _init() -> void:
	_light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var shell: StandardMaterial3D = StandardMaterial3D.new()
	shell.albedo_color = Color(0.82, 0.86, 0.9)
	shell.roughness = 0.45
	add_child(_head)
	_add_ball(RADIUS, shell, Vector3.ZERO)
	_add_ball(EYE_RADIUS, _light, Vector3(0.0, 0.02, -RADIUS * 0.72))
	_finger = _add_box(FINGER)
	_cord = _add_box(CORD)
	_cord.position = Vector3.DOWN * (RADIUS + CORD.y / 2.0)
	show_mood(&"calm")


func show_mood(mood: StringName) -> void:
	_mood = MOODS.get(mood, MOODS[&"calm"])
	_light.albedo_color = _mood[0] * ENERGY


func look_at_point(at: Vector3) -> void:
	_look = at


func point_at(at: Vector3) -> void:
	_point = at


func carry(piece: Debris) -> void:
	_cord.visible = piece != null


## With the ticks, as the companion moves: the engine draws what there is in between.
func _physics_process(delta: float) -> void:
	_time += delta * (_mood[1] as float)
	_head.position.y = sin(_time) * BOB
	var way: Vector3 = _look - global_position
	if _look.is_finite() and way.length() > 0.05:
		var part: float = minf(TURN_RATE * delta, 1.0)
		var pitch: float = clampf(atan2(way.y, Vector2(way.x, way.z).length()) - (_mood[2] as float), -1.2, 1.2)
		_head.rotation = Vector3(lerpf(_head.rotation.x, pitch, part), lerp_angle(_head.rotation.y, atan2(-way.x, -way.z), part), 0.0)
	var pointing: Vector3 = _point - global_position
	_finger.visible = _point.is_finite() and pointing.length() > 0.5
	if _finger.visible:
		var towards: Vector3 = pointing.normalized()
		var up: Vector3 = Vector3.RIGHT if absf(towards.y) > 0.95 else Vector3.UP
		_finger.transform = Transform3D(Basis.looking_at(towards, up), towards * (RADIUS + FINGER.z / 2.0))


func _add_ball(radius: float, material: Material, at: Vector3) -> void:
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = radius
	ball.height = radius * 2.0
	ball.radial_segments = 20
	ball.rings = 10
	_add_part(ball, material, _head).position = at


func _add_box(size: Vector3) -> MeshInstance3D:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	var part: MeshInstance3D = _add_part(box, _light, self)
	part.hide()
	return part


static func _add_part(mesh: Mesh, material: Material, to: Node3D) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(part)
	return part

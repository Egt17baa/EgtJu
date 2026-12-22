class_name GoalMark
extends Node3D
## A place to go to: a cyan circle on the floor, which fills up, and a column of light that
## is seen from afar. The one who asks for it says how full it is.

const BEAM_SHADER: Shader = preload("res://src/game/goal_beam.gdshader")
## Linear.
const COLOR: Vector3 = Vector3(0.0, 0.6, 1.0)
## While it is held back, of its color.
const HELD: float = 0.35
const BEAM_HEIGHT: float = 8.0
const BEAM_WIDTH: float = 0.5
const RISE_SECONDS: float = 0.4

static var _beam_mesh: CylinderMesh

var radius: float = 1.0
## From 0 to 1.
var progress: float = 0.0:
	set(value):
		progress = value
		_circle.set_instance_shader_parameter(&"progress", value)
## It is not filling up, although the player is there.
var is_held: bool = false:
	set(value):
		is_held = value
		_circle.set_instance_shader_parameter(&"color", COLOR * (HELD if value else 1.0))

var _age: float = 0.0
var _circle: MeshInstance3D = MeshInstance3D.new()
var _beam: MeshInstance3D = MeshInstance3D.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if _beam_mesh == null:
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = BEAM_SHADER
		_beam_mesh = CylinderMesh.new()
		_beam_mesh.top_radius = BEAM_WIDTH / 2.0
		_beam_mesh.bottom_radius = BEAM_WIDTH / 2.0
		_beam_mesh.height = 1.0
		_beam_mesh.radial_segments = 12
		_beam_mesh.rings = 0
		_beam_mesh.cap_top = false
		_beam_mesh.cap_bottom = false
		_beam_mesh.material = material
	_circle.mesh = StrikeZone.circle()
	_beam.mesh = _beam_mesh
	for part: MeshInstance3D in [_circle, _beam] as Array[MeshInstance3D]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
	is_held = false
	stop()


func _process(delta: float) -> void:
	_age = minf(_age + delta, RISE_SECONDS)
	_grow()
	set_process(_age < RISE_SECONDS)


func present(at: Vector3, new_radius: float) -> void:
	radius = new_radius
	position = Vector3(at.x, StrikeZone.HEIGHT, at.z)
	progress = 0.0
	is_held = false
	_age = 0.0
	_grow()
	show()
	set_process(true)


func stop() -> void:
	hide()
	set_process(false)


func covers(at: Vector3) -> bool:
	return Vector2(at.x - position.x, at.z - position.z).length() <= radius


## It opens as it appears.
func _grow() -> void:
	var grown: float = maxf(ease(_age / RISE_SECONDS, 0.4), 0.01)
	_circle.scale = Vector3(radius * grown, 1.0, radius * grown)
	_beam.scale.y = BEAM_HEIGHT * grown
	_beam.position.y = BEAM_HEIGHT * grown / 2.0

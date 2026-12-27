class_name StrikeZone
extends Node3D
## A piece of the floor about to burst. It is used again and again: aim() starts it, and
## it hides when it ends. The session decides whom it hurts.

signal struck(zone: StrikeZone)

const SHADER: Shader = preload("res://src/game/strike_zone.gdshader")
## Over the floor and over the shadows on it.
const HEIGHT: float = 0.05
## The square that it is drawn on, over the circle: what is left is a dark edge.
const GROWN: float = 1.16

static var _mesh: PlaneMesh

var radius: float = 1.0
var damage: float = 0.0

var _seconds: float = 1.0
var _time: float = 0.0
var _visual: MeshInstance3D = MeshInstance3D.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_visual.mesh = circle()
	_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_visual)
	stop()


func _physics_process(delta: float) -> void:
	_time += delta
	_visual.set_instance_shader_parameter(&"progress", minf(_time / _seconds, 1.0))
	if _time >= _seconds:
		stop()
		struck.emit(self)


## A circle of radius 1 and its dark edge, for whoever draws one. Its color and progress belong to each instance.
static func circle() -> Mesh:
	if _mesh == null:
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter(&"grown", GROWN)
		material.render_priority = Projectile.SHOT_PRIORITY - 1
		_mesh = PlaneMesh.new()
		_mesh.size = Vector2.ONE * 2.0 * GROWN
		_mesh.material = material
	return _mesh


## at: a point of the floor.
func aim(at: Vector3, new_radius: float, seconds: float, new_damage: float) -> void:
	radius = new_radius
	damage = new_damage
	_seconds = seconds
	_time = 0.0
	position = Vector3(at.x, at.y + HEIGHT, at.z)
	scale = Vector3(radius, 1.0, radius)
	_visual.set_instance_shader_parameter(&"progress", 0.0)
	show()
	set_physics_process(true)


func stop() -> void:
	hide()
	set_physics_process(false)


func is_active() -> bool:
	return visible


func covers(at: Vector3) -> bool:
	return Vector2(at.x - position.x, at.z - position.z).length() <= radius

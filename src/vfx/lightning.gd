class_name Lightning
extends Effect
## A bolt between two points that jumps around until it goes out.

var _mesh: MeshInstance3D = _with_bounds(VfxKit.instance(VfxKit.bolt(), VfxKit.material("lightning")), 1.2)


func _ready() -> void:
	add_child(_mesh)
	super()


func play(from: Vector3, to: Vector3, color: Color, width: float = 0.05, duration: float = 0.28) -> void:
	var offset: Vector3 = to - from
	if offset.length() < 0.05:
		return
	var up: Vector3 = Vector3.UP if absf(offset.normalized().y) < 0.95 else Vector3.RIGHT
	global_transform = Transform3D(Basis.looking_at(offset, up).scaled(Vector3.ONE * offset.length()), from)
	seconds = duration
	_mesh.set_instance_shader_parameter(&"color", color)
	_mesh.set_instance_shader_parameter(&"width", width)
	_mesh.set_instance_shader_parameter(&"seed", randf() * 50.0)
	_start()


func _show_age(progress: float) -> void:
	_mesh.set_instance_shader_parameter(&"age", age)
	_mesh.set_instance_shader_parameter(&"power", 1.0 - progress * progress)

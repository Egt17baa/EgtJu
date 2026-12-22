class_name Scorch
extends Effect
## What a shot leaves where it hits: a black burn, red-hot at first, that cools down and
## fades away.

const SECONDS: float = 6.0
## Off the surface, in metres.
const HEIGHT: float = 0.025

var _mark: MeshInstance3D = VfxKit.instance(VfxKit.plane(), VfxKit.material("scorch"))


func _ready() -> void:
	add_child(_mark)
	super()


func play(at: Vector3, normal: Vector3, radius: float) -> void:
	seconds = SECONDS
	var side: Vector3 = Vector3.RIGHT if absf(normal.x) < 0.9 else Vector3.UP
	var along: Vector3 = side.cross(normal).normalized().rotated(normal, randf_range(-PI, PI))
	global_transform = Transform3D(Basis(normal.cross(along), normal, along).orthonormalized() * Basis.from_scale(Vector3(radius, 1.0, radius)),
			at + normal * HEIGHT)
	_mark.set_instance_shader_parameter(&"turn", randf())
	_start()


func _show_age(progress: float) -> void:
	_mark.set_instance_shader_parameter(&"heat", exp(-age * 5.0))
	_mark.set_instance_shader_parameter(&"left", 1.0 - smoothstep(0.55, 1.0, progress))

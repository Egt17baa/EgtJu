class_name Shockwave
extends Effect
## A wave that grows: a sphere of pushed air, a ring, or both.

const SOFT_SIZE: float = 0.6
const SOFT_POWER: float = 0.25

## Set by the director for all of them, according to the quality.
static var distorts: bool = true
## Fewer flashes: smaller and dimmer.
static var soft: bool = false

var _sphere: MeshInstance3D = VfxKit.instance(VfxKit.sphere(), VfxKit.material("shockwave"))
var _ring: MeshInstance3D = VfxKit.instance(VfxKit.plane(), VfxKit.material("ring"))
var _radius: float = 1.0


func _ready() -> void:
	add_child(_sphere)
	add_child(_ring)
	super()


## With a sphere: for what bursts in the open. The ring stays on the floor below.
func play_blast(at: Vector3, radius: float, color: Color, duration: float, bends: bool) -> void:
	global_transform = Transform3D(Basis.IDENTITY, at)
	_sphere.material_override = VfxKit.material("shockwave", "DISTORTION" if bends and distorts else "")
	_sphere.show()
	_ring.position.y = 0.04 - at.y
	# Too high to reach the floor.
	_ring.visible = at.y < radius
	_play(radius, color, duration)


## Only a flat ring, facing along a direction.
func play_ring(at: Vector3, facing: Vector3, radius: float, color: Color, duration: float) -> void:
	var up: Vector3 = Vector3.UP if absf(facing.y) < 0.95 else Vector3.RIGHT
	# The ring lies flat and must stand across the direction.
	global_transform = Transform3D(Basis.looking_at(facing, up) * Basis(Vector3.RIGHT, PI / 2.0), at)
	_sphere.hide()
	_ring.position.y = 0.0
	_ring.show()
	_play(radius, color, duration)


func _play(radius: float, color: Color, duration: float) -> void:
	_radius = radius * (SOFT_SIZE if soft else 1.0)
	seconds = duration
	_ring.scale = Vector3.ONE * _radius
	for part: MeshInstance3D in [_sphere, _ring] as Array[MeshInstance3D]:
		part.set_instance_shader_parameter(&"color", color)
		part.set_instance_shader_parameter(&"power", SOFT_POWER if soft else 1.0)
	_start()


func _show_age(progress: float) -> void:
	_sphere.scale = Vector3.ONE * maxf(_radius * (1.0 - pow(1.0 - progress, 3.0)), 0.05)
	_sphere.set_instance_shader_parameter(&"progress", progress)
	_ring.set_instance_shader_parameter(&"progress", progress)

class_name StationWave
extends Effect
## A ring that goes over the floor with a curtain of light on it, out from a point or back to it.

const SIDES: int = 72
const SOFT_POWER: float = 0.3
## With fewer flashes it takes this much longer.
const SOFT_SLOWER: float = 1.5
const OVER_FLOOR: float = 0.07
const FARTHEST_BACK: float = 0.6

static var _mesh: ArrayMesh

var _ring: MeshInstance3D = VfxKit.instance(VfxKit.plane(), VfxKit.material("ring"))
var _curtain: MeshInstance3D
var _radius: float = 1.0
var _height: float = 1.0
var _is_inwards: bool = false
var _power: float = 1.0


func _ready() -> void:
	if _mesh == null:
		_mesh = _make_curtain()
	_curtain = VfxKit.instance(_mesh, VfxKit.material("station_curtain"))
	add_child(_ring)
	add_child(_curtain)
	super()


## at: a point of the floor. height: of the curtain.
func play(at: Vector3, radius: float, height: float, color: Color, duration: float, power: float = 1.0, is_inwards: bool = false) -> void:
	var is_soft: bool = Settings.data.reduce_flashes
	global_position = at + Vector3.UP * OVER_FLOOR
	_radius = radius
	_height = height
	_is_inwards = is_inwards
	_power = power * (SOFT_POWER if is_soft else 1.0)
	seconds = duration * (SOFT_SLOWER if is_soft else 1.0)
	_ring.scale = Vector3(radius, 1.0, radius)
	for part: MeshInstance3D in [_ring, _curtain] as Array[MeshInstance3D]:
		part.set_instance_shader_parameter(&"color", color)
	_start()


func _show_age(progress: float) -> void:
	# Its light is lost with the way out: on the way back it begins where there is still some.
	var out: float = (1.0 - progress) * FARTHEST_BACK if _is_inwards else progress
	var power: float = _power * (1.0 - pow(progress, 4.0)) if _is_inwards else _power
	# As the ring does: see ring.gdshader.
	var front: float = 1.0 - pow(1.0 - out, 3.0)
	_curtain.scale = Vector3(maxf(front * _radius, 0.01), _height, maxf(front * _radius, 0.01))
	for part: MeshInstance3D in [_ring, _curtain] as Array[MeshInstance3D]:
		part.set_instance_shader_parameter(&"progress", out)
		part.set_instance_shader_parameter(&"power", power)


## A tube of radius 1 and height 1. UV.y is 0 at its foot.
static func _make_curtain() -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: int in SIDES + 1:
		var around: Vector2 = Vector2.from_angle(TAU * side / SIDES)
		for end: int in 2:
			tool.set_uv(Vector2(float(side) / SIDES, end))
			tool.set_normal(Vector3(around.x, 0.0, around.y))
			tool.add_vertex(Vector3(around.x, 1.0 if end == 1 else 0.0, around.y))
	for side: int in SIDES:
		for index: int in [0, 1, 2, 1, 3, 2] as Array[int]:
			tool.add_index(side * 2 + index)
	return tool.commit()

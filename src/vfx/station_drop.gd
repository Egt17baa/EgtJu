class_name StationDrop
extends Effect
## Where a piece of the supply is about to land: a square of four corners that closes in around the place, with arrows
## that point down to it, and a thread of light under the piece. Green, and with corners: what is about to
## hurt is always a red circle that fills up.

const COLOR: Color = Color(0.2, 1.0, 0.62)
const SIZE: float = 1.15
const OVER_FLOOR: float = 0.06
## It goes away in this time, once the piece is there.
const FADE_SECONDS: float = 0.45

static var _beam_mesh: CylinderMesh

var _pad: MeshInstance3D = VfxKit.instance(VfxKit.plane(), VfxKit.material("station_pad"))
var _beam: MeshInstance3D
var _height: float = 1.0
var _fall_seconds: float = 1.0


func _ready() -> void:
	if _beam_mesh == null:
		_beam_mesh = CylinderMesh.new()
		_beam_mesh.top_radius = 0.16
		_beam_mesh.bottom_radius = 0.16
		_beam_mesh.height = 1.0
		_beam_mesh.radial_segments = 10
		_beam_mesh.rings = 0
		_beam_mesh.cap_top = false
		_beam_mesh.cap_bottom = false
	_beam = VfxKit.instance(_beam_mesh, VfxKit.material("station_beam"))
	_pad.scale = Vector3(SIZE, 1.0, SIZE)
	add_child(_pad)
	add_child(_beam)
	for part: MeshInstance3D in [_pad, _beam] as Array[MeshInstance3D]:
		part.set_instance_shader_parameter(&"color", COLOR)
	super()


## at: a point of the floor. The piece falls from that height with that gravity.
func play(at: Vector3, height: float, gravity: float) -> void:
	global_position = at + Vector3.UP * OVER_FLOOR
	_height = height
	_fall_seconds = sqrt(2.0 * height / maxf(gravity, 0.1))
	seconds = _fall_seconds + FADE_SECONDS
	_start()


func _show_age(_progress: float) -> void:
	var fallen: float = minf(age / _fall_seconds, 1.0)
	var left: float = 1.0 - clampf((age - _fall_seconds) / FADE_SECONDS, 0.0, 1.0)
	_pad.set_instance_shader_parameter(&"progress", fallen)
	_pad.set_instance_shader_parameter(&"power", left)
	# Up to the piece, no further.
	var top: float = maxf(_height * (1.0 - fallen * fallen), 0.05)
	_beam.visible = fallen < 1.0
	_beam.scale.y = top
	_beam.position.y = top / 2.0

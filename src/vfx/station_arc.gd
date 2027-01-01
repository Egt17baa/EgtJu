class_name StationArc
extends Effect
## The lightning that a generator throws at an enemy: a thick bolt and a thin one around it. Whoever wants fewer
## flashes sees one still thread of light, that comes and goes little by little.

const COLOR: Color = Color(0.3, 0.85, 1.0)
const SECONDS: float = 0.34
const SOFT_SECONDS: float = 0.6
const SOFT_POWER: float = 0.45
## Of each bolt.
const WIDTHS: Array[float] = [0.085, 0.035]
## A long one is no wilder than one of so many metres.
const WILD: float = 5.0
const CALM: float = 1.2

var _bolts: Array[MeshInstance3D] = []
var _is_soft: bool = false


func _ready() -> void:
	for width: float in WIDTHS:
		var bolt: MeshInstance3D = _with_bounds(VfxKit.instance(VfxKit.bolt(), VfxKit.material("lightning")), 1.2)
		bolt.set_instance_shader_parameter(&"width", width)
		bolt.set_instance_shader_parameter(&"color", COLOR)
		add_child(bolt)
		_bolts.append(bolt)
	super()


func play(from: Vector3, to: Vector3) -> void:
	var way: Vector3 = to - from
	if way.length() < 0.1:
		return
	_is_soft = Settings.data.reduce_flashes
	seconds = SOFT_SECONDS if _is_soft else SECONDS
	var wide: float = minf(way.length(), CALM if _is_soft else WILD)
	var up: Vector3 = Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT
	global_transform = Transform3D(Basis.looking_at(way, up).scaled_local(Vector3(wide, wide, way.length())), from)
	for bolt: MeshInstance3D in _bolts:
		bolt.set_instance_shader_parameter(&"seed", randf() * 50.0)
	_bolts[1].visible = not _is_soft
	_start()


func _show_age(progress: float) -> void:
	for bolt: MeshInstance3D in _bolts:
		# Its shape jumps with its age.
		bolt.set_instance_shader_parameter(&"age", 0.0 if _is_soft else age)
		bolt.set_instance_shader_parameter(&"power", sin(PI * progress) * SOFT_POWER if _is_soft else 1.0 - progress * progress)

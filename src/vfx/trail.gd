class_name Trail
extends Effect
## The wake of a launched piece. It flies straight, so a strip from where it left
## to where it is will do. When the piece stops, the wake catches up and fades.

const LENGTH: float = 9.0
const FADE_SECONDS: float = 0.22

var _strip: MeshInstance3D = _with_bounds(VfxKit.instance(VfxKit.strip(1), VfxKit.material("trail")), 1.2)
var _piece: Debris
var _from: Vector3 = Vector3.ZERO
var _head: Vector3 = Vector3.ZERO
var _fade: float = 0.0


func _ready() -> void:
	add_child(_strip)
	super()


func play(piece: Debris, color: Color, width: float) -> void:
	_piece = piece
	_from = piece.global_position
	_head = _from
	_fade = 0.0
	# It ends by itself, when the piece does.
	seconds = Debris.LAUNCH_SECONDS + 1.0
	_strip.set_instance_shader_parameter(&"color", color)
	_strip.set_instance_shader_parameter(&"width", width)
	_start()


func stop() -> void:
	super()
	_piece = null


func _process(delta: float) -> void:
	if is_instance_valid(_piece) and _piece.state == Debris.State.LAUNCHED:
		_head = _piece.get_global_transform_interpolated().origin
	else:
		_piece = null
		_fade += delta
	if _fade >= FADE_SECONDS:
		stop()
	else:
		super(delta)


func _show_age(_progress: float) -> void:
	var left: float = 1.0 - _fade / FADE_SECONDS
	var path: Vector3 = _head - _from
	_strip.visible = path.length() > 0.3
	if not _strip.visible:
		return
	var length: float = maxf(minf(path.length(), LENGTH) * left, 0.1)
	var way: Vector3 = path.normalized()
	var up: Vector3 = Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT
	global_transform = Transform3D(Basis.looking_at(way, up).scaled_local(Vector3(1, 1, length)), _head - way * length)
	_strip.set_instance_shader_parameter(&"power", left)
	_strip.set_instance_shader_parameter(&"slide", age * 3.0)

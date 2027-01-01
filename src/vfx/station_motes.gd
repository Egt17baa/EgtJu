class_name StationMotes
extends MeshInstance3D
## The repair on its way: small crosses of light that go from the generator to whoever is being mended, for as long as
## there is something to mend.

const COLOR: Color = Color(0.25, 1.0, 0.72)
const COUNT: int = 52
## How fast it begins and ends, per second.
const RATE: float = 1.6

var _flow: float = 0.0
var _time: float = 0.0


func _init() -> void:
	mesh = VfxKit.sparks(COUNT)
	material_override = VfxKit.material("station_motes")
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -60.0, Vector3.ONE * 120.0)
	set_instance_shader_parameter(&"color", COLOR)
	hide()


## Call it on every frame. from and to: points of the world.
func flow(is_on: bool, from: Vector3, to: Vector3, delta: float) -> void:
	_flow = move_toward(_flow, 1.0 if is_on else 0.0, RATE * delta)
	visible = _flow > 0.0
	if not visible:
		return
	_time += delta
	global_position = from
	set_instance_shader_parameter(&"way", to - from)
	set_instance_shader_parameter(&"flow", _flow)
	set_instance_shader_parameter(&"clock", _time)


func stop() -> void:
	_flow = 0.0
	hide()

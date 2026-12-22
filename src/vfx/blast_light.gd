class_name BlastLight
extends Effect
## The light that an explosion throws on whatever is around it.

## With fewer flashes. The rooms are pale: any more would turn half the screen brighter.
const SOFT_POWER: float = 0.06

## Set by the director for all of them.
static var soft: bool = false

var _light: OmniLight3D = OmniLight3D.new()
var _energy: float = 0.0


func _ready() -> void:
	_light.omni_attenuation = 1.3
	_light.light_specular = 0.4
	add_child(_light)
	super()


func play(at: Vector3, color: Color, energy: float, reach: float, duration: float) -> void:
	global_position = at
	seconds = duration
	_energy = energy * (SOFT_POWER if soft else 1.0)
	_light.light_color = color
	_light.omni_range = reach
	_start()


func _show_age(progress: float) -> void:
	_light.light_energy = _energy * (1.0 - progress) * (1.0 - progress)

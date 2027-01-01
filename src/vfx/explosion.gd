class_name Explosion
extends Effect
## Sparks with a flash, and on top of that, for what gets destroyed, a ball of
## plasma and the pieces that fly off.

const SPARKS: int = 90
const SHARDS: int = 16
## How much the splinters of something that is not energy glow.
const METAL_HEAT: float = 0.12
const LOW_QUALITY_PARTICLES: float = 0.4

## Set by the director for all of them.
static var few_particles: bool = false
static var soft_flash: bool = false

var _flare: MeshInstance3D = _with_bounds(VfxKit.instance(VfxKit.quad(), VfxKit.material("flare")), 8.0)
var _sparks: MeshInstance3D = _with_bounds(VfxKit.instance(VfxKit.sparks(SPARKS), VfxKit.material("sparks")), 14.0)
var _plasma: MeshInstance3D = VfxKit.instance(VfxKit.sphere(), VfxKit.material("plasma"))
var _shards: MeshInstance3D = _with_bounds(VfxKit.instance(VfxKit.shards(SHARDS), VfxKit.material("shards")), 12.0)
var _size: float = 1.0
var _flash_seconds: float = 0.2
## How much of its flash there is.
var _shine: float = 1.0


func _ready() -> void:
	for part: MeshInstance3D in [_flare, _sparks, _plasma, _shards] as Array[MeshInstance3D]:
		add_child(part)
	super()


## Sparks and a flash. Aim is where most of them go; zero is everywhere.
func play_sparks(at: Vector3, aim: Vector3, size: float, color: Color, shine: float = 1.0) -> void:
	_plasma.hide()
	_shards.hide()
	_shine = shine
	_play(at, aim, size, color, 0.55)


## Something solid that breaks: sparks and splinters, without the ball.
func play_shatter(at: Vector3, aim: Vector3, size: float, color: Color) -> void:
	_plasma.hide()
	_shine = 1.0
	_throw_shards(size, color, METAL_HEAT)
	_play(at, aim, size, color, 0.8)


## The whole thing.
func play_blast(at: Vector3, size: float, color: Color, late_color: Color) -> void:
	_plasma.show()
	_shine = 1.0
	_throw_shards(size, color, 1.0)
	_plasma.set_instance_shader_parameter(&"color", color)
	_plasma.set_instance_shader_parameter(&"late_color", late_color)
	_plasma.set_instance_shader_parameter(&"seed", randf())
	_play(at, Vector3.ZERO, size, color, 1.15)


func _throw_shards(size: float, color: Color, heat: float) -> void:
	_shards.show()
	_shards.set_instance_shader_parameter(&"heat", heat)
	_shards.set_instance_shader_parameter(&"color", color)
	_shards.set_instance_shader_parameter(&"speed", 8.0 * sqrt(size))


func _play(at: Vector3, aim: Vector3, size: float, color: Color, duration: float) -> void:
	global_transform = Transform3D(Basis.IDENTITY, at)
	_size = size
	seconds = duration
	_flash_seconds = 0.12 + 0.08 * size
	_sparks.mesh = VfxKit.sparks(roundi(SPARKS * LOW_QUALITY_PARTICLES) if few_particles else SPARKS)
	_shards.mesh = VfxKit.shards(roundi(SHARDS * LOW_QUALITY_PARTICLES) if few_particles else SHARDS)
	_sparks.set_instance_shader_parameter(&"color", color)
	_sparks.set_instance_shader_parameter(&"aim", aim)
	_sparks.set_instance_shader_parameter(&"speed", 13.0 * sqrt(size))
	_sparks.set_instance_shader_parameter(&"seconds", duration * 0.85)
	_shards.set_instance_shader_parameter(&"seconds", duration)
	_flare.set_instance_shader_parameter(&"color", color)
	_start()


func _show_age(progress: float) -> void:
	var flash: float = maxf(1.0 - age / _flash_seconds, 0.0)
	_flare.visible = flash > 0.0
	_flare.set_instance_shader_parameter(&"power", flash * _shine * (0.35 if soft_flash else 1.1))
	_flare.set_instance_shader_parameter(&"size", _size * (0.9 + 0.5 * (1.0 - flash)))
	_sparks.set_instance_shader_parameter(&"age", age)
	if _plasma.visible:
		_plasma.scale = Vector3.ONE * _size * (0.35 + 0.9 * (1.0 - pow(1.0 - progress, 4.0)))
		_plasma.set_instance_shader_parameter(&"progress", progress)
	if _shards.visible:
		_shards.set_instance_shader_parameter(&"age", age)

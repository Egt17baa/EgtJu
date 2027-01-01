class_name CalmLight
extends Node3D
## The cyan light of a sentinel that means no harm: a small ball and what it lights around.

const ENERGY: float = 5.0
const LAMP_ENERGY: float = 2.5
const LAMP_RANGE: float = 4.0

## From 0, off, to 1.
var power: float = 1.0:
	set(value):
		power = clampf(value, 0.0, 1.0)
		visible = power > 0.0
		_material.emission_energy_multiplier = ENERGY * power
		_lamp.light_energy = LAMP_ENERGY * power

var _material: StandardMaterial3D = Enemy.light_material(PlayerModel.CALM_COLOR, ENERGY, 0.9)
var _lamp: OmniLight3D = OmniLight3D.new()


func _init(radius: float) -> void:
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = radius
	ball.height = radius * 2.0
	ball.radial_segments = 16
	ball.rings = 8
	ball.material = _material
	var seen: MeshInstance3D = MeshInstance3D.new()
	seen.mesh = ball
	seen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(seen)
	_lamp.light_color = PlayerModel.CALM_COLOR
	_lamp.omni_range = LAMP_RANGE
	add_child(_lamp)
	power = 1.0

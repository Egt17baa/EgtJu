class_name Gauntlet
extends Node3D
## The glove of the vortex: a sleeve of dark metal over the right forearm, with coils that shine
## inside, and five petals around it that open towards the elbow as it fills up: from behind,
## one looks into the flower. It is the only dark and lopsided thing on a white robot.
## It hangs from the bone of the forearm: +Y goes to the hand. See tools/blender/things/glove.py.

const MESH: Mesh = preload("res://assets/vortice/characters/gauntlet.res")
## Where its light is.
const RING_CENTER: Vector3 = Vector3(0.0, 0.26, 0.0)
## With the petals open.
const BOUNDS: AABB = AABB(Vector3(-0.7, -0.2, -0.7), Vector3(1.4, 0.95, 1.4))
## Of the petals, in degrees: closed and wide open.
const ANGLES: Vector2 = Vector2(4.0, 72.0)
## How open they are with nothing, with all the load and on the edge of the overload.
const EMPTY: float = 0.1
const FULL: float = 0.75
const OVERLOADED: float = 0.95
const OPENING_RATE: float = 9.0

## Whoever holds the glove decides what it shines.
var glow: Glow = Glow.new()
## From 0, closed, to 1.
var opening: float = 0.35:
	set(value):
		opening = clampf(value, 0.0, 1.0)
		glow.set_shader_parameter(&"angle", deg_to_rad(lerpf(ANGLES.x, ANGLES.y, opening)))


func _init() -> void:
	opening = opening
	var body: MeshInstance3D = MeshInstance3D.new()
	body.mesh = MESH
	body.material_override = glow
	body.custom_aabb = BOUNDS
	body.lod_bias = PlayerModel.LOD_BIAS
	body.layers |= PlayerModel.LAYER_GLOVE
	add_child(body)


## From 0 to 1, both; shake moves the petals without changing where they tend to.
func show_load(load_ratio: float, overload: float, shake: float, delta: float) -> void:
	glow.set_shader_parameter(&"load", load_ratio)
	glow.set_shader_parameter(&"danger", overload)
	var wanted: float = lerpf(lerpf(EMPTY, FULL, load_ratio), OVERLOADED, overload) + shake
	opening = lerpf(opening, wanted, 1.0 - exp(-OPENING_RATE * delta))


## All of it is one material, but for whoever uses it only its light counts.
class Glow extends ShaderMaterial:
	const BASE: ShaderMaterial = preload("res://assets/vortice/characters/gauntlet.tres")

	var emission: Color = PlayerModel.CALM_COLOR:
		set(value):
			emission = value
			set_shader_parameter(&"emission", value)
	var emission_energy_multiplier: float = 1.0:
		set(value):
			emission_energy_multiplier = value
			set_shader_parameter(&"energy", value)


	func _init() -> void:
		shader = BASE.shader
		for map: StringName in [&"albedo_map", &"orm_map", &"normal_map"] as Array[StringName]:
			set_shader_parameter(map, BASE.get_shader_parameter(map))

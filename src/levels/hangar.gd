class_name Hangar
extends Level
## The hangar: the great hall where the ships came in, the largest place of the station. It goes from
## north to south; to the north it is open to space, with only a field that keeps the air.
## tools/assetlib/hangar.py places and lights what is seen; the measures here follow it.

const FIELD_SHADER: Shader = preload("res://src/levels/field.gdshader")

## How far one can walk, away from the walls.
const HALF_WIDTH: float = 24.8
const NORTH: float = -30.6
const SOUTH: float = 28.9
## Where the black hole is seen from here, the axis of its disc and how large it is.
const HOLE: Vector3 = Vector3(-0.03, 0.088, -0.995)
const HOLE_AXIS: Vector3 = Vector3(0.26, 0.96, 0.0)
const HOLE_SIZE: float = 0.04
## Its walls are the whitest ones: with the light of the other places they would dazzle.
const EXPOSURE: float = 0.73
## The ship that stands on its legs: one goes under it.
const HAULER: Vector2 = Vector2(14.0, -7.5)
## The inner edge of the frame of the opening, from the floor to the middle of the top.
const FRAME: Array[Vector2] = [Vector2(25.6, 0.0), Vector2(25.6, 10.56), Vector2(18.55, 17.5)]
const FIELD_Z: float = -35.6
## How far into the opening the field can be seen.
const FIELD_WIDTH: float = 2.6
## The pane where the outside is painted: what is farther, like the gates, is over it.
const SKY_Z: float = -37.6


func _ready() -> void:
	bounds = AABB(Vector3(-HALF_WIDTH, -1.0, NORTH), Vector3(HALF_WIDTH * 2.0, 15.0, SOUTH - NORTH))
	_add_model("hangar", 36.0, Vector3(0.0, 3.0, 6.0), Vector2(32.0, 21.0))
	look.environment.tonemap_exposure *= EXPOSURE
	# It is all dark metal: with any less, a median of 55 of 255.
	blackout_light = 0.75
	_add_lights()
	_add_outside()
	_add_floor_and_limits()
	_add_solids_of_model()
	# The one of the model is higher than the invisible walls: scrap would stay on them.
	_add_limit(Transform3D(Basis.IDENTITY, Vector3(0.0, LIMIT_HEIGHT + 0.5, bounds.get_center().z)),
			Vector3(bounds.size.x + 4.0, 1.0, bounds.size.z + 4.0))
	_add_markers()
	apply_quality(SettingsData.Quality.MEDIUM)


func _add_lights() -> void:
	# From the opening, where the disc of the black hole is, but higher.
	look.key.look_at_from_position(Vector3(0.42, 0.95, -0.8), Vector3.ZERO)
	look.key.light_color = Color(1.0, 0.93, 0.82)
	look.key.light_energy = 1.5
	for z: float in [-19.0, 0.0, 19.0] as Array[float]:
		look.add_lamp(Vector3(0.0, 13.0, z), Color(0.82, 0.93, 1.0), 2.6, 34.0)


func _add_outside() -> void:
	var sky: ShaderMaterial = SpaceSky.create_material(HOLE)
	sky.set_shader_parameter(&"axis", HOLE_AXIS.normalized())
	sky.set_shader_parameter(&"hole_size", HOLE_SIZE)
	add_child(SpaceSky.create_panes([PackedVector3Array([Vector3(-37.0, -14.0, SKY_Z), Vector3(74.0, 0.0, 0.0),
			Vector3(0.0, 40.0, 0.0)])], sky))
	add_child(_create_field())


## What keeps the air: it is only seen next to its frame. UV: how far from it, and along it.
func _create_field() -> MeshInstance3D:
	var corners: Array[Vector2] = FRAME.duplicate()
	for i: int in range(FRAME.size() - 1, -1, -1):
		corners.append(FRAME[i] * Vector2(-1.0, 1.0))
	var points: PackedVector3Array = []
	var places: PackedVector2Array = []
	var along: float = 0.0
	for i: int in corners.size():
		var next: Vector2 = corners[(i + 1) % corners.size()]
		var far: float = along + corners[i].distance_to(next)
		var a: Vector2 = corners[i]
		var inner_a: Vector2 = _inside(corners, i)
		var inner_b: Vector2 = _inside(corners, (i + 1) % corners.size())
		for entry: Array in [[a, 0.0, along], [next, 0.0, far], [inner_b, 1.0, far], [a, 0.0, along], [inner_b, 1.0, far], [inner_a, 1.0, along]]:
			var at: Vector2 = entry[0]
			points.append(Vector3(at.x, at.y, FIELD_Z))
			places.append(Vector2(entry[1] as float, entry[2] as float))
		along = far
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = places
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = FIELD_SHADER
	material.set_shader_parameter(&"gas", SpaceSky.GAS)
	mesh.surface_set_material(0, material)
	var field: MeshInstance3D = MeshInstance3D.new()
	field.name = "Field"
	field.mesh = mesh
	field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	field.layers = Look.LAYER_ROOM
	return field


## A corner of the frame, as far into it as the field is seen.
static func _inside(corners: Array[Vector2], index: int) -> Vector2:
	var before: Vector2 = (corners[index] - corners[index - 1]).normalized().orthogonal()
	var after: Vector2 = (corners[(index + 1) % corners.size()] - corners[index]).normalized().orthogonal()
	var middle: Vector2 = before + after
	var side: float = signf(middle.dot(Vector2(0.0, 8.0) - corners[index]))
	return corners[index] + middle * (side * 2.0 * FIELD_WIDTH / middle.length_squared())


func _add_markers() -> void:
	start = _add_marker(Vector3(0.0, 0.0, 22.5), Vector3(0.0, 0.0, -30.0), "PlayerStart")
	_add_spawns([Vector2(0, -26), Vector2(-15, -26), Vector2(9.5, -27.5), Vector2(20.2, -27.6), HAULER, Vector2(-3, -15), Vector2(18.5, 3),
			Vector2(-14, 0.5), Vector2(2.5, -3), Vector2(-19.5, 22), Vector2(19.5, 18), Vector2(13, 20.5)],
			[Vector2(-2.5, 17), Vector2(3, 15), Vector2(-3, 9), Vector2(4, 10.5), Vector2(0.5, 5), Vector2(-3, -4),
			Vector2(3.5, -9), Vector2(0, -12), Vector2(3, -23), Vector2(-9, -25), Vector2(10, -20), Vector2(17, -19), Vector2(12, -7), Vector2(20.5, 4),
			Vector2(12, 7), Vector2(16, 16), Vector2(6, 26), Vector2(-6, 25), Vector2(-15, 24), Vector2(-19.5, 2.5), Vector2(-10, 2), Vector2(-19, -22)])

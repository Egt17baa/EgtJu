class_name SpaceSky
extends RefCounted
## The outside of the station, for the windows of the levels: see space_sky.gdshader.

const SHADER: Shader = preload("res://src/levels/space_sky.gdshader")
const GAS: Texture2D = preload("res://assets/godot_tps_demo/textures/core_inner_noise.png")
## Where the black hole is. tools/assetlib/pieces.py lights the levels from there.
const HOLE: Vector3 = Vector3(0.78, 0.24, -0.58)
## The axis of its disc, which is seen almost from its edge.
const AXIS: Vector3 = Vector3(0.12, 0.95, 0.42)
const PATH_COLUMNS: int = 256
const PATH_ROWS: int = 192
## The same as in the shader.
const MAX_ACROSS: float = 24.0
const STEPS_PER_ROW: int = 3

static var _paths: ImageTexture


## hole: where the black hole is seen from this place.
static func create_material(hole: Vector3 = HOLE) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = SHADER
	# Behind all that is transparent: the panes of a hall are one mesh, and by its middle they would cover what is in front.
	material.render_priority = Material.RENDER_PRIORITY_MIN
	material.set_shader_parameter(&"paths", _light_paths())
	material.set_shader_parameter(&"gas", GAS)
	material.set_shader_parameter(&"hole", hole.normalized())
	material.set_shader_parameter(&"axis", AXIS.normalized())
	return material


## Panes that show the outside. Each one: a corner and its two sides.
static func create_panes(panes: Array[PackedVector3Array], material: ShaderMaterial) -> MeshInstance3D:
	var corners: PackedVector3Array = []
	for pane: PackedVector3Array in panes:
		var a: Vector3 = pane[0]
		corners.append_array([a, a + pane[1], a + pane[1] + pane[2], a, a + pane[1] + pane[2], a + pane[2]])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = corners
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	return _instance(mesh)


## The outside all around, for a camera inside it.
static func create_dome(radius: float, material: ShaderMaterial) -> MeshInstance3D:
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3.ONE * radius * 2.0
	box.material = material
	return _instance(box)


static func _instance(mesh: Mesh) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = "Outside"
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.layers = Look.LAYER_ROOM
	return instance


## How light goes around the hole: for each distance at which it passes (columns) and each
## angle that it has turned (rows, two half turns), the inverse of how far it is: 0 once it
## has left and 1 once it has fallen in. It is the equation of light around a black hole of radius 1.
static func _light_paths() -> ImageTexture:
	if _paths != null:
		return _paths
	var values: PackedFloat32Array = []
	values.resize(PATH_COLUMNS * PATH_ROWS)
	var step: float = TAU / (PATH_ROWS * STEPS_PER_ROW)
	for column: int in PATH_COLUMNS:
		var closeness: float = 0.0
		var change: float = 1.0 / ((column + 0.5) / PATH_COLUMNS * MAX_ACROSS)
		for i: int in PATH_ROWS * STEPS_PER_ROW:
			if i % STEPS_PER_ROW == 1:
				values[(i / STEPS_PER_ROW) * PATH_COLUMNS + column] = closeness
			# The middle point method.
			var half: float = closeness + change * step / 2.0
			var half_change: float = change + (1.5 * closeness * closeness - closeness) * step / 2.0
			closeness += half_change * step
			change += (1.5 * half * half - half) * step
			if closeness <= 0.0 or closeness >= 1.0:
				# It stays there: with nothing between, the soft look would find a disc.
				# From the first row that has nothing yet, which may be this one: a 0 among the 1 looks like the gas of the
				# disc on both of its sides, and leaves specks of light within the hole.
				for row: int in range(ceili(float(i) / STEPS_PER_ROW), PATH_ROWS):
					values[row * PATH_COLUMNS + column] = clampf(closeness, 0.0, 1.0)
				break
	var image: Image = Image.create_from_data(PATH_COLUMNS, PATH_ROWS, false, Image.FORMAT_RF, values.to_byte_array())
	image.convert(Image.FORMAT_RH)
	_paths = ImageTexture.create_from_image(image)
	return _paths

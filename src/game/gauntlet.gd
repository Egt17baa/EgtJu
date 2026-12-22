class_name Gauntlet
extends Node3D
## The glove of the vortex: a sleeve of dark metal over the right forearm, with a ring
## wider than the arm around it, open, where the light of the load lives. It is the only
## dark and lopsided thing on a white robot, so that it is recognised from behind.
## It hangs from the bone of the forearm: +Y goes to the hand.

const DARK: Color = Color(0.045, 0.05, 0.065)
const STEEL: Color = Color(0.2, 0.22, 0.27)
const COPPER: Color = Color(0.42, 0.2, 0.09)
const SIDES: int = 10
const RING_CENTER: Vector3 = Vector3(0.0, 0.26, 0.0)
const RING_RADIUS: float = 0.31

## Whoever holds the glove decides what it shines.
var glow: StandardMaterial3D = StandardMaterial3D.new()


func _init() -> void:
	glow.albedo_color = Color.BLACK
	glow.emission_enabled = true
	var metal: StandardMaterial3D = StandardMaterial3D.new()
	metal.vertex_color_use_as_albedo = true
	metal.metallic = 0.75
	metal.roughness = 0.38
	_add(_build_metal(), metal)
	_add(_build_glow(), glow).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add(mesh: Mesh, material: Material) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.layers |= PlayerModel.LAYER_GLOVE
	add_child(part)
	return part


## Profiles are pairs of radius and height.
func _build_metal() -> ArrayMesh:
	var tool: SurfaceTool = _begin()
	# The sleeve, in steps, wider towards the hand.
	_lathe(tool, [Vector2(0.1, -0.06), Vector2(0.15, -0.04), Vector2(0.155, 0.04), Vector2(0.135, 0.06),
			Vector2(0.14, 0.15), Vector2(0.17, 0.17), Vector2(0.178, 0.35), Vector2(0.155, 0.37),
			Vector2(0.16, 0.4), Vector2(0.185, 0.42), Vector2(0.18, 0.48), Vector2(0.14, 0.49)], DARK, Vector3.ZERO, SIDES)
	# The ring: open, with the light inside.
	_lathe(tool, [Vector2(RING_RADIUS, -0.055), Vector2(RING_RADIUS + 0.06, -0.035), Vector2(RING_RADIUS + 0.06, 0.035),
			Vector2(RING_RADIUS, 0.055), Vector2(RING_RADIUS - 0.012, 0.03)], STEEL, RING_CENTER, 24)
	_lathe(tool, [Vector2(RING_RADIUS - 0.012, -0.03), Vector2(RING_RADIUS, -0.055)], STEEL, RING_CENTER, 24)
	# Three arms hold it, and the outer one is a block that goes on past the elbow.
	for angle: float in [0.0, TAU / 3.0, -TAU / 3.0] as Array[float]:
		var way: Basis = Basis(Vector3.UP, angle)
		_box(tool, Transform3D(way, RING_CENTER + way * Vector3(0.245, 0.0, 0.0)), Vector3(0.17, 0.06, 0.045), COPPER)
	_wedge(tool, Vector3(0.21, -0.02, 0.0), Vector3(0.12, 0.56, 0.2), Vector3(0.03, 0.56, 0.06), DARK)
	_wedge(tool, Vector3(0.26, 0.06, 0.0), Vector3(0.09, 0.24, 0.12), Vector3(0.05, 0.24, 0.08), COPPER)
	return tool.commit()


func _build_glow() -> ArrayMesh:
	var tool: SurfaceTool = _begin()
	# Upwards on the inside, so that it faces inwards. The two edges are seen from outside.
	_lathe(tool, [Vector2(RING_RADIUS - 0.008, 0.045), Vector2(RING_RADIUS - 0.04, 0.0),
			Vector2(RING_RADIUS - 0.008, -0.045)], Color.WHITE, RING_CENTER, 24)
	for y: float in [-0.052, 0.052] as Array[float]:
		_lathe(tool, [Vector2(RING_RADIUS + 0.045, y - 0.012), Vector2(RING_RADIUS + 0.052, y),
				Vector2(RING_RADIUS + 0.045, y + 0.012)], Color.WHITE, RING_CENTER, 24)
	for y: float in [0.105, 0.385] as Array[float]:
		_lathe(tool, [Vector2(0.146, y - 0.014), Vector2(0.168, y - 0.008), Vector2(0.168, y + 0.008),
				Vector2(0.146, y + 0.014)], Color.WHITE, Vector3.ZERO, SIDES)
	return tool.commit()


## Flat faces: it is hard metal.
func _begin() -> SurfaceTool:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	return tool


## Turns a profile around Y. The profile goes up along the outside.
func _lathe(tool: SurfaceTool, profile: Array[Vector2], color: Color, center: Vector3, sides: int) -> void:
	for side: int in sides:
		var a: Vector3 = Basis(Vector3.UP, TAU * side / sides) * Vector3.RIGHT
		var b: Vector3 = Basis(Vector3.UP, TAU * (side + 1) / sides) * Vector3.RIGHT
		for i: int in profile.size() - 1:
			var low: Vector2 = profile[i]
			var high: Vector2 = profile[i + 1]
			_quad(tool, center + a * low.x + Vector3.UP * low.y, center + b * low.x + Vector3.UP * low.y,
					center + b * high.x + Vector3.UP * high.y, center + a * high.x + Vector3.UP * high.y, color)


## A box whose lower side can be smaller than the upper one.
func _wedge(tool: SurfaceTool, center: Vector3, above: Vector3, below: Vector3, color: Color) -> void:
	var corners: Array[Vector3] = []
	for level: Vector3 in [Vector3(below.x, -below.y, below.z), above] as Array[Vector3]:
		for way: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)] as Array[Vector2]:
			corners.append(center + Vector3(way.x * level.x, level.y, way.y * level.z) / 2.0)
	_quad(tool, corners[4], corners[7], corners[6], corners[5], color)
	_quad(tool, corners[0], corners[1], corners[2], corners[3], color)
	for i: int in 4:
		var next: int = (i + 1) % 4
		_quad(tool, corners[next], corners[i], corners[i + 4], corners[next + 4], color)


func _box(tool: SurfaceTool, at: Transform3D, size: Vector3, color: Color) -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	var faces: PackedVector3Array = box.get_faces()
	for i: int in range(0, faces.size(), 3):
		_triangle(tool, at * faces[i], at * faces[i + 1], at * faces[i + 2], color)


func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_triangle(tool, a, c, b, color)
	_triangle(tool, a, d, c, color)


func _triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal: Vector3 = (c - a).cross(b - a).normalized()
	for point: Vector3 in [a, b, c] as Array[Vector3]:
		tool.set_color(color)
		tool.set_normal(normal)
		tool.add_vertex(point)

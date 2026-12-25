class_name VfxKit
extends RefCounted
## Textures, meshes and materials that the effects share. Each one is made once,
## during the load, and nothing is created while playing.

const NOISE_SIZE: int = 256

static var _noise: ImageTexture
static var _materials: Dictionary[String, ShaderMaterial] = {}
static var _meshes: Dictionary[StringName, Mesh] = {}


## Soft clouds that repeat without a seam, with their values spread over 0 to 1.
static func noise() -> ImageTexture:
	if _noise == null:
		var source: FastNoiseLite = FastNoiseLite.new()
		source.seed = 7
		source.frequency = 0.022
		source.fractal_octaves = 4
		var image: Image = source.get_seamless_image(NOISE_SIZE, NOISE_SIZE)
		image.convert(Image.FORMAT_L8)
		image.generate_mipmaps()
		_noise = ImageTexture.create_from_image(image)
	return _noise


## The material of one of the shaders in this folder. With a variant it is a different
## shader: with DISTORTION it reads the screen, and the plain one does not pay for it.
static func material(shader_name: String, variant_name: String = "") -> ShaderMaterial:
	var key: String = shader_name + variant_name
	if not _materials.has(key):
		var shader: Shader = load("res://src/vfx/%s.gdshader" % shader_name)
		if not variant_name.is_empty():
			var variant: Shader = Shader.new()
			variant.code = shader.code.replace("//VARIANT", "#define " + variant_name)
			shader = variant
		var made: ShaderMaterial = ShaderMaterial.new()
		made.shader = shader
		for uniform: Dictionary in shader.get_shader_uniform_list():
			if uniform["name"] == "noise":
				made.set_shader_parameter(&"noise", noise())
		_materials[key] = made
	return _materials[key]


## A node that draws one of the shared meshes. It never casts shadows.
static func instance(mesh: Mesh, with: Material) -> MeshInstance3D:
	var made: MeshInstance3D = MeshInstance3D.new()
	made.mesh = mesh
	made.material_override = with
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return made


static func quad() -> Mesh:
	if not _meshes.has(&"quad"):
		_meshes[&"quad"] = QuadMesh.new()
	return _meshes[&"quad"]


## Lies on the floor, from -1 to 1.
static func plane() -> Mesh:
	if not _meshes.has(&"plane"):
		var mesh: PlaneMesh = PlaneMesh.new()
		mesh.size = Vector2(2, 2)
		_meshes[&"plane"] = mesh
	return _meshes[&"plane"]


## Of radius 1.
static func sphere() -> Mesh:
	if not _meshes.has(&"sphere"):
		var mesh: SphereMesh = SphereMesh.new()
		mesh.radius = 1.0
		mesh.height = 2.0
		mesh.radial_segments = 40
		mesh.rings = 20
		_meshes[&"sphere"] = mesh
	return _meshes[&"sphere"]


## Quads for sparks and threads: the shader stretches each one along its path.
## The normal is its direction and UV2 two random numbers.
static func sparks(count: int) -> Mesh:
	var key: StringName = &"sparks%d" % count
	if not _meshes.has(key):
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = count
		var tool: SurfaceTool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i: int in count:
			tool.set_normal(_direction(rng))
			tool.set_uv2(Vector2(rng.randf(), rng.randf()))
			_add_strip(tool, 1)
		_meshes[key] = tool.commit()
	return _meshes[key]


## Loose plates and splinters around the origin.
static func shards(count: int) -> Mesh:
	var key: StringName = &"shards%d" % count
	if not _meshes.has(key):
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = count
		var tool: SurfaceTool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
		for i: int in count:
			var box: BoxMesh = BoxMesh.new()
			box.size = Vector3(rng.randf_range(0.1, 0.42), rng.randf_range(0.05, 0.12), rng.randf_range(0.1, 0.3))
			var arrays: Array = box.get_mesh_arrays()
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var way: Vector3 = _direction(rng)
			tool.set_custom(0, Color(way.x, way.y, way.z, rng.randf()))
			for index: int in indices:
				tool.set_normal(normals[index])
				tool.add_vertex(vertices[index])
		_meshes[key] = tool.commit()
	return _meshes[key]


## A torn bit of plate, bent across its middle, about a hand long.
static func splinter() -> Mesh:
	if not _meshes.has(&"splinter"):
		var points: PackedVector3Array = [Vector3(-0.13, 0.03, -0.05), Vector3(-0.09, 0.03, 0.06), Vector3(0.01, 0.0, 0.045),
				Vector3(0.0, 0.0, -0.06), Vector3(0.14, 0.05, 0.01)]
		var tool: SurfaceTool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for face: Vector3i in [Vector3i(0, 3, 1), Vector3i(3, 2, 1), Vector3i(3, 4, 2)] as Array[Vector3i]:
			_add_face(tool, points[face.x], points[face.y], points[face.z])
			var thick: Vector3 = Vector3.DOWN * 0.012
			_add_face(tool, points[face.x] + thick, points[face.z] + thick, points[face.y] + thick)
		_meshes[&"splinter"] = tool.commit()
	return _meshes[&"splinter"]


## A bolt with its head, lying.
static func screw() -> Mesh:
	if not _meshes.has(&"screw"):
		var tool: SurfaceTool = SurfaceTool.new()
		var head: CylinderMesh = CylinderMesh.new()
		head.top_radius = 0.038
		head.bottom_radius = 0.038
		head.height = 0.03
		head.radial_segments = 6
		head.rings = 0
		var stem: CylinderMesh = CylinderMesh.new()
		stem.top_radius = 0.018
		stem.bottom_radius = 0.018
		stem.height = 0.09
		stem.radial_segments = 5
		stem.rings = 0
		stem.cap_top = false
		var lying: Basis = Basis(Vector3.BACK, PI / 2.0)
		tool.append_from(head, 0, Transform3D(lying, Vector3(-0.05, 0.03, 0.0)))
		tool.append_from(stem, 0, Transform3D(lying, Vector3(0.01, 0.03, 0.0)))
		_meshes[&"screw"] = tool.commit()
	return _meshes[&"screw"]


## Round, for its shader to stretch and to flatten.
static func drop() -> Mesh:
	if not _meshes.has(&"drop"):
		var mesh: SphereMesh = SphereMesh.new()
		mesh.radius = 0.035
		mesh.height = 0.07
		mesh.radial_segments = 7
		mesh.rings = 2
		_meshes[&"drop"] = mesh
	return _meshes[&"drop"]


## A thin tube of 1 metre along X, with joints enough to bend.
static func cable() -> Mesh:
	const JOINTS: int = 14
	const RADIUS: float = 0.016
	if not _meshes.has(&"cable"):
		var tool: SurfaceTool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for joint: int in JOINTS + 1:
			for side: int in 3:
				var out: Vector3 = Vector3(0.0, 1.0, 0.0).rotated(Vector3.RIGHT, TAU * side / 3.0)
				tool.set_normal(out)
				tool.add_vertex(Vector3(float(joint) / JOINTS - 0.5, 0.0, 0.0) + out * RADIUS)
		for joint: int in JOINTS:
			for side: int in 3:
				var a: int = joint * 3 + side
				var b: int = joint * 3 + (side + 1) % 3
				for index: int in [a, a + 3, b, b, a + 3, b + 3] as Array[int]:
					tool.add_index(index)
		_meshes[&"cable"] = tool.commit()
	return _meshes[&"cable"]


## A strip for each branch of a bolt. UV2 is where it leaves the trunk, which has
## a 0, and its angle in turns.
static func bolt() -> Mesh:
	if not _meshes.has(&"bolt"):
		var tool: SurfaceTool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_uv2(Vector2.ZERO)
		_add_strip(tool, 22)
		for branch: Vector2 in [Vector2(0.25, 0.1), Vector2(0.45, 0.6), Vector2(0.68, 0.35)] as Array[Vector2]:
			tool.set_uv2(branch)
			_add_strip(tool, 8)
		_meshes[&"bolt"] = tool.commit()
	return _meshes[&"bolt"]


static func strip(steps: int) -> Mesh:
	var key: StringName = &"strip%d" % steps
	if not _meshes.has(key):
		var tool: SurfaceTool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_add_strip(tool, steps)
		_meshes[key] = tool.commit()
	return _meshes[key]


static func _add_face(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	tool.set_normal((c - a).cross(b - a).normalized())
	for point: Vector3 in [a, b, c] as Array[Vector3]:
		tool.add_vertex(point)


## Only the UVs matter: the shaders place the vertices.
static func _add_strip(tool: SurfaceTool, steps: int) -> void:
	for step: int in steps:
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1),
				Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)] as Array[Vector2]:
			tool.set_uv(Vector2(corner.x, (step + corner.y) / steps))
			tool.add_vertex(Vector3.ZERO)


static func _direction(rng: RandomNumberGenerator) -> Vector3:
	var y: float = rng.randf_range(-0.55, 1.0)
	var turn: float = rng.randf_range(-PI, PI)
	var flat: float = sqrt(1.0 - y * y)
	return Vector3(cos(turn) * flat, y, sin(turn) * flat)

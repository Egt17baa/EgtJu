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


## The material of one of the shaders in this folder. With distortion it reads the
## screen, which is a different shader: the plain one does not pay for it.
static func material(shader_name: String, distortion: bool = false) -> ShaderMaterial:
	var key: String = shader_name + ("+distortion" if distortion else "")
	if not _materials.has(key):
		var shader: Shader = load("res://src/vfx/%s.gdshader" % shader_name)
		if distortion:
			var variant: Shader = Shader.new()
			variant.code = shader.code.replace("//VARIANT", "#define DISTORTION")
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

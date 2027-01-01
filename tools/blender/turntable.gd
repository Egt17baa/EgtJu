extends SceneTree
## A sheet of what the game loads, seen from all around and, small, as a phone shows it: each row, one of its levels of detail.
##   xvfb-run -a -s "-screen 0 1600x1200x24" godot --path . --rendering-method mobile --resolution 1600x1200 \
##     -s res://tools/blender/turntable.gd -- --out=SHEET.png --mesh=res://assets/vortice/characters/vega.res [--angles=5] [--rows=3]

const EYE_PITCH: float = 12.0

var _args: Dictionary[String, String] = {}


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_args[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	_take.call_deferred()


func _take() -> void:
	var mesh: Mesh = load(_args["--mesh"])
	var angles: int = int(_args.get("--angles", "5"))
	var rows: int = int(_args.get("--rows", "2"))
	var box: AABB = mesh.get_aabb()
	var size: float = maxf(Vector2(box.size.x, box.size.z).length(), box.size.y) * 1.05
	var place: Node3D = Node3D.new()
	root.add_child(place)
	var details: ImporterMesh = ImporterMesh.from_mesh(mesh)
	for row: int in rows:
		var shown: Mesh = mesh if row == 0 else _level(details, row - 1)
		if shown == null:
			break
		for i: int in angles:
			var body: MeshInstance3D = MeshInstance3D.new()
			body.mesh = shown
			body.lod_bias = 100.0
			var pivot: Node3D = Node3D.new()
			pivot.position = Vector3((i - (angles - 1) * 0.5) * size, ((rows - 1) * 0.5 - row) * size, 0.0)
			pivot.basis = Basis(Vector3.RIGHT, deg_to_rad(EYE_PITCH)) * Basis(Vector3.UP, TAU * i / angles + 0.5 + PI)
			body.position = -box.get_center()
			pivot.add_child(body)
			place.add_child(pivot)
	_light(place)
	var camera: Camera3D = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var view: Vector2 = root.get_visible_rect().size
	camera.size = maxf(size * rows, size * angles * view.y / view.x)
	camera.position.z = size * 5.0
	place.add_child(camera)
	camera.make_current()
	for i: int in 4:
		await RenderingServer.frame_post_draw
	var error: Error = root.get_texture().get_image().save_png(_args["--out"])
	if error != OK:
		push_error("Could not save %s" % _args["--out"])
	quit()


## One of its levels of detail as a mesh, or null.
func _level(details: ImporterMesh, level: int) -> ArrayMesh:
	if level >= details.get_surface_lod_count(0):
		return null
	var arrays: Array = details.get_surface_arrays(0)
	arrays[Mesh.ARRAY_INDEX] = details.get_surface_lod_indices(0, level)
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, details.get_surface_format(0))
	mesh.surface_set_material(0, details.get_surface_material(0))
	return mesh


func _light(place: Node3D) -> void:
	for lamp: Array in [[Vector3(-40, 35, 0), 1.6, Color(1.0, 0.97, 0.92)], [Vector3(-10, -120, 0), 0.8, Color(0.6, 0.8, 1.0)]] as Array[Array]:
		var sun: DirectionalLight3D = DirectionalLight3D.new()
		sun.rotation_degrees = lamp[0]
		sun.light_energy = lamp[1]
		sun.light_color = lamp[2]
		place.add_child(sun)
	var world: WorldEnvironment = WorldEnvironment.new()
	var look: Environment = Environment.new()
	var sky: Sky = Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	look.sky = sky
	look.background_mode = Environment.BG_COLOR
	look.background_color = Color(0.30, 0.36, 0.45)
	look.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	look.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	look.tonemap_mode = Environment.TONE_MAPPER_AGX
	world.environment = look
	place.add_child(world)

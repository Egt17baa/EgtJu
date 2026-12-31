extends SceneTree
## The half of tools/blender/build.py that needs the engine: it leaves in each part the triangles that it needs, and saves what
## the game loads, with its levels of detail. Not to be run by hand:
##   godot --headless --path . -s res://tools/blender/save.gd -- --step=simplify|save --work=DIR

## Of the triangles of what casts a shadow, how many are left in the mesh that is only for that.
const SHADOW_DETAIL: float = 0.14

var _work: String = ""


func _initialize() -> void:
	var step: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--work="):
			_work = arg.trim_prefix("--work=")
		elif arg.begins_with("--step="):
			step = arg.trim_prefix("--step=")
	if step == "simplify":
		_simplify()
	else:
		_save_meshes()
	quit()


func _read(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(_work.path_join(path)))


## Each part, down to the triangles that it needs to be as far from the original as it says.
func _simplify() -> void:
	for part: Dictionary in _read("simplify.json") as Array:
		var path: String = _work.path_join("raw").path_join(part["file"] as String)
		var file: FileAccess = FileAccess.open(path, FileAccess.READ)
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = file.get_buffer((part["points"] as int) * 12).to_vector3_array()
		arrays[Mesh.ARRAY_INDEX] = file.get_buffer((part["triangles"] as int) * 12).to_int32_array()
		var tool: SurfaceTool = SurfaceTool.new()
		tool.create_from_arrays(arrays)
		var few: PackedInt32Array = tool.generate_lod((part["error"] as float) / (part["size"] as float), 3)
		FileAccess.open(path + ".few", FileAccess.WRITE).store_buffer(few.to_byte_array())


func _save_meshes() -> void:
	for made: Dictionary in _read("meshes.json") as Array:
		var file: FileAccess = FileAccess.open(_work.path_join(made["file"] as String), FileAccess.READ)
		var count: int = made["points"]
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = file.get_buffer(count * 12).to_vector3_array()
		arrays[Mesh.ARRAY_NORMAL] = file.get_buffer(count * 12).to_vector3_array()
		arrays[Mesh.ARRAY_TANGENT] = file.get_buffer(count * 16).to_float32_array()
		arrays[Mesh.ARRAY_TEX_UV] = file.get_buffer(count * 8).to_vector2_array()
		arrays[Mesh.ARRAY_TEX_UV2] = file.get_buffer(count * 8).to_vector2_array()
		var limbs: PackedByteArray = file.get_buffer(count * 8)
		var flags: int = 0
		if made.has("limbs"):
			arrays[Mesh.ARRAY_CUSTOM0] = limbs
			flags = Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		var bones: PackedInt32Array = file.get_buffer(count * 16).to_int32_array()
		var weights: PackedFloat32Array = file.get_buffer(count * 16).to_float32_array()
		arrays[Mesh.ARRAY_INDEX] = file.get_buffer((made["triangles"] as int) * 12).to_int32_array()
		if not (made["bones"] as Array).is_empty():
			var binds: Array[StringName] = _binds(made)
			var places: PackedInt32Array = []
			for bone: String in made["bones"] as Array:
				places.append(binds.find(StringName(bone)))
				if places[-1] < 0:
					push_error("%s: there is no bone %s" % [made["mesh"], bone])
			for i: int in bones.size():
				bones[i] = places[bones[i]]
			arrays[Mesh.ARRAY_BONES] = bones
			arrays[Mesh.ARRAY_WEIGHTS] = weights
		var material: Material = load(made["material"] as String)
		var whole: ImporterMesh = _with_details(arrays, material, flags)
		_save((_with_lamps(whole, arrays, material, flags) if made.has("keeps_lamps") else whole).get_mesh(), made["mesh"] as String)
		if made.has("pieces"):
			_save_pieces(made["pieces"] as Dictionary)
		if made.has("shadow"):
			arrays[Mesh.ARRAY_INDEX] = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).slice(0, (made["casting"] as int) * 3)
			_save(_shadow_of(_with_details(arrays, material, flags), arrays), made["shadow"] as String)


## What it breaks into, each one around its own middle, with the names that Wreckage looks for.
func _save_pieces(made: Dictionary) -> void:
	var material: Material = load(made["material"] as String)
	var library: MeshLibrary = MeshLibrary.new()
	var total: int = 0
	for piece: Dictionary in made["list"] as Array:
		var file: FileAccess = FileAccess.open(_work.path_join(piece["file"] as String), FileAccess.READ)
		var count: int = piece["points"]
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = file.get_buffer(count * 12).to_vector3_array()
		arrays[Mesh.ARRAY_NORMAL] = file.get_buffer(count * 12).to_vector3_array()
		arrays[Mesh.ARRAY_TANGENT] = file.get_buffer(count * 16).to_float32_array()
		arrays[Mesh.ARRAY_TEX_UV] = file.get_buffer(count * 8).to_vector2_array()
		arrays[Mesh.ARRAY_TEX_UV2] = file.get_buffer(count * 8).to_vector2_array()
		arrays[Mesh.ARRAY_INDEX] = file.get_buffer((piece["triangles"] as int) * 12).to_int32_array()
		var mesh: ArrayMesh = _with_fewer(arrays, material, piece["most"] as int)
		var middle: Array = piece["middle"]
		var id: int = library.get_item_count()
		library.create_item(id)
		library.set_item_name(id, piece["name"] as String)
		library.set_item_mesh(id, mesh)
		library.set_item_mesh_transform(id, Transform3D(Basis.IDENTITY, Vector3(middle[0] as float, middle[1] as float, middle[2] as float)))
		var left: float = mesh.surface_get_array_index_len(0) / 3.0
		total += int(left)
		print("  %s: %d triangles of %d, %s" % [piece["name"], left, piece["triangles"], mesh.get_aabb().size])
	print("%s: %d triangles" % [(made["mesh"] as String).get_file(), total])
	var error: Error = ResourceSaver.save(library, made["mesh"] as String, ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error("Could not save %s: %s" % [made["mesh"], error_string(error)])


## The same surface with that many triangles at most, or a few more, and with its levels of detail.
func _with_fewer(arrays: Array, material: Material, most: int) -> ArrayMesh:
	var whole: ImporterMesh = _with_details(arrays, null, 0)
	var chosen: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for lod: int in whole.get_surface_lod_count(0):
		if chosen.size() <= most * 3:
			break
		chosen = whole.get_surface_lod_indices(0, lod)
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	for i: int in chosen:
		tool.set_normal((arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)[i])
		tool.set_tangent(Plane(tangents[i * 4], tangents[i * 4 + 1], tangents[i * 4 + 2], tangents[i * 4 + 3]))
		tool.set_uv((arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array)[i])
		tool.set_uv2((arrays[Mesh.ARRAY_TEX_UV2] as PackedVector2Array)[i])
		tool.add_vertex((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)[i])
	tool.index()
	return _with_details(tool.commit_to_arrays(), material, 0).get_mesh()


## The names of what a mesh can hang from, in order: those that it says, those of a skin, or the bones of the skeleton of a scene.
func _binds(made: Dictionary) -> Array[StringName]:
	var names: Array[StringName] = []
	if made.has("binds"):
		for bone: String in made["binds"] as Array:
			names.append(StringName(bone))
	elif made.has("skin"):
		var skin: Skin = load(made["skin"] as String)
		for i: int in skin.get_bind_count():
			names.append(skin.get_bind_name(i))
	else:
		var scene: Node = (load(made["skeleton"] as String) as PackedScene).instantiate()
		var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
		for i: int in skeleton.get_bone_count():
			names.append(skeleton.get_bone_name(i))
		scene.free()
	return names


func _with_details(arrays: Array, material: Material, flags: int) -> ImporterMesh:
	var importer: ImporterMesh = ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, material, "", flags)
	importer.generate_lods(25.0, 60.0, [])
	return importer


## The same, but none of its levels loses its lights: as they are small, they are the first that the engine takes away.
func _with_lamps(whole: ImporterMesh, arrays: Array, material: Material, flags: int) -> ImporterMesh:
	var glow: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var all: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var lamps: PackedInt32Array = []
	for i: int in range(0, all.size(), 3):
		if glow[all[i]].x > 0.5:
			lamps.append_array(all.slice(i, i + 3))
	var lods: Dictionary = {}
	for lod: int in whole.get_surface_lod_count(0):
		var kept: PackedInt32Array = lamps.duplicate()
		var indices: PackedInt32Array = whole.get_surface_lod_indices(0, lod)
		for i: int in range(0, indices.size(), 3):
			if glow[indices[i]].x <= 0.5:
				kept.append_array(indices.slice(i, i + 3))
		# The last ones would be hardly more than lamps.
		if indices.size() > lamps.size():
			lods[whole.get_surface_lod_size(0, lod)] = kept
	var importer: ImporterMesh = ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods, material, "", flags)
	return importer


## Much simpler, without anything that a shadow does not need.
func _shadow_of(whole: ImporterMesh, arrays: Array) -> ArrayMesh:
	var most: float = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() * SHADOW_DETAIL
	var lod: int = 0
	while lod < whole.get_surface_lod_count(0) - 1 and whole.get_surface_lod_indices(0, lod).size() > most:
		lod += 1
	var bones: Variant = arrays[Mesh.ARRAY_BONES]
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in whole.get_surface_lod_indices(0, lod):
		if bones != null:
			tool.set_bones((bones as PackedInt32Array).slice(i * 4, i * 4 + 4))
			tool.set_weights((arrays[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array).slice(i * 4, i * 4 + 4))
		tool.add_vertex((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)[i])
	tool.index()
	return tool.commit()


func _save(mesh: ArrayMesh, path: String) -> void:
	var error: Error = ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error("Could not save %s: %s" % [path, error_string(error)])
	var levels: PackedStringArray = []
	var details: ImporterMesh = ImporterMesh.from_mesh(mesh)
	for lod: int in details.get_surface_lod_count(0):
		levels.append(str(details.get_surface_lod_indices(0, lod).size() / 3.0))
	print("%s: %d triangles, %d points, then %s; %s" % [path.get_file(), mesh.surface_get_array_index_len(0) / 3.0,
			mesh.surface_get_array_len(0), ", ".join(levels), mesh.get_aabb()])

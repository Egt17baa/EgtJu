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
	var libraries: Dictionary[String, MeshLibrary] = {}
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
		if made.has("item"):
			var library: MeshLibrary = libraries.get_or_add(made["mesh"] as String, MeshLibrary.new())
			_add_item(library, made["item"] as String, _plain(arrays, arrays[Mesh.ARRAY_INDEX] as PackedInt32Array, material, flags))
			_add_item(library, "%s_far" % made["item"], _far_of(whole, arrays, made["far"] as float, material, flags))
			continue
		_save((_with_lamps(whole, arrays, material, flags) if made.has("keeps_lamps") else whole).get_mesh(), made["mesh"] as String)
		if made.has("shadow"):
			arrays[Mesh.ARRAY_INDEX] = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).slice(0, (made["casting"] as int) * 3)
			_save(_shadow_of(_with_details(arrays, material, flags), arrays), made["shadow"] as String)
	for path: String in libraries:
		if ResourceSaver.save(libraries[path], path, ResourceSaver.FLAG_COMPRESS) != OK:
			push_error("Could not save %s" % path)


func _add_item(library: MeshLibrary, title: String, mesh: ArrayMesh) -> void:
	var item: int = library.get_last_unused_item_id()
	library.create_item(item)
	library.set_item_name(item, title)
	library.set_item_mesh(item, mesh)
	print("%s: %d triangles, %d points, %s" % [title, mesh.surface_get_array_index_len(0) / 3.0, mesh.surface_get_array_len(0), mesh.get_aabb()])


## Those triangles, without the points that they do not need. By hand: a SurfaceTool loses what is in CUSTOM0.
func _plain(arrays: Array, indices: PackedInt32Array, material: Material, flags: int) -> ArrayMesh:
	var places: Dictionary[int, int] = {}
	var order: PackedInt32Array = []
	for index: int in indices:
		order.append(places.get_or_add(index, places.size()) as int)
	var count: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var kept: Array = []
	kept.resize(Mesh.ARRAY_MAX)
	for kind: int in Mesh.ARRAY_INDEX:
		if arrays[kind] == null:
			continue
		@warning_ignore("integer_division")
		var each: int = len(arrays[kind]) / count
		# Another one of its type, as long as it has to be.
		var some: Variant = arrays[kind].slice(0, places.size() * each)
		for from: int in places:
			for k: int in each:
				some[places[from] * each + k] = arrays[kind][from * each + k]
		kept[kind] = some
	kept[Mesh.ARRAY_INDEX] = order
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, kept, [], {}, flags)
	mesh.surface_set_material(0, material)
	return mesh


## For who sees it from far: the first of its levels of detail with so few triangles.
func _far_of(whole: ImporterMesh, arrays: Array, part: float, material: Material, flags: int) -> ArrayMesh:
	var most: float = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() * part
	var lod: int = 0
	while lod < whole.get_surface_lod_count(0) - 1 and whole.get_surface_lod_indices(0, lod).size() > most:
		lod += 1
	return _plain(arrays, whole.get_surface_lod_indices(0, lod), material, flags)


## The names of what a mesh can hang from, in order: those of a skin, or the bones of the skeleton of a scene.
func _binds(made: Dictionary) -> Array[StringName]:
	var names: Array[StringName] = []
	if made.has("skin"):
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

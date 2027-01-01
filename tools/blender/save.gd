extends SceneTree
## The half of tools/blender/build.py that needs the engine: it leaves in each part the triangles that it needs, and saves what
## the game loads, with its levels of detail. Not to be run by hand:
##   godot --headless --path . -s res://tools/blender/save.gd -- --step=simplify|save --work=DIR

## Of the triangles of what casts a shadow, how many are left in the mesh that is only for that.
const SHADOW_DETAIL: float = 0.14
## Edges that turn more than this, in degrees, are cut in the levels of detail. As CREASE in build.py.
const CREASE: float = 50.0
## As long as they are this near, in degrees, from those that a level needs, it keeps the normals that the textures are for.
const KEPT: float = 12.0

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
			if made.has("keeps_lamps"):
				whole = _with_lamps(whole, material, flags)
			_add_item(library, "%s_far" % made["item"], _far_of(whole, made["far"] as float, material, flags))
			continue
		_save((_with_lamps(whole, material, flags) if made.has("keeps_lamps") else whole).get_mesh(), made["mesh"] as String)
		if made.has("shadow"):
			arrays[Mesh.ARRAY_INDEX] = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).slice(0, (made["casting"] as int) * 3)
			_save(_shadow_of(_with_details(arrays, material, flags)), made["shadow"] as String)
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
	var kept: Array = _points(arrays, PackedInt32Array(places.keys()))
	kept[Mesh.ARRAY_INDEX] = order
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, kept, [], {}, flags)
	mesh.surface_set_material(0, material)
	return mesh


## All that those points have, in that order.
func _points(arrays: Array, chosen: PackedInt32Array) -> Array:
	var count: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var result: Array = []
	result.resize(Mesh.ARRAY_MAX)
	for kind: int in Mesh.ARRAY_INDEX:
		if arrays[kind] == null:
			continue
		@warning_ignore("integer_division")
		var each: int = len(arrays[kind]) / count
		# Another one of its type.
		var some: Variant = arrays[kind].slice(0, 0)
		some.resize(chosen.size() * each)
		for i: int in chosen.size():
			for k: int in each:
				some[i * each + k] = arrays[kind][chosen[i] * each + k]
		result[kind] = some
	return result


## For who sees it from far: the first of its levels of detail with so few triangles.
func _far_of(whole: ImporterMesh, part: float, material: Material, flags: int) -> ArrayMesh:
	var arrays: Array = whole.get_surface_arrays(0)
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
	var first: ImporterMesh = ImporterMesh.new()
	first.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, material, "", flags)
	first.generate_lods(25.0, 60.0, [])
	var normals: PackedVector3Array = (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
	var tangents: PackedFloat32Array = (arrays[Mesh.ARRAY_TANGENT] as PackedFloat32Array).duplicate()
	var chosen: PackedInt32Array = PackedInt32Array(range(normals.size()))
	var lods: Dictionary = {}
	for lod: int in first.get_surface_lod_count(0):
		lods[first.get_surface_lod_size(0, lod)] = _faced(arrays, first.get_surface_lod_indices(0, lod), chosen, normals, tangents)
	var all: Array = _points(arrays, chosen)
	all[Mesh.ARRAY_NORMAL] = normals
	all[Mesh.ARRAY_TANGENT] = tangents
	all[Mesh.ARRAY_INDEX] = arrays[Mesh.ARRAY_INDEX]
	var result: ImporterMesh = ImporterMesh.new()
	result.add_surface(Mesh.PRIMITIVE_TRIANGLES, all, [], lods, material, "", flags)
	return result


## The triangles of a level of detail, with the normals that they need. The engine leaves them those of the points that are left:
## once a round edge is gone, each of its sides would bend towards the other one, and a box would look like a cushion.
## What has to change goes to more points, at the end: chosen is which one each of them was.
func _faced(arrays: Array, indices: PackedInt32Array, chosen: PackedInt32Array, normals: PackedVector3Array, tangents: PackedFloat32Array) -> PackedInt32Array:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	# Of the faces around each place: which way they look, as long as how much they count.
	var around: Dictionary[Vector3, PackedVector3Array] = {}
	var faces: PackedVector3Array = []
	for i: int in range(0, indices.size(), 3):
		var a: Vector3 = points[indices[i]]
		var b: Vector3 = points[indices[i + 1]]
		var c: Vector3 = points[indices[i + 2]]
		var face: Vector3 = (c - a).cross(b - a)
		faces.append(face.normalized())
		for corner: Array in [[a, b, c], [b, c, a], [c, a, b]] as Array[Array]:
			var angle: float = ((corner[1] as Vector3) - (corner[0] as Vector3)).angle_to((corner[2] as Vector3) - (corner[0] as Vector3))
			var those: PackedVector3Array = around.get_or_add(corner[0] as Vector3, PackedVector3Array())
			those.append(face * angle)
			around[corner[0] as Vector3] = those
	var result: PackedInt32Array = indices.duplicate()
	var added: Dictionary[Array, int] = {}
	for i: int in indices.size():
		var index: int = indices[i]
		@warning_ignore("integer_division")
		var own: Vector3 = faces[i / 3]
		if own == Vector3.ZERO:
			continue
		var total: Vector3 = Vector3.ZERO
		for other: Vector3 in around[points[index]]:
			if other.normalized().dot(own) > cos(deg_to_rad(CREASE)):
				total += other
		total = total.normalized()
		if total.dot(normals[index]) > cos(deg_to_rad(KEPT)):
			continue
		var key: Array = [index, Vector3i((total * 50.0).round())]
		if not added.has(key):
			added[key] = chosen.size()
			chosen.append(index)
			normals.append(total)
			# Along the textures of this triangle: that of the point may be across its new normal.
			var first: int = i - i % 3
			var side: Vector2 = uv[indices[first + 1]] - uv[indices[first]]
			var other_side: Vector2 = uv[indices[first + 2]] - uv[indices[first]]
			var way: Vector3 = (points[indices[first + 1]] - points[indices[first]]) * other_side.y - (points[indices[first + 2]] - points[indices[first]]) * side.y
			way = (way * signf(side.cross(other_side))).slide(total).normalized()
			if way == Vector3.ZERO:
				way = total.cross(Vector3.UP if absf(total.y) < 0.9 else Vector3.RIGHT).normalized()
			tangents.append_array([way.x, way.y, way.z, tangents[index * 4 + 3]])
		result[i] = added[key]
	return result


## The same, but none of its levels loses its lights: as they are small, they are the first that the engine takes away.
func _with_lamps(whole: ImporterMesh, material: Material, flags: int) -> ImporterMesh:
	var arrays: Array = whole.get_surface_arrays(0)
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
func _shadow_of(whole: ImporterMesh) -> ArrayMesh:
	var arrays: Array = whole.get_surface_arrays(0)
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

extends SceneTree
## The half of tools/blender/build.py that needs the engine: it leaves in each part the triangles that it needs, and saves what
## the game loads, with its levels of detail. Not to be run by hand:
##   godot --headless --path . -s res://tools/blender/save.gd -- --step=simplify|save --work=DIR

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
		var levels: Dictionary[float, PackedInt32Array] = {}
		for level: Dictionary in made["levels"] as Array:
			levels[level["error"] as float] = file.get_buffer((level["triangles"] as int) * 12).to_int32_array()
		var casts: PackedInt32Array = file.get_buffer((made["casting"] as int) * 12).to_int32_array()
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
		var whole: ImporterMesh = _with_details(arrays, material, flags, levels)
		if made.has("item"):
			var library: MeshLibrary = libraries.get_or_add(made["mesh"] as String, MeshLibrary.new())
			_add_item(library, made["item"] as String, _plain(arrays, arrays[Mesh.ARRAY_INDEX] as PackedInt32Array, material, flags))
			if made.has("keeps_lamps"):
				whole = _with_lamps(whole, material, flags)
			_add_item(library, "%s_far" % made["item"], _far_of(whole, made["far"] as float, material, flags))
			continue
		_save((_with_lamps(whole, material, flags) if made.has("keeps_lamps") else whole).get_mesh(), made["mesh"] as String)
		if made.has("pieces"):
			_save_pieces(made["pieces"] as Dictionary)
		if made.has("shadow"):
			_save(_shadow_of(arrays, casts), made["shadow"] as String)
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
		# They have no bones, so they can take half as much.
		var mesh: ArrayMesh = _with_details(arrays, material, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES, {}, true).get_mesh()
		var middle: Array = piece["middle"]
		var id: int = library.get_item_count()
		library.create_item(id)
		library.set_item_name(id, piece["name"] as String)
		library.set_item_mesh(id, mesh)
		library.set_item_mesh_transform(id, Transform3D(Basis.IDENTITY, Vector3(middle[0] as float, middle[1] as float, middle[2] as float)))
		var left: float = mesh.surface_get_array_index_len(0) / 3.0
		total += int(left)
		print("  %s: %d triangles, %s" % [piece["name"], left, mesh.get_aabb().size])
	print("%s: %d triangles" % [(made["mesh"] as String).get_file(), total])
	var error: Error = ResourceSaver.save(library, made["mesh"] as String, ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error("Could not save %s: %s" % [made["mesh"], error_string(error)])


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


## With the levels of detail that are given, by the error of each, and after them those of the engine that are simpler.
## is_cut: its triangles are already fewer than those that its normals are for.
func _with_details(arrays: Array, material: Material, flags: int, levels: Dictionary[float, PackedInt32Array] = {}, is_cut: bool = false) -> ImporterMesh:
	var first: ImporterMesh = ImporterMesh.new()
	first.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, material, "", flags)
	first.generate_lods(25.0, 60.0, [])
	var simpler: Dictionary[float, PackedInt32Array] = levels.duplicate()
	var least: float = INF
	var error: float = 0.0
	for given: float in levels:
		least = minf(least, levels[given].size() * 0.9)
		error = maxf(error, given)
	for lod: int in first.get_surface_lod_count(0):
		if first.get_surface_lod_size(0, lod) > error and first.get_surface_lod_indices(0, lod).size() < least:
			simpler[first.get_surface_lod_size(0, lod)] = first.get_surface_lod_indices(0, lod)
	var normals: PackedVector3Array = (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
	var tangents: PackedFloat32Array = (arrays[Mesh.ARRAY_TANGENT] as PackedFloat32Array).duplicate()
	var chosen: PackedInt32Array = PackedInt32Array(range(normals.size()))
	var more: Dictionary[int, PackedInt32Array] = {}
	var whole: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if is_cut:
		whole = _faced(arrays, whole, chosen, normals, tangents, more)
	var lods: Dictionary = {}
	for each: float in simpler:
		lods[each] = _faced(arrays, simpler[each], chosen, normals, tangents, more)
	var all: Array = _points(arrays, chosen)
	all[Mesh.ARRAY_NORMAL] = normals
	all[Mesh.ARRAY_TANGENT] = tangents
	all[Mesh.ARRAY_INDEX] = whole
	var result: ImporterMesh = ImporterMesh.new()
	result.add_surface(Mesh.PRIMITIVE_TRIANGLES, all, [], lods, material, "", flags)
	return result


## The triangles of a level of detail, with the normals that they need. The engine leaves them those of the points that are left:
## once a round edge is gone, each of its sides would bend towards the other one, and a box would look like a cushion.
## What has to change goes to more points, at the end: chosen is which one each of them was, and more which ones there are of each.
func _faced(arrays: Array, indices: PackedInt32Array, chosen: PackedInt32Array, normals: PackedVector3Array, tangents: PackedFloat32Array,
		more: Dictionary[int, PackedInt32Array]) -> PackedInt32Array:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	# Each corner, one after the other: what it counts for its point, which is how large its triangle is and how much of a turn it takes.
	var worth: PackedVector3Array = []
	var around: Dictionary[Vector3, PackedInt32Array] = {}
	for i: int in indices.size():
		var at: Vector3 = points[indices[i]]
		var next: Vector3 = points[indices[_turned(i, 1)]] - at
		var last: Vector3 = points[indices[_turned(i, 2)]] - at
		worth.append(last.cross(next) * next.angle_to(last))
		var those: PackedInt32Array = around.get_or_add(at, PackedInt32Array())
		those.append(i)
		around[at] = those
	var total: PackedVector3Array = []
	total.resize(indices.size())
	for at: Vector3 in around:
		for group: PackedInt32Array in _groups(around[at], indices, points, worth):
			var sum: Vector3 = Vector3.ZERO
			for corner: int in group:
				sum += worth[corner]
			for corner: int in group:
				total[corner] = sum.normalized()
	var result: PackedInt32Array = indices.duplicate()
	for i: int in indices.size():
		var index: int = indices[i]
		if total[i] == Vector3.ZERO or total[i].dot(normals[index]) > cos(deg_to_rad(KEPT)):
			continue
		var found: int = -1
		for other: int in more.get_or_add(index, PackedInt32Array()) as PackedInt32Array:
			if total[i].dot(normals[other]) > cos(deg_to_rad(KEPT)):
				found = other
		if found < 0:
			found = chosen.size()
			var those: PackedInt32Array = more[index]
			those.append(found)
			more[index] = those
			chosen.append(index)
			normals.append(total[i])
			# Along the textures of this triangle: that of the point may be across its new normal.
			var first: int = indices[i - i % 3]
			var second: int = indices[i - i % 3 + 1]
			var third: int = indices[i - i % 3 + 2]
			var side: Vector2 = uv[second] - uv[first]
			var other_side: Vector2 = uv[third] - uv[first]
			var way: Vector3 = (points[second] - points[first]) * other_side.y - (points[third] - points[first]) * side.y
			way = (way * signf(side.cross(other_side))).slide(total[i]).normalized()
			if way == Vector3.ZERO:
				way = total[i].cross(Vector3.UP if absf(total[i].y) < 0.9 else Vector3.RIGHT).normalized()
			tangents.append_array([way.x, way.y, way.z, tangents[index * 4 + 3]])
		result[i] = found
	return result


## Another corner of its triangle.
func _turned(corner: int, by: int) -> int:
	return corner - corner % 3 + (corner % 3 + by) % 3


## Those corners, that are at the same place, in groups: two triangles that share an edge go together if it turns less than CREASE.
func _groups(corners: PackedInt32Array, indices: PackedInt32Array, points: PackedVector3Array, worth: PackedVector3Array) -> Array[PackedInt32Array]:
	var left: PackedInt32Array = corners.duplicate()
	var groups: Array[PackedInt32Array] = []
	while not left.is_empty():
		var group: PackedInt32Array = [left[left.size() - 1]]
		left.remove_at(left.size() - 1)
		var k: int = 0
		while k < group.size():
			var next: Vector3 = points[indices[_turned(group[k], 1)]]
			var last: Vector3 = points[indices[_turned(group[k], 2)]]
			for i: int in range(left.size() - 1, -1, -1):
				var shares: bool = points[indices[_turned(left[i], 1)]] == last or points[indices[_turned(left[i], 2)]] == next
				if shares and worth[group[k]].normalized().dot(worth[left[i]].normalized()) > cos(deg_to_rad(CREASE)):
					group.append(left[i])
					left.remove_at(i)
			k += 1
		groups.append(group)
	return groups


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


## Only where each point is, and what holds it.
func _shadow_of(arrays: Array, casts: PackedInt32Array) -> ArrayMesh:
	var bones: Variant = arrays[Mesh.ARRAY_BONES]
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in casts:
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

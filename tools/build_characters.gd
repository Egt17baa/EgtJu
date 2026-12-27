extends SceneTree
## The half of tools/build_characters.py that needs the engine: it simplifies what that one models, and saves it as
## meshes with levels of detail. Not to be run by hand:
##   godot --headless --path . -s res://tools/build_characters.gd -- --step=simplify|save|core|pieces|own_pieces|tear:NAME --work=DIR

const OUT: String = "res://assets/vortice/characters/"
## Only for tools/build_enemies.gd: it is not in the game.
const PIECES: String = "res://tools/assetlib/sentinel_pieces"
const CORE_OUT: String = "res://assets/godot_tps_demo/characters/"
const PLAYER: PackedScene = preload("res://assets/godot_tps_demo/player.glb")
const ROBOT: PackedScene = preload("res://assets/godot_tps_demo/red_robot.glb")
const SKELETONS: Dictionary[String, PackedScene] = {"vega": PLAYER, "sentinel": ROBOT}
## Of the triangles, what is left in what only casts the shadow.
const SHADOW_DETAIL: float = 0.12
## The same, of those that have their small detail in textures: only what is large is in it.
const SKIN_SHADOW_DETAIL: float = 0.22
## Of the lights, the first order that is not of a weapon: see UV2 in machine.gdshaderinc.
const LAST_LAMP: float = 1.25
## A dark point of the texture that all the debris of robots is drawn with: see BLACK in tools/build_enemies.gd.
const BLACK: Vector2 = Vector2(0.7715, 0.6055)

var _work: String = ""


func _initialize() -> void:
	var step: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--work="):
			_work = arg.trim_prefix("--work=")
		elif arg.begins_with("--step="):
			step = arg.trim_prefix("--step=")
	match step:
		"simplify":
			_simplify()
		"save":
			_save_machines()
		"core":
			_save_core()
		"pieces":
			_save_pieces()
		"own_pieces":
			_save_own_pieces()
	if step.begins_with("tear:"):
		_save_pieces("%s%s_pieces" % [OUT, step.trim_prefix("tear:")], step.trim_prefix("tear:") + "_")
	quit()


func _read(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(_work.path_join(path)))


## Each part, down to the triangles that it needs to be as far from the original as it says.
func _simplify() -> void:
	for part: Dictionary in _read("parts.json") as Array:
		var file: FileAccess = FileAccess.open(_work.path_join(part["file"] as String), FileAccess.READ)
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = file.get_buffer((part["points"] as int) * 12).to_vector3_array()
		arrays[Mesh.ARRAY_INDEX] = file.get_buffer((part["triangles"] as int) * 12).to_int32_array()
		var tool: SurfaceTool = SurfaceTool.new()
		tool.create_from_arrays(arrays)
		var few: PackedInt32Array = tool.generate_lod(part["error"] as float, 3)
		FileAccess.open(_work.path_join("%s.few" % part["file"]), FileAccess.WRITE).store_buffer(few.to_byte_array())


func _save_machines() -> void:
	for machine: Dictionary in _read("machines.json") as Array:
		var file: FileAccess = FileAccess.open(_work.path_join(machine["file"] as String), FileAccess.READ)
		var count: int = machine["points"]
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = file.get_buffer(count * 12).to_vector3_array()
		arrays[Mesh.ARRAY_NORMAL] = file.get_buffer(count * 12).to_vector3_array()
		if machine["has_skin"]:
			arrays[Mesh.ARRAY_TANGENT] = file.get_buffer(count * 16).to_float32_array()
		else:
			arrays[Mesh.ARRAY_COLOR] = file.get_buffer(count * 16).to_color_array()
		arrays[Mesh.ARRAY_TEX_UV] = file.get_buffer(count * 8).to_vector2_array()
		arrays[Mesh.ARRAY_TEX_UV2] = file.get_buffer(count * 8).to_vector2_array()
		arrays[Mesh.ARRAY_CUSTOM0] = file.get_buffer(count * 8)
		var bones: PackedInt32Array = file.get_buffer(count * 4).to_int32_array()
		arrays[Mesh.ARRAY_INDEX] = file.get_buffer((machine["triangles"] as int) * 12).to_int32_array()
		if machine["bones"]:
			_rig(arrays, bones, machine["bones"] as Array, machine["skeleton"] as String)
		var material: Material = load(machine["material"] as String)
		var flags: int = Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		var whole: ImporterMesh = _with_details(arrays, material, flags)
		var title: String = machine["name"]
		_save((_with_lamps(whole, arrays, material, flags) if machine["keeps_lamps"] else whole).get_mesh(), OUT + title)
		if machine["shadow"]:
			var detail: float = SHADOW_DETAIL
			if machine["has_skin"]:
				detail = SKIN_SHADOW_DETAIL
				arrays[Mesh.ARRAY_INDEX] = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).slice(0, (machine["casting"] as int) * 3)
				whole = _with_details(arrays, material, flags)
			_save(_shadow_of(whole, arrays, detail), "%s%s_shadow" % [OUT, title])


## What a robot breaks into, each one around its own middle. Those of the sentinel are only for tools/build_enemies.gd, which
## puts them with the others; the rest are as Wreckage wants them, and the names of theirs start with that.
func _save_pieces(path: String = PIECES, start: String = "") -> void:
	var library: MeshLibrary = MeshLibrary.new()
	for piece: Dictionary in _read("pieces.json") as Array:
		var file: FileAccess = FileAccess.open(_work.path_join(piece["file"] as String), FileAccess.READ)
		var count: int = piece["points"]
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = file.get_buffer(count * 12).to_vector3_array()
		arrays[Mesh.ARRAY_NORMAL] = file.get_buffer(count * 12).to_vector3_array()
		arrays[Mesh.ARRAY_COLOR] = file.get_buffer(count * 16).to_color_array()
		arrays[Mesh.ARRAY_INDEX] = file.get_buffer((piece["triangles"] as int) * 12).to_int32_array()
		var mesh: ArrayMesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var middle: Array = piece["middle"]
		var id: int = library.get_item_count()
		library.create_item(id)
		library.set_item_name(id, start + (piece["name"] as String))
		library.set_item_mesh(id, mesh if start.is_empty() else _darkened(arrays))
		library.set_item_mesh_transform(id, Transform3D(Basis.IDENTITY, Vector3(middle[0] as float, middle[1] as float, middle[2] as float)))
		print("%s: %d triangles" % [piece["name"], piece["triangles"]])
	_save(library, path)


## A mesh that all the debris of robots can be drawn with: every point of it, in the same dark spot of their texture.
func _darkened(arrays: Array) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
		tool.set_color((arrays[Mesh.ARRAY_COLOR] as PackedColorArray)[i])
		tool.set_uv(BLACK)
		tool.set_normal((arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)[i])
		tool.add_vertex((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)[i])
	tool.index()
	tool.generate_tangents()
	return tool.commit()


## What a machine with textures breaks into, each one around its own middle: Wreckage takes them as they are.
func _save_own_pieces() -> void:
	var list: Dictionary = _read("own_pieces.json")
	var material: Material = load(list["material"] as String)
	var library: MeshLibrary = MeshLibrary.new()
	var total: int = 0
	for piece: Dictionary in list["pieces"] as Array:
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
		@warning_ignore("integer_division")
		var left: int = mesh.surface_get_array_index_len(0) / 3
		total += left
		print("%s: %d triangles, %s" % [piece["name"], left, mesh.get_aabb().size])
	print("%s: %d triangles in its pieces" % [list["name"], total])
	_save(library, OUT + (list["name"] as String) + "_pieces")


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


func _rig(arrays: Array, bones: PackedInt32Array, names: Array, skeleton: String) -> void:
	var binds: Array[StringName] = _binds(skeleton)
	var indices: PackedInt32Array = []
	var weights: PackedFloat32Array = []
	for bone: int in bones:
		indices.append_array([binds.find(StringName(names[bone] as String)), 0, 0, 0])
		weights.append_array([1.0, 0.0, 0.0, 0.0])
	arrays[Mesh.ARRAY_BONES] = indices
	arrays[Mesh.ARRAY_WEIGHTS] = weights


## The names of what a mesh of that skeleton can hang from, in order: its bones, as those of the
## models were bound to them where they rest, but not those of the player, that have a skin.
func _binds(skeleton: String) -> Array[StringName]:
	var names: Array[StringName] = []
	if skeleton == "vega":
		var skin: Skin = _skin_of_player()
		for i: int in skin.get_bind_count():
			names.append(skin.get_bind_name(i))
	elif skeleton == "guardian":
		# The game makes it by itself, and its scripts do not compile without the game: see BONES in guardian.py.
		for machine: Dictionary in (_read("machines.json") as Array).filter(func(one: Dictionary) -> bool: return one["skeleton"] == skeleton):
			names.assign(machine["binds"] as Array)
	else:
		var robot: Node = SKELETONS[skeleton].instantiate()
		var bones: Skeleton3D = robot.find_children("*", "Skeleton3D", true, false)[0]
		for i: int in bones.get_bone_count():
			names.append(bones.get_bone_name(i))
		robot.free()
	return names


## One for all of its parts, which came with one each.
func _skin_of_player() -> Skin:
	var robot: Node = PLAYER.instantiate()
	var bones: Skeleton3D = robot.find_children("*", "Skeleton3D", true, false)[0]
	var skin: Skin = Skin.new()
	var known: Dictionary[StringName, bool] = {}
	for part: MeshInstance3D in robot.find_children("*", "MeshInstance3D", true, false) as Array[Node]:
		for i: int in part.skin.get_bind_count():
			var title: StringName = _bind_name(part.skin, i, bones)
			if not known.has(title):
				known[title] = true
				skin.add_named_bind(title, part.skin.get_bind_pose(i))
	robot.free()
	return skin


func _bind_name(skin: Skin, i: int, bones: Skeleton3D) -> StringName:
	var title: StringName = skin.get_bind_name(i)
	return bones.get_bone_name(skin.get_bind_bone(i)) if title.is_empty() else title


func _with_details(arrays: Array, material: Material, flags: int) -> ImporterMesh:
	var importer: ImporterMesh = ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, material, "", flags)
	importer.generate_lods(25.0, 60.0, [])
	return importer


## The same, but none of its levels loses its lights, that are what tells from afar what it is and what it is about to do: as
## they are small, they are the first that the engine takes away. The last level only keeps those that are not of its weapon.
func _with_lamps(whole: ImporterMesh, arrays: Array, material: Material, flags: int) -> ImporterMesh:
	var glow: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var lods: Dictionary = {}
	var count: int = whole.get_surface_lod_count(0)
	for lod: int in count:
		var least: float = LAST_LAMP if lod == count - 1 and lod > 0 else 0.0
		var kept: PackedInt32Array = []
		for source: PackedInt32Array in [whole.get_surface_lod_indices(0, lod), arrays[Mesh.ARRAY_INDEX]] as Array[PackedInt32Array]:
			var is_whole: bool = source.size() == (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
			for i: int in range(0, source.size(), 3):
				var lamp: Vector2 = glow[source[i]]
				if is_whole == (lamp.x > 0.01 and lamp.y >= least):
					kept.append_array(source.slice(i, i + 3))
		lods[whole.get_surface_lod_size(0, lod)] = kept
	var importer: ImporterMesh = ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods, material, "", flags)
	return importer


## Much simpler, without anything that a shadow does not need.
func _shadow_of(whole: ImporterMesh, arrays: Array, detail: float) -> ArrayMesh:
	var most: float = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() * detail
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


## What VEGA-7 keeps of the robot of the demo, in a single mesh.
func _save_core() -> void:
	var kept: Array = _read("kept.json")
	var skin: Skin = _skin_of_player()
	var binds: Dictionary[StringName, int] = {}
	for i: int in skin.get_bind_count():
		binds[skin.get_bind_name(i)] = i
	var robot: Node = PLAYER.instantiate()
	var skeleton: Skeleton3D = robot.find_children("*", "Skeleton3D", true, false)[0]
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var material: Material
	for part: MeshInstance3D in robot.find_children("*", "MeshInstance3D", true, false) as Array[Node]:
		material = part.mesh.surface_get_material(0)
		_copy_kept(tool, part, kept, binds, skeleton)
	robot.free()
	tool.index()
	tool.generate_tangents()
	var arrays: Array = tool.commit_to_arrays()
	var whole: ImporterMesh = _with_details(arrays, material, 0)
	_save(whole.get_mesh(), CORE_OUT + "vega_core")
	_save(skin, CORE_OUT + "vega_skin")


func _copy_kept(tool: SurfaceTool, part: MeshInstance3D, kept: Array, binds: Dictionary[StringName, int], skeleton: Skeleton3D) -> void:
	var arrays: Array = part.mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	@warning_ignore("integer_division")
	var each: int = bones.size() / points.size()
	var names: Array[StringName] = []
	for i: int in part.skin.get_bind_count():
		names.append(_bind_name(part.skin, i, skeleton))
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for corner: int in indices.size():
		var first: int = indices[corner - corner % 3] * each
		var strongest: int = first
		for slot: int in range(first, first + each):
			if weights[slot] > weights[strongest]:
				strongest = slot
		if names[bones[strongest]] not in kept:
			continue
		var i: int = indices[corner]
		var held: PackedInt32Array = []
		var strength: PackedFloat32Array = []
		for slot: int in range(i * each, i * each + 4):
			held.append(binds[names[bones[slot]]])
			strength.append(weights[slot])
		tool.set_bones(held)
		tool.set_weights(strength)
		tool.set_uv((arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array)[i])
		tool.set_normal((arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)[i])
		tool.add_vertex(points[i])


func _save(resource: Resource, path: String) -> void:
	var error: Error = ResourceSaver.save(resource, path + ".res", ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error("Could not save %s: %s" % [path, error_string(error)])
	if resource is ArrayMesh:
		var mesh: ArrayMesh = resource as ArrayMesh
		print("%s: %d triangles, %s" % [path.get_file(), mesh.surface_get_array_index_len(0) / 3.0, mesh.get_aabb()])

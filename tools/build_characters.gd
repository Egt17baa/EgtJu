extends SceneTree
## The half of tools/build_characters.py that needs the engine: it simplifies what that one models, and saves it as
## meshes with levels of detail. Not to be run by hand:
##   godot --headless --path . -s res://tools/build_characters.gd -- --step=simplify|save|player_skin --work=DIR

const OUT: String = "res://assets/vortice/characters/"
## The skin that everything that VEGA-7 wears hangs from, that tools/blender uses: with --step=player_skin.
const PLAYER_SKIN: String = "res://assets/godot_tps_demo/characters/vega_skin"
const PLAYER: PackedScene = preload("res://assets/godot_tps_demo/player.glb")
const ROBOT: PackedScene = preload("res://assets/godot_tps_demo/red_robot.glb")
const SKELETONS: Dictionary[String, PackedScene] = {"sentinel": ROBOT}
## Of the triangles, what is left in what only casts the shadow.
const SHADOW_DETAIL: float = 0.12
## The same, of those that have their small detail in textures: only what is large is in it.
const SKIN_SHADOW_DETAIL: float = 0.22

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
		"player_skin":
			_save(_skin_of_player(), PLAYER_SKIN)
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
		_save(whole.get_mesh(), OUT + title)
		if machine["shadow"]:
			var detail: float = SHADOW_DETAIL
			if machine["has_skin"]:
				detail = SKIN_SHADOW_DETAIL
				arrays[Mesh.ARRAY_INDEX] = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).slice(0, (machine["casting"] as int) * 3)
				whole = _with_details(arrays, material, flags)
			_save(_shadow_of(whole, arrays, detail), "%s%s_shadow" % [OUT, title])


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
## models were bound to them where they rest.
func _binds(skeleton: String) -> Array[StringName]:
	var names: Array[StringName] = []
	var robot: Node = SKELETONS[skeleton].instantiate()
	var bones: Skeleton3D = robot.find_children("*", "Skeleton3D", true, false)[0]
	for i: int in bones.get_bone_count():
		names.append(bones.get_bone_name(i))
	robot.free()
	return names


## Of VEGA-7: one for all of its parts, which came with one each.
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


func _save(resource: Resource, path: String) -> void:
	var error: Error = ResourceSaver.save(resource, path + ".res", ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error("Could not save %s: %s" % [path, error_string(error)])
	if resource is ArrayMesh:
		var mesh: ArrayMesh = resource as ArrayMesh
		print("%s: %d triangles, %s" % [path.get_file(), mesh.surface_get_array_index_len(0) / 3.0, mesh.get_aabb()])

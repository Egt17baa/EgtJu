extends SceneTree
## Takes out of the robot of the demo the skin that everything that VEGA-7 wears hangs from, which save.gd uses:
##   godot --headless --path . -s res://tools/blender/player_skin.gd

const PLAYER_SKIN: String = "res://assets/godot_tps_demo/characters/vega_skin.res"
const PLAYER: PackedScene = preload("res://assets/godot_tps_demo/player.glb")


func _initialize() -> void:
	var error: Error = ResourceSaver.save(_skin_of_player(), PLAYER_SKIN, ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error("Could not save %s: %s" % [PLAYER_SKIN, error_string(error)])
	quit()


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

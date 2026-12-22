class_name TriangleCount
extends RefCounted
## Development aid: how many triangles are really drawn. When a mesh has levels of
## detail, as the imported ones do, the engine counts its MultiMesh as one instance,
## however many there are, so RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME says much less than
## what the phone draws. Without them, it does count them all. Measured in Godot 4.8.


## Of the last frame, seen from the current camera: what the engine says plus the
## instances that it leaves out of every MultiMesh in view. Their detail is taken as
## whole, as it is for a MultiMesh that surrounds the camera, so it can only be too high.
## The engine counts one instance even when none is visible, which is why an empty one
## subtracts. It needs a real renderer, and to be called right after
## RenderingServer.frame_post_draw.
static func in_frame(root: Node) -> int:
	var total: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var camera: Camera3D = root.get_viewport().get_camera_3d()
	var has_shadows: bool = root.get_tree().root.find_children("*", "DirectionalLight3D", true, false).any(
			func(light: DirectionalLight3D) -> bool: return light.is_visible_in_tree() and light.shadow_enabled)
	for node: Node in _drawn(root):
		var group: MultiMeshInstance3D = node as MultiMeshInstance3D
		if group == null or not _is_in_view(group, camera):
			continue
		var passes: int = 1
		match group.cast_shadow:
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED:
				passes = 2 if has_shadows else 1
			GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				passes = 1 if has_shadows else 0
		total += (instances(group.multimesh) - 1) * _of_detailed(group.multimesh.mesh) * passes
	return total


## Of everything visible under a node, whole, once and wherever the camera is. It works
## without a renderer, so it is the one for tests.
static func whole(root: Node) -> int:
	var total: int = 0
	for node: Node in _drawn(root):
		if node is MultiMeshInstance3D:
			var group: MultiMesh = (node as MultiMeshInstance3D).multimesh
			total += instances(group) * of_mesh(group.mesh)
		elif node is MeshInstance3D:
			total += of_mesh((node as MeshInstance3D).mesh)
	return total


static func instances(group: MultiMesh) -> int:
	if group == null:
		return 0
	return group.instance_count if group.visible_instance_count < 0 else group.visible_instance_count


static func of_mesh(mesh: Mesh) -> int:
	var total: int = 0
	if mesh == null:
		return 0
	for surface: int in mesh.get_surface_count():
		total += _of_surface(mesh, surface)
	return total


## Only the surfaces with levels of detail.
static func _of_detailed(mesh: Mesh) -> int:
	var total: int = 0
	for surface: int in mesh.get_surface_count():
		var data: Dictionary = RenderingServer.mesh_get_surface(mesh.get_rid(), surface)
		if not (data.get("lods", []) as Array).is_empty():
			total += _of_surface(mesh, surface)
	return total


static func _of_surface(mesh: Mesh, surface: int) -> int:
	var arrays: Array = mesh.surface_get_arrays(surface)
	var points: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	if arrays[Mesh.ARRAY_INDEX] != null:
		points = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
	@warning_ignore("integer_division")
	return points / 3


static func _drawn(root: Node) -> Array[Node]:
	# Also the nodes that the scripts add.
	var found: Array[Node] = root.find_children("*", "GeometryInstance3D", true, false)
	if root is GeometryInstance3D:
		found.append(root)
	return found.filter(func(node: Node) -> bool: return (node as Node3D).is_visible_in_tree())


static func _is_in_view(node: GeometryInstance3D, camera: Camera3D) -> bool:
	var bounds: AABB = node.global_transform * (node.custom_aabb if node.custom_aabb.has_volume() else node.get_aabb())
	for plane: Plane in camera.get_frustum():
		if plane.is_point_over(bounds.get_support(-plane.normal)):
			return false
	return true

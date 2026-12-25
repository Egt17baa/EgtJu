extends SceneTree
## Builds the meshes of the enemies in assets/godot_tps_demo/enemies/ out of the red robot
## of the Godot TPS demo. It cuts the robot into the parts that its bones move, and puts
## them together again: as they were but in a single surface (walker, for the miniboss), as something that
## flies (drone), as something much bigger (guardian), and one by one (pieces, for when a
## robot breaks, with those of the sentinel). Run it again when the robot, the sentinel or the parts below change:
##   godot --headless --path . -s res://tools/build_enemies.gd

const ROBOT: PackedScene = preload("res://assets/godot_tps_demo/red_robot.glb")
const OUT: String = "res://assets/godot_tps_demo/enemies/"
## Points of the texture of the robot: one that glows like its eyes, and one that is black.
const GLOWING: Vector2 = Vector2(0.4746, 0.4551)
const BLACK: Vector2 = Vector2(0.7715, 0.6055)
## What the red, green and blue of each vertex mean to enemy.gdshader.
const PLAIN: Color = Color(0, 0, 0)
const PLATE: Color = Color(0, 1, 0)
const CORE: Color = Color(1, 0, 0)
const LOOSE: Color = Color(0, 0, 1)
## Triangles of a piece that flies off, from those of the part.
const PIECE_DETAIL: float = 0.22
const LEFT_OR_RIGHT: Array[float] = [1.0, -1.0]


## Triangles without indices, and which bone moves each vertex.
class Part:
	var points: PackedVector3Array = []
	var normals: PackedVector3Array = []
	var uvs: PackedVector2Array = []
	var bones: PackedInt32Array = []
	var weights: PackedFloat32Array = []

	func center() -> Vector3:
		var box: AABB = AABB(points[0], Vector3.ZERO)
		for point: Vector3 in points:
			box = box.expand(point)
		return box.get_center()


var _parts: Dictionary[StringName, Part] = {}
## Of the parts banded since the last mesh was saved.
var _all_area: float = 0.0
var _accent_area: float = 0.0
var _skeleton: Skeleton3D
var _material: Material = load("res://assets/godot_tps_demo/materials/enemy.tres")


func _initialize() -> void:
	var robot: Node3D = ROBOT.instantiate()
	_cut(robot)
	_build_walker()
	_build_escort()
	_build_hunter()
	_build_sniper()
	_build_drone()
	_build_guardian()
	_build_pieces()
	robot.free()
	quit()


static func _part_of(bone: String) -> StringName:
	var side: String = "l" if bone.begins_with("L") and not bone.ends_with(".001") else "r"
	if bone.begins_with("Cannon"):
		return &"cannon"
	if bone.contains("Shield"):
		return StringName("shield_" + side)
	if bone.to_upper().contains("LEG") or bone.contains("Foot"):
		return StringName("leg_" + side)
	if bone == "FuelTank":
		return &"tank"
	if bone.to_lower().contains("eye"):
		return &"eyes"
	if bone.substr(1, 1) == "-":
		return StringName("arm_" + side)
	return &"body"


func _cut(robot: Node3D) -> void:
	_skeleton = robot.find_children("*", "Skeleton3D", true, false)[0]
	for node: Node in robot.find_children("*", "MeshInstance3D", true, false):
		var model: MeshInstance3D = node as MeshInstance3D
		for surface: int in model.mesh.get_surface_count():
			_cut_surface(model, surface)


func _cut_surface(model: MeshInstance3D, surface: int) -> void:
	var arrays: Array = model.mesh.surface_get_arrays(surface)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var binds: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	@warning_ignore("integer_division")
	var each: int = binds.size() / points.size()
	# The inside of the head has a surface of its own, all black.
	var is_black: bool = surface > 0
	for corner: int in indices.size():
		var first: int = indices[corner - corner % 3]
		var name: StringName = _part_of(_skeleton.get_bone_name(_strongest(model.skin, binds, weights, first * each, each)))
		if not _parts.has(name):
			_parts[name] = Part.new()
		var part: Part = _parts[name]
		var i: int = indices[corner]
		part.points.append(points[i])
		part.normals.append(normals[i])
		part.uvs.append(BLACK if is_black else uvs[i])
		for slot: int in 4:
			part.bones.append(_bone(model.skin, binds[i * each + slot]))
			part.weights.append(weights[i * each + slot])


func _strongest(skin: Skin, binds: PackedInt32Array, weights: PackedFloat32Array, from: int, each: int) -> int:
	var best: int = from
	for i: int in range(from, from + each):
		if weights[i] > weights[best]:
			best = i
	return _bone(skin, binds[best])


func _bone(skin: Skin, bind: int) -> int:
	var title: StringName = skin.get_bind_name(bind)
	return skin.get_bind_bone(bind) if title.is_empty() else _skeleton.find_bone(title)


## The robot as it is, but it takes one draw call and not five.
func _build_walker() -> void:
	var tool: SurfaceTool = _start()
	for part: Part in _parts.values():
		for i: int in part.points.size():
			tool.set_bones(part.bones.slice(i * 4, i * 4 + 4))
			tool.set_weights(part.weights.slice(i * 4, i * 4 + 4))
			_add_vertex(tool, part, i, Transform3D.IDENTITY, PLAIN)
	_save_robot(tool, "walker", 1.0, 0.1)


## The one that guards: the robot with its shields much larger, and a ring of light on a
## mast over its head, which tells it from afar.
func _build_escort() -> void:
	var tool: SurfaceTool = _start()
	var body: int = _skeleton.find_bone("Body")
	for name: StringName in _parts:
		var part: Part = _parts[name]
		var grow: float = 1.5 if name == &"shield_l" or name == &"shield_r" else 1.0
		var middle: Vector3 = part.center()
		var at: Transform3D = Transform3D(Basis.from_scale(Vector3.ONE * grow),
				middle * (1.0 - grow) + Vector3(signf(middle.x) * (grow - 1.0) * 0.5, 0.0, 0.0))
		var box: AABB = _box(name)
		var band: Callable = _band(&"escort", name)
		for first: int in range(0, part.points.size(), 3):
			var mark: Color = _mark_of(part, first, box, band)
			for i: int in range(first, first + 3):
				tool.set_bones(part.bones.slice(i * 4, i * 4 + 4))
				tool.set_weights(part.weights.slice(i * 4, i * 4 + 4))
				_add_vertex(tool, part, i, at, mark)
	tool.set_bones([body, 0, 0, 0])
	tool.set_weights([1.0, 0.0, 0.0, 0.0])
	var head: AABB = _box(&"body")
	var height: float = head.end.y
	var back: float = head.get_center().z
	var mast: CylinderMesh = CylinderMesh.new()
	mast.top_radius = 0.07
	mast.bottom_radius = 0.1
	mast.height = 1.7
	mast.radial_segments = 8
	mast.rings = 0
	_add_mesh(tool, mast, Transform3D(Basis.IDENTITY, Vector3(0, height + 0.75, back)), BLACK, PLAIN)
	# Upright, to be seen as a ring from the front.
	_add_torus(tool, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, height + 2.0, back)), 0.5, 0.82, GLOWING, PLAIN)
	_save_robot(tool, "escort", 1.0, 0.1)


## Low and wide, with its cannon ahead as a ram, its shields as blades along the floor and
## its legs thrown back. It looks to -Z, and the floor is Hunter.CENTER under its origin.
func _build_hunter() -> void:
	var tool: SurfaceTool = _start()
	var turned: Basis = Basis(Vector3.UP, PI)
	var head: Transform3D = Transform3D(Basis(Vector3.RIGHT, -0.2) * turned * 0.46, Vector3(0, -0.02, -0.2))
	_add_banded(tool, &"body", head, _band(&"hunter", &"body"))
	_add_eyes(tool, head, 1.5)
	_add_banded(tool, &"cannon", Transform3D(turned * Basis(Vector3.BACK, PI) * 0.5, Vector3(0, -0.33, -0.55)), _band(&"hunter", &"cannon"))
	for side: float in LEFT_OR_RIGHT:
		var swept: Basis = Basis(Vector3.UP, -side * 0.75) * Basis(Vector3.BACK, -side * 0.2)
		var shield: StringName = &"shield_l" if side < 0.0 else &"shield_r"
		_add_banded(tool, shield, Transform3D(swept * _lying(side) * 0.62, Vector3(side * 0.95, -0.2, 0.3)),
				_band(&"hunter", shield))
		var leg: Basis = Basis(Vector3.UP, side * 0.5) * Basis(Vector3.RIGHT, -0.75) * turned * 0.5
		var limb: StringName = &"leg_l" if side < 0.0 else &"leg_r"
		_add_banded(tool, limb, Transform3D(leg, Vector3(side * 0.55, -0.22, 0.75)), _band(&"hunter", limb))
	_save_robot(tool, "hunter", 0.55, 0.1)


## Thin and tall: a small head between two upright fins, and a very long barrel with a ring of
## light at its end. It looks to -Z, and its center is at the origin.
func _build_sniper() -> void:
	var tool: SurfaceTool = _start()
	var turned: Basis = Basis(Vector3.UP, PI)
	var head: Transform3D = Transform3D(turned * 0.38, Vector3.ZERO)
	_add_banded(tool, &"body", head, _band(&"sniper", &"body"))
	_add_eyes(tool, head, 1.4)
	_add_banded(tool, &"cannon", Transform3D(Basis.from_scale(Vector3(0.3, 0.3, 1.25)) * turned * Basis(Vector3.BACK, PI),
			Vector3(0, -0.35, -1.0)), _band(&"sniper", &"cannon"))
	_add_torus(tool, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, -0.35, -1.75)), 0.2, 0.34, GLOWING, PLAIN)
	for side: float in LEFT_OR_RIGHT:
		# One up and one down.
		var upright: Basis = Basis(Vector3.BACK, PI / 2.0) * _lying(side)
		var shield: StringName = &"shield_l" if side < 0.0 else &"shield_r"
		_add_banded(tool, shield, Transform3D(upright * Basis.from_scale(Vector3.ONE * 0.6), Vector3(0, side * 1.15, 0.2)),
				_band(&"sniper", shield))
		_add_banded(tool, &"tank", Transform3D(Basis(Vector3.RIGHT, PI / 2.0) * 0.55, Vector3(side * 0.55, 0.05, 0.25)),
				_band(&"sniper", &"tank"))
	_save_robot(tool, "sniper", 0.55, 0.1)


## Where each special one wears its color: stripes and plates, about a quarter of it.
func _band(kind: StringName, name: StringName) -> Callable:
	var part: String = String(name).trim_suffix("_l").trim_suffix("_r")
	match [kind, StringName(part)]:
		[&"escort", &"shield"]:
			return func(at: Vector3) -> bool: return at.y > 0.62 or (at.y > 0.26 and at.y < 0.38)
		[&"escort", &"body"]:
			return func(at: Vector3) -> bool: return at.y > 0.72
		[&"hunter", &"shield"]:
			return func(at: Vector3) -> bool: return at.y > 0.45 and at.y < 0.85
		[&"hunter", &"body"]:
			return func(at: Vector3) -> bool: return absf(at.x - 0.5) < 0.16 and at.y > 0.4
		[&"hunter", &"leg"]:
			return func(at: Vector3) -> bool: return at.y > 0.6 and at.y < 0.8
		[&"sniper", &"shield"]:
			return func(at: Vector3) -> bool: return at.y > 0.55
		[&"sniper", &"cannon"]:
			return func(at: Vector3) -> bool: return (at.z > 0.2 and at.z < 0.32) or (at.z > 0.55 and at.z < 0.67)
		[&"sniper", &"body"], [&"sniper", &"tank"]:
			return func(at: Vector3) -> bool: return at.y > 0.75
	return func(_at: Vector3) -> bool: return false


func _box(name: StringName) -> AABB:
	var box: AABB = AABB(_parts[name].points[0], Vector3.ZERO)
	for point: Vector3 in _parts[name].points:
		box = box.expand(point)
	return box


## Its head with the shields for wings and the cannon underneath. It looks to -Z, unlike
## the robot, and its center is at the origin.
func _build_drone() -> void:
	var tool: SurfaceTool = _start()
	var turned: Basis = Basis(Vector3.UP, PI)
	_add(tool, &"body", Transform3D(turned * 0.5, Vector3(0, 0.05, 0)))
	_add_eyes(tool, Transform3D(turned * 0.5, Vector3(0, 0.05, 0)), 1.25)
	_add(tool, &"cannon", Transform3D(turned * Basis(Vector3.BACK, PI) * 0.42, Vector3(0, -0.42, -0.1)))
	for side: float in LEFT_OR_RIGHT:
		# Swept back.
		var swept: Basis = Basis(Vector3.UP, -side * 0.3) * Basis(Vector3.BACK, side * 0.16)
		_add(tool, &"shield_l" if side < 0.0 else &"shield_r",
				Transform3D(swept * _lying(side) * 0.58, Vector3(side * 1.05, 0.2, 0.12)), LOOSE if side > 0.0 else PLAIN)
		var engine: Vector3 = Vector3(side * 0.62, -0.02, 0.22)
		_add(tool, &"tank", Transform3D(Basis(Vector3.BACK, PI / 2.0) * 0.72, engine))
		_add_disc(tool, Transform3D(Basis(Vector3.RIGHT, PI), engine + Vector3.DOWN * 0.215), 0.12, GLOWING, PLAIN)
	_save_robot(tool, "drone", 0.5, 0.1)


## A colossus with the parts of the robot, much larger, around a core of light. The plates
## around the core open like a flower. Guardian moves its bones.
func _build_guardian() -> void:
	var tool: SurfaceTool = _start()
	_hold(tool, &"hips")
	_add(tool, &"body", Transform3D(Basis.from_scale(Vector3(1.45, 1.3, 1.35)), Vector3(0, 2.35, -0.7)))
	_hold(tool, &"chest")
	_add(tool, &"body", Transform3D(Basis(Vector3.RIGHT, -0.18) * Basis.from_scale(Vector3(2.0, 1.9, 1.7)), Vector3(0, 4.15, -0.1)))
	_add_torus(tool, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Guardian.CORE), 0.86, 1.22, BLACK, PLAIN)
	_add_torus(tool, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Guardian.CORE + Vector3.BACK * 0.12), 0.84, 0.92, GLOWING, CORE)
	_add_ball(tool, Guardian.CORE + Vector3.FORWARD * 0.1, 0.74, GLOWING, CORE)
	for side: float in LEFT_OR_RIGHT:
		var suffix: String = "_l" if side > 0.0 else "_r"
		# What it loses in its fight has bones of its own.
		_hold(tool, StringName("pack" + suffix))
		for back: float in [0.0, 1.0] as Array[float]:
			_add(tool, &"tank", Transform3D(Basis(Vector3.BACK, PI / 2.0 - side * 0.25) * 2.3,
					Vector3(side * (0.75 + back * 0.9), 5.3 - back * 0.35, -1.6)))
		_hold(tool, StringName("plate" + suffix))
		for back: float in [0.0, 1.0] as Array[float]:
			_add(tool, StringName("shield" + suffix), Transform3D(Basis(Vector3.UP, side * (0.45 * back - 0.12))
					* Basis(Vector3.BACK, side * (0.72 - back * 0.36)) * _lying(side) * (1.7 - back * 0.25),
					Vector3(side * (3.65 + back * 0.1), 5.0 - back * 0.35, 0.45 - back * 1.3)), PLATE)
		_hold(tool, StringName("cannon" + suffix))
		_add(tool, &"cannon", Transform3D(Basis.IDENTITY * 1.35, Vector3(side * 2.05, 5.75, 0.1)))
		_hold(tool, StringName("arm" + suffix))
		_add(tool, StringName("arm" + suffix), Transform3D(Basis(Vector3.RIGHT, -0.42) * 2.75, Vector3(side * 3.05, 2.35, 0.5)))
		_hold(tool, StringName("leg" + suffix))
		_add(tool, StringName("leg" + suffix), Transform3D(Basis.IDENTITY * 2.3, Vector3(side * 1.75, 1.27, -2.4)))
	_hold(tool, &"head")
	_add(tool, &"body", Transform3D(Basis.IDENTITY * 0.72, Vector3(0, 6.1, 0.75)), PLATE)
	_add_eyes(tool, Transform3D(Basis.IDENTITY * 0.72, Vector3(0, 6.1, 0.75)), 1.3)
	for i: int in Guardian.PETALS:
		_hold(tool, StringName("petal_%d" % i))
		var root: Transform3D = Transform3D(Basis.IDENTITY, Guardian.CORE) * Guardian.petal_root(i)
		var size: float = Guardian.PETAL_SCALES[i]
		# Open, with the painted side to the back: only that one is pale.
		_add(tool, &"shield_l", root * Transform3D(Basis(Vector3.UP, PI) * size, Vector3(0, size * 1.04, 0)),
				PLATE, true)
	_save_robot(tool, "guardian", 1.0, 0.13)


## Turns a shield so that it stretches to one side with the painted face up.
func _lying(side: float) -> Basis:
	return Basis(Vector3(0, 0, side), Vector3(side, 0, 0), Vector3.UP)


## Each one with its center at the origin.
func _build_pieces() -> void:
	var pieces: MeshLibrary = MeshLibrary.new()
	for name: StringName in _parts:
		if name == &"eyes":
			continue
		var tool: SurfaceTool = _start()
		_add(tool, name, Transform3D.IDENTITY)
		if name == &"body":
			_add_eyes(tool, Transform3D.IDENTITY, 1.0)
		var id: int = pieces.get_item_count()
		pieces.create_item(id)
		pieces.set_item_name(id, name)
		var piece: ArrayMesh = ArrayMesh.new()
		piece.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _reduce(_arrays(tool), PIECE_DETAIL))
		piece.surface_set_material(0, _material)
		pieces.set_item_mesh(id, piece)
		# Where it was in the robot.
		pieces.set_item_mesh_transform(id, Transform3D(Basis.IDENTITY, _parts[name].center()))
	_add_plate(pieces)
	for kind: StringName in [&"escort", &"hunter", &"sniper"] as Array[StringName]:
		for name: StringName in _parts:
			if name != &"eyes":
				_add_painted_piece(pieces, kind, name)
	_add_sentinel(pieces)
	_save(pieces, "pieces")


## Those of the robot that walks, which tools/build_characters.py makes. Without a texture: their
## blue says what each thing is made of, see enemy.gdshader.
func _add_sentinel(pieces: MeshLibrary) -> void:
	var made: MeshLibrary = load("res://tools/assetlib/sentinel_pieces.res")
	for source: int in made.get_item_list():
		var arrays: Array = made.get_item_mesh(source).surface_get_arrays(0)
		var tool: SurfaceTool = _start()
		for i: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
			tool.set_color((arrays[Mesh.ARRAY_COLOR] as PackedColorArray)[i])
			tool.set_uv(BLACK)
			tool.set_normal((arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)[i])
			tool.add_vertex((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)[i])
		var id: int = pieces.get_item_count()
		pieces.create_item(id)
		pieces.set_item_name(id, "sentinel_%s" % made.get_item_name(source))
		var piece: ArrayMesh = ArrayMesh.new()
		piece.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(tool))
		piece.surface_set_material(0, _material)
		pieces.set_item_mesh(id, piece)
		pieces.set_item_mesh_transform(id, made.get_item_mesh_transform(source))


## The part as that special one wears it.
func _add_painted_piece(pieces: MeshLibrary, kind: StringName, name: StringName) -> void:
	var tool: SurfaceTool = _start()
	_add_banded(tool, name, Transform3D.IDENTITY, _band(kind, name))
	if name == &"body":
		_add_eyes(tool, Transform3D.IDENTITY, 1.0)
	var id: int = pieces.get_item_count()
	pieces.create_item(id)
	pieces.set_item_name(id, "%s_%s" % [kind, name])
	var piece: ArrayMesh = ArrayMesh.new()
	piece.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _reduce(_arrays(tool), PIECE_DETAIL))
	piece.surface_set_material(0, _material)
	pieces.set_item_mesh(id, piece)
	pieces.set_item_mesh_transform(id, Transform3D(Basis.IDENTITY, _parts[name].center()))


## A shield as the guardian wears them: with the pale paint.
func _add_plate(pieces: MeshLibrary) -> void:
	var tool: SurfaceTool = _start()
	_add(tool, &"shield_l", Transform3D.IDENTITY, PLATE)
	var id: int = pieces.get_item_count()
	pieces.create_item(id)
	pieces.set_item_name(id, &"plate")
	var piece: ArrayMesh = ArrayMesh.new()
	piece.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _reduce(_arrays(tool), PIECE_DETAIL))
	piece.surface_set_material(0, _material)
	pieces.set_item_mesh(id, piece)


func _start() -> SurfaceTool:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


## What comes next moves with that bone of the guardian.
func _hold(tool: SurfaceTool, bone: StringName) -> void:
	tool.set_bones([Guardian.bone_index(bone), 0, 0, 0])
	tool.set_weights([1.0, 0.0, 0.0, 0.0])


## A part, by its center. With only_front, the mark is for what looks ahead.
func _add(tool: SurfaceTool, name: StringName, at: Transform3D, mark: Color = PLAIN, only_front: bool = false) -> void:
	var part: Part = _parts[name]
	var placed: Transform3D = at * Transform3D(Basis.IDENTITY, -part.center())
	for i: int in part.points.size():
		_add_vertex(tool, part, i, placed, PLAIN if only_front and part.normals[i].z < 0.3 else mark)


## In the face of a body that is placed there.
func _add_eyes(tool: SurfaceTool, body: Transform3D, size: float) -> void:
	var eyes: Part = _parts[&"eyes"]
	var middle: Vector3 = eyes.center()
	var grown: Transform3D = Transform3D(Basis.from_scale(Vector3(1.0, size, 1.0)), middle - Basis.from_scale(Vector3(1.0, size, 1.0)) * middle)
	for i: int in eyes.points.size():
		_add_vertex(tool, eyes, i, body * Transform3D(Basis.IDENTITY, -_parts[&"body"].center()) * grown, PLAIN)


## The panels of a special one that wear its color: whole triangles of the part, chosen by
## where their middle is in the box of the part, from 0 to 1 along each of its axes.
func _add_banded(tool: SurfaceTool, name: StringName, at: Transform3D, band: Callable) -> void:
	var part: Part = _parts[name]
	var box: AABB = _box(name)
	var placed: Transform3D = at * Transform3D(Basis.IDENTITY, -part.center())
	for i: int in range(0, part.points.size(), 3):
		var mark: Color = _mark_of(part, i, box, band)
		for corner: int in 3:
			_add_vertex(tool, part, i + corner, placed, mark)


func _mark_of(part: Part, first: int, box: AABB, band: Callable) -> Color:
	var middle: Vector3 = (part.points[first] + part.points[first + 1] + part.points[first + 2]) / 3.0
	var at: Vector3 = (middle - box.position) / box.size.max(Vector3.ONE * 0.001)
	var area: float = (part.points[first + 1] - part.points[first]).cross(part.points[first + 2] - part.points[first]).length()
	_all_area += area
	if not band.call(at):
		return PLAIN
	_accent_area += area
	return PLATE


func _add_vertex(tool: SurfaceTool, part: Part, i: int, at: Transform3D, mark: Color) -> void:
	tool.set_color(mark)
	tool.set_uv(part.uvs[i])
	tool.set_normal((at.basis.inverse().transposed() * part.normals[i]).normalized())
	tool.add_vertex(at * part.points[i])


func _add_disc(tool: SurfaceTool, at: Transform3D, radius: float, uv: Vector2, mark: Color) -> void:
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.02
	disc.radial_segments = 14
	disc.rings = 0
	_add_mesh(tool, disc, at, uv, mark)


func _add_torus(tool: SurfaceTool, at: Transform3D, inner: float, outer: float, uv: Vector2, mark: Color) -> void:
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = inner
	ring.outer_radius = outer
	ring.rings = 32
	ring.ring_segments = 8
	_add_mesh(tool, ring, at, uv, mark)


func _add_ball(tool: SurfaceTool, at: Vector3, radius: float, uv: Vector2, mark: Color) -> void:
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = radius
	ball.height = radius * 2.0
	ball.radial_segments = 24
	ball.rings = 12
	_add_mesh(tool, ball, Transform3D(Basis.IDENTITY, at), uv, mark)


## In one color: that of a point of the texture.
func _add_mesh(tool: SurfaceTool, mesh: PrimitiveMesh, at: Transform3D, uv: Vector2, mark: Color) -> void:
	var arrays: Array = mesh.get_mesh_arrays()
	for i: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
		tool.set_color(mark)
		tool.set_uv(uv)
		tool.set_normal((at.basis * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)[i]).normalized())
		tool.add_vertex(at * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)[i])


## A robot, with its versions for the distance, and another mesh that only throws its
## shadow: the shadow pass costs as many triangles as the picture. The details are the
## parts of the triangles to keep.
func _save_robot(tool: SurfaceTool, title: String, detail: float, shadow_detail: float) -> void:
	if _all_area > 0.0:
		print("%s: accent on %.0f %% of its banded parts" % [title, 100.0 * _accent_area / _all_area])
	_all_area = 0.0
	_accent_area = 0.0
	var arrays: Array = _arrays(tool)
	var seen: Array = _reduce(arrays, detail) if detail < 1.0 else arrays
	# Where each vertex is before any bone moves it.
	var places: PackedFloat32Array = []
	for point: Vector3 in seen[Mesh.ARRAY_VERTEX] as PackedVector3Array:
		places.append_array([point.x, point.y, point.z])
	seen[Mesh.ARRAY_CUSTOM0] = places
	_save(_importer(seen, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT).get_mesh(), title)
	var shadow: ArrayMesh = ArrayMesh.new()
	shadow.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _reduce(arrays, shadow_detail))
	_save(shadow, title + "_shadow")


func _arrays(tool: SurfaceTool) -> Array:
	tool.index()
	tool.generate_tangents()
	return tool.commit_to_arrays()


func _importer(arrays: Array, flags: int = 0) -> ImporterMesh:
	var importer: ImporterMesh = ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, _material, "", flags)
	importer.generate_lods(25.0, 60.0, [])
	return importer


## With about that part of its triangles, and without the vertices that are left over.
func _reduce(arrays: Array, detail: float) -> Array:
	var importer: ImporterMesh = _importer(arrays)
	var most: float = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() * detail
	var lod: int = 0
	while lod < importer.get_surface_lod_count(0) - 1 and importer.get_surface_lod_indices(0, lod).size() > most:
		lod += 1
	var tool: SurfaceTool = _start()
	var is_rigged: bool = arrays[Mesh.ARRAY_BONES] != null
	for i: int in importer.get_surface_lod_indices(0, lod):
		if is_rigged:
			tool.set_bones((arrays[Mesh.ARRAY_BONES] as PackedInt32Array).slice(i * 4, i * 4 + 4))
			tool.set_weights((arrays[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array).slice(i * 4, i * 4 + 4))
		tool.set_color((arrays[Mesh.ARRAY_COLOR] as PackedColorArray)[i])
		tool.set_uv((arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array)[i])
		tool.set_normal((arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)[i])
		tool.add_vertex((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)[i])
	return _arrays(tool)


func _save(resource: Resource, title: String) -> void:
	var path: String = "%s%s.res" % [OUT, title]
	var error: Error = ResourceSaver.save(resource, path, ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error("Could not save %s: %s" % [path, error_string(error)])
	if resource is ArrayMesh:
		var mesh: ArrayMesh = resource as ArrayMesh
		print("%s: %d triangles, %s" % [title, mesh.surface_get_array_index_len(0) / 3.0, mesh.get_aabb()])

extends TestCase
## Nobody stumbles over what is not seen: in the low quality, which leaves things out, whatever is solid for the player, or for what they throw,
## has something drawn in it or right beside it. And not only somewhere: all along its height, as much as in the high quality. A lamp post
## without its post has its globe in there all the same.

## What is solid and not seen on purpose, by the name of its body, and why.
const UNSEEN: Dictionary[StringName, String] = {
	&"Limits": "the edge of the place, and the air over what is tall, so that nothing stays up there",
	&"GatheredLimits": "the edge of the part where the story holds them for a while",
	&"Over": "the air over a load, as the limits",
}
## Nor is the lid over a place that is open to the sky, which keeps in what one throws: a solid is that if all of it is as high as the limits.
const LID: float = Level.LIMIT_HEIGHT
## How far from a solid what is drawn can be, and how high each slice of it is.
const BESIDE: float = 0.15
const SLICE: float = 0.5
## Lines that look for something in each slice: the distance between two of them, and the least and the most on a side.
const APART: float = 0.35
const LINES: Vector2i = Vector2i(5, 14)
const FROM_ABOVE: int = 24
const HEIGHTS: PackedFloat32Array = [0.2, 0.5, 0.8]
## Under it is the floor, which is looked at from above.
const GROUND: float = 0.02
const MOST_TOLD: int = 12

var _level: Level
var _boxes: Array[AABB] = []
var _shapes: Array[TriangleMesh] = []
var _ways: Array[Transform3D] = []
var _in_low: Array[bool] = []


func test_the_dock() -> void:
	await _check_place(&"dock")


func test_the_cargo_deck() -> void:
	await _check_place(&"cargo_deck")


func test_the_reactor() -> void:
	await _check_place(&"reactor")


func test_the_hangar() -> void:
	await _check_place(&"hangar")


func test_the_plaza() -> void:
	await _check_place(&"plaza")


func test_the_yard() -> void:
	await _check_place(&"yard")


func test_the_beach() -> void:
	await _check_place(&"beach")


func test_the_outside() -> void:
	await _check_place(&"outside")


func _check_place(title: StringName) -> void:
	_level = Place.create(title)
	tree.root.add_child(_level)
	var unseen: Dictionary[String, bool] = {}
	var count: int = 0
	for is_story: bool in [false, true] as Array[bool]:
		_level.set_story(is_story)
		_read_what_is_drawn()
		await tree.physics_frame
		for node: Node in _level.find_children("*", "CollisionShape3D", true, false):
			var collider: CollisionShape3D = node as CollisionShape3D
			var body: CollisionObject3D = collider.get_parent() as CollisionObject3D
			if body == null or collider.disabled or body.collision_layer & (Level.LAYER_WORLD | Level.LAYER_BARRIER) == 0 or body.name in UNSEEN:
				continue
			if (collider.global_transform * collider.shape.get_debug_mesh().get_aabb()).position.y > LID - 0.1:
				continue
			count += 1
			var lost: String = _unseen_part(collider)
			if not lost.is_empty():
				unseen["%s, %s" % [body.name, lost]] = true
	check(count > 1, "%s: there are solids: %d" % [title, count])
	var told: Array[String] = unseen.keys()
	check(told.is_empty(), "%s: %d solids, like\n    %s" % [title, told.size(), "\n    ".join(told.slice(0, MOST_TOLD))])
	_level.free()


## Empty if all of it is seen in the low quality.
func _unseen_part(collider: CollisionShape3D) -> String:
	var at: Transform3D = collider.global_transform
	var room: AABB = collider.shape.get_debug_mesh().get_aabb()
	var around: AABB = (at * room).grow(BESIDE)
	var near: PackedInt32Array = []
	for i: int in _boxes.size():
		if _boxes[i].intersects(around):
			near.append(i)
	var where: String = "%s by %s" % [around.get_center().snappedf(0.1), room.size.snappedf(0.1)]
	var is_upright: bool = absf(at.basis.y.normalized().y) > 0.9
	var slices: int = clampi(ceili(room.size.y / SLICE), 1, roundi(Level.HIGHEST_TAKEN / SLICE)) if is_upright else 1
	var high: float = room.size.y / slices if slices < roundi(Level.HIGHEST_TAKEN / SLICE) else SLICE
	var is_seen: bool = false
	var lost: PackedStringArray = []
	for i: int in slices:
		var slice: AABB = AABB(room.position + Vector3.UP * i * high, Vector3(room.size.x, high, room.size.z))
		if (at * slice.get_center()).y < GROUND:
			continue
		if _is_drawn(at, slice, near, true):
			is_seen = true
		elif _is_drawn(at, slice, near, false):
			lost.append("%.1f" % (at * slice.get_center()).y)
	if not lost.is_empty():
		return "%s: lost at the heights %s" % [where, ", ".join(lost)]
	return "" if is_seen or _is_drawn_from_above(at, room, near) else "%s: nothing" % where


func _is_drawn(at: Transform3D, slice: AABB, near: PackedInt32Array, is_low: bool) -> bool:
	for axis: int in [Vector3.AXIS_X, Vector3.AXIS_Z] as Array[int]:
		var across: int = Vector3.AXIS_Z if axis == Vector3.AXIS_X else Vector3.AXIS_X
		var lines: int = clampi(ceili(slice.size[across] / APART), LINES.x, LINES.y)
		for height: float in HEIGHTS:
			for i: int in lines:
				var from: Vector3 = slice.position
				from.y += slice.size.y * height
				from[across] += slice.size[across] * (i + 0.5) / lines
				from[axis] -= BESIDE
				var to: Vector3 = from
				to[axis] += slice.size[axis] + BESIDE * 2.0
				if _meets(at * from, at * to, near, is_low):
					return true
	return false


func _is_drawn_from_above(at: Transform3D, room: AABB, near: PackedInt32Array) -> bool:
	for i: int in FROM_ABOVE * FROM_ABOVE:
		var from: Vector3 = room.position + Vector3(room.size.x * (i % FROM_ABOVE + 0.5) / FROM_ABOVE, room.size.y + BESIDE,
				room.size.z * (floorf(float(i) / FROM_ABOVE) + 0.5) / FROM_ABOVE)
		if _meets(at * from, at * (from + Vector3.DOWN * (room.size.y + BESIDE * 2.0)), near, true):
			return true
	return false


func _meets(from: Vector3, to: Vector3, near: PackedInt32Array, is_low: bool) -> bool:
	for i: int in near:
		if (_in_low[i] or not is_low) and _boxes[i].intersects_segment(from, to) \
				and not _shapes[i].intersect_segment(_ways[i] * from, _ways[i] * to).is_empty():
			return true
	return false


func _read_what_is_drawn() -> void:
	_boxes.clear()
	_shapes.clear()
	_ways.clear()
	_in_low.clear()
	var drawn: Array[MeshInstance3D] = []
	_level.apply_quality(SettingsData.Quality.LOW)
	for node: Node in _level.find_children("*", "MeshInstance3D", true, false):
		var item: MeshInstance3D = node as MeshInstance3D
		if item.mesh != null:
			drawn.append(item)
			_in_low.append(item.is_visible_in_tree())
	_level.apply_quality(SettingsData.Quality.HIGH)
	for i: int in drawn.size():
		var shape: TriangleMesh = drawn[i].mesh.generate_triangle_mesh() if drawn[i].is_visible_in_tree() or _in_low[i] else null
		# What is out of sight meets nothing.
		_boxes.append(drawn[i].global_transform * drawn[i].get_aabb() if shape != null else AABB(Vector3.DOWN * 9999.0, Vector3.ZERO))
		_shapes.append(shape)
		_ways.append(drawn[i].global_transform.affine_inverse())

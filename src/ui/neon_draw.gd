class_name NeonDraw
extends RefCounted
## Tubes of light for the interface: a thin bright line with a soft halo, which are only a
## few triangles, without textures nor effects that read the screen.

## Across the halo: how far from the line, and how much of its light is left there.
const STEPS: PackedFloat32Array = [-1.0, -0.36, 0.0, 0.36, 1.0]
const LIGHT: PackedFloat32Array = [0.0, 0.3, 1.0, 0.3, 0.0]
## A corner sharper than this does not reach further.
const LEAST_MITRE: float = 0.45


## The halo of a line. reach: from the line to where nothing is left.
static func halo(item: RID, path: PackedVector2Array, color: Color, reach: float, is_closed: bool = false) -> void:
	var count: int = path.size()
	if count < 2 or color.a <= 0.0:
		return
	var points: PackedVector2Array = []
	var colors: PackedColorArray = []
	if not is_closed:
		_add_row(points, colors, path[0] - path[0].direction_to(path[1]) * reach, Vector2.ZERO, Color(color, 0.0))
	for i: int in count:
		var here: Vector2 = path[i]
		var before: Vector2 = path[i - 1] if i > 0 or is_closed else here
		var after: Vector2 = path[(i + 1) % count] if i < count - 1 or is_closed else here
		var side: Vector2 = (before.direction_to(here).orthogonal() + here.direction_to(after).orthogonal()).normalized()
		var straight: Vector2 = (here.direction_to(after) if after != here else before.direction_to(here)).orthogonal()
		_add_row(points, colors, here, side * reach / maxf(side.dot(straight), LEAST_MITRE), color)
	if is_closed:
		_add_row(points, colors, points[2], points[4] - points[2], color)
	else:
		_add_row(points, colors, path[-1] + path[-2].direction_to(path[-1]) * reach, Vector2.ZERO, Color(color, 0.0))
	var indices: PackedInt32Array = []
	var width: int = STEPS.size()
	for start: int in range(0, points.size() - width, width):
		for i: int in range(start, start + width - 1):
			indices.append_array([i, i + 1, i + width, i + 1, i + width + 1, i + width])
	RenderingServer.canvas_item_add_triangle_array(item, indices, points, colors)


## The whole tube: the halo in its color, and the line, almost white.
static func tube(item: RID, path: PackedVector2Array, color: Color, width: float = 2.0, reach: float = 12.0,
		is_closed: bool = false) -> void:
	halo(item, path, Color(color, color.a * 0.5), reach, is_closed)
	line(item, path, Color(color.lerp(Color.WHITE, 0.45), color.a), width, is_closed)


static func line(item: RID, path: PackedVector2Array, color: Color, width: float, is_closed: bool = false) -> void:
	var points: PackedVector2Array = path
	if is_closed:
		points = path.duplicate()
		points.append_array([path[0], path[1]])
	RenderingServer.canvas_item_add_polyline(item, points, [color], width, true)


## Filled from one color, at the top of the rect, to another one at its bottom.
static func fill(item: RID, shape: PackedVector2Array, rect: Rect2, top: Color, bottom: Color) -> void:
	var colors: PackedColorArray = []
	for point: Vector2 in shape:
		colors.append(top.lerp(bottom, clampf((point.y - rect.position.y) / maxf(rect.size.y, 1.0), 0.0, 1.0)))
	RenderingServer.canvas_item_add_polygon(item, shape, colors)


static func circle(center: Vector2, radius: float, count: int = 40) -> PackedVector2Array:
	return arc(center, radius, 0.0, TAU * (count - 1) / count, count)


static func arc(center: Vector2, radius: float, from: float, to: float, count: int = 24) -> PackedVector2Array:
	var points: PackedVector2Array = []
	for i: int in count:
		points.append(center + Vector2.from_angle(lerpf(from, to, float(i) / (count - 1))) * radius)
	return points


## A rect without two opposite corners, clockwise from the end of the first cut.
static func cut_rect(rect: Rect2, cut: float) -> PackedVector2Array:
	var end: Vector2 = rect.end
	var at: Vector2 = rect.position
	return [Vector2(at.x + cut, at.y), Vector2(end.x, at.y), Vector2(end.x, end.y - cut),
			Vector2(end.x - cut, end.y), Vector2(at.x, end.y), Vector2(at.x, at.y + cut)]


static func _add_row(points: PackedVector2Array, colors: PackedColorArray, at: Vector2, side: Vector2, color: Color) -> void:
	for i: int in STEPS.size():
		points.append(at + side * STEPS[i])
		colors.append(Color(color, color.a * LIGHT[i]))

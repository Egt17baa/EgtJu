class_name NeonPlate
extends StyleBox
## The piece that every panel and button is made of: tinted glass in a thin metal frame, with
## two opposite corners cut off and a tube of light set into some of its edges.

## Which edges have the light.
enum Seam { NONE, LEFT, BOTTOM, ALL }

## The light of the frame, from above.
const FRAME_TOP: Color = Color(0.78, 0.88, 1.0)
const FRAME_BOTTOM: Color = Color(0.3, 0.38, 0.56)
## Where the reflection of the glass ends, at each side.
const SHEEN_ENDS: Vector2 = Vector2(0.5, 0.36)

var top: Color
var bottom: Color
var accent: Color
var seam: Seam = Seam.NONE
var cut: float = 16.0
var frame: float = 0.55
var sheen: float = 0.09
var seam_width: float = 2.5
var halo: float = 14.0
## The glass can be left out, to draw only the light around something.
var is_filled: bool = true
## How much further out than what it belongs to.
var grown: float = 0.0


func _init(glass_top: Color = Color.TRANSPARENT, glass_bottom: Color = Color.TRANSPARENT,
		light: Color = Color.WHITE, edges: Seam = Seam.NONE) -> void:
	top = glass_top
	bottom = glass_bottom
	accent = light
	seam = edges
	content_margin_left = 20
	content_margin_right = 20
	content_margin_top = 10
	content_margin_bottom = 10


func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow(grown + halo)


func _draw(item: RID, rect: Rect2) -> void:
	rect = rect.grow(grown)
	var corner: float = minf(cut, minf(rect.size.x, rect.size.y) / 2.0)
	var shape: PackedVector2Array = NeonDraw.cut_rect(rect, corner)
	if is_filled:
		NeonDraw.fill(item, shape, rect, top, bottom)
		_draw_sheen(item, rect, corner)
		_draw_frame(item, rect.grow(-1.0), corner)
	match seam:
		Seam.LEFT:
			var x: float = rect.position.x + 1.0
			_light(item, [Vector2(x + corner * 0.7, rect.position.y + corner * 0.3 + 1.0), Vector2(x, rect.position.y + corner + 1.0),
					Vector2(x, rect.end.y - 5.0)])
		Seam.BOTTOM:
			var y: float = rect.end.y - 1.0
			_light(item, [Vector2(rect.end.x - 1.0, y - corner - 10.0), Vector2(rect.end.x - 1.0, y - corner),
					Vector2(rect.end.x - corner - 1.0, y), Vector2(rect.position.x + rect.size.x * 0.42, y)])
		Seam.ALL:
			_light(item, NeonDraw.cut_rect(rect.grow(-1.0), corner), true)


func _light(item: RID, path: PackedVector2Array, is_closed: bool = false) -> void:
	NeonDraw.tube(item, path, accent, seam_width, halo, is_closed)


## The upper part of the glass reflects the lights of the room.
func _draw_sheen(item: RID, rect: Rect2, corner: float) -> void:
	if sheen <= 0.0:
		return
	var at: Vector2 = rect.position
	var strong: Color = Color(1, 1, 1, sheen)
	var weak: Color = Color(1, 1, 1, sheen * 0.25)
	RenderingServer.canvas_item_add_polygon(item, [Vector2(at.x + corner, at.y), Vector2(rect.end.x, at.y),
			Vector2(rect.end.x, at.y + rect.size.y * SHEEN_ENDS.y), Vector2(at.x, at.y + rect.size.y * SHEEN_ENDS.x),
			Vector2(at.x, at.y + corner)], [strong, strong, weak, weak, strong])


func _draw_frame(item: RID, rect: Rect2, corner: float) -> void:
	if frame <= 0.0:
		return
	var shape: PackedVector2Array = NeonDraw.cut_rect(rect, corner)
	shape.append_array([shape[0], shape[1]])
	var colors: PackedColorArray = []
	for point: Vector2 in shape:
		var down: float = (point.y - rect.position.y) / maxf(rect.size.y, 1.0)
		colors.append(Color(FRAME_TOP.lerp(FRAME_BOTTOM, down), frame))
	RenderingServer.canvas_item_add_polyline(item, shape, colors, 1.5, true)

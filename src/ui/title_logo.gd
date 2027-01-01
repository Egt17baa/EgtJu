class_name TitleLogo
extends Control
## The name of the game: letters of steel with a light set into them, and the vortex, alive,
## in the place of the O.

const LETTERS: Texture2D = preload("res://assets/vortice/ui/title.svg")
const HOLE: Shader = preload("res://src/ui/hole.gdshader")
## In the drawing of the letters: its size, where the hole goes and the radius of its dark part.
const DRAWING: Vector2 = Vector2(600.0, 168.0)
const HOLE_AT: Vector2 = Vector2(162.0, 98.0)
const HOLE_RADIUS: float = 40.0
## Half the side of the square of the hole, in radii: the same as in its shader.
const EXTENT: float = 3.1
const SPIN_SPEED: float = 1.0
const REDUCED_SPIN_SPEED: float = 0.4

var _material: ShaderMaterial = ShaderMaterial.new()
var _hole: ColorRect = ColorRect.new()
var _spin: float = 0.0


func _init(width: float = DRAWING.x) -> void:
	custom_minimum_size = Vector2(width, width * DRAWING.y / DRAWING.x)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material.shader = HOLE
	_hole.material = _material
	_hole.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hole)
	resized.connect(_place_hole)


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_spin += delta * (REDUCED_SPIN_SPEED if Settings.data.reduce_flashes or Settings.data.comfort else SPIN_SPEED)
		_material.set_shader_parameter(&"spin", _spin)


func _draw() -> void:
	draw_texture_rect(LETTERS, Rect2(Vector2.ZERO, DRAWING * _scale()), false)


func _scale() -> float:
	return minf(size.x / DRAWING.x, size.y / DRAWING.y)


func _place_hole() -> void:
	var half: Vector2 = Vector2.ONE * HOLE_RADIUS * EXTENT * _scale()
	_hole.position = HOLE_AT * _scale() - half
	_hole.size = half * 2.0
	queue_redraw()

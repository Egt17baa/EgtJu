class_name TouchControls
extends Control
## Draws the controls of a TouchInput and keeps them inside the safe area.

const IDLE_COLOR: Color = Color(0.75, 0.9, 1.0)
const ABSORB_COLOR: Color = NeonTheme.VIOLET
const LAUNCH_COLOR: Color = NeonTheme.CYAN
## Of the buttons as they come. It changes with them, down to what can be read.
const FONT_SIZE: float = 24.0
const LEAST_FONT_SIZE: int = 21
## Turning the phone around swaps the notch side without resizing anything,
## so the safe area is checked every so often.
const AREA_CHECK_SECONDS: float = 0.5

var input: TouchInput

var _area_check: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	resized.connect(_update_area)
	_update_area()


func _process(delta: float) -> void:
	_area_check += delta
	if _area_check >= AREA_CHECK_SECONDS:
		_area_check = 0.0
		_update_area()
	queue_redraw()


## Converts the safe area from screen pixels to canvas units. If the system
## reports something unusable, the whole canvas is safe.
static func to_canvas(safe: Rect2i, window: Rect2i, canvas: Vector2) -> Rect2:
	var visible_part: Rect2 = Rect2(safe.intersection(window))
	if not visible_part.has_area():
		return Rect2(Vector2.ZERO, canvas)
	var ratio: Vector2 = canvas / Vector2(window.size)
	return Rect2((visible_part.position - Vector2(window.position)) * ratio, visible_part.size * ratio)


func _update_area() -> void:
	var canvas: Vector2 = get_viewport_rect().size
	var window: Rect2i = Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size())
	input.set_area(canvas, to_canvas(DisplayServer.get_display_safe_area(), window, canvas))


func _draw() -> void:
	if input.is_held(TouchInput.Role.MOVE):
		var origin: Vector2 = input.joystick_origin
		var knob: Vector2 = origin + input.joystick_offset * TouchInput.JOYSTICK_RADIUS
		draw_circle(origin, TouchInput.JOYSTICK_RADIUS, Color(NeonTheme.INK, 0.4))
		draw_arc(origin, TouchInput.JOYSTICK_RADIUS, 0.0, TAU, 64, Color(IDLE_COLOR, 0.75), 4.0, true)
		draw_circle(knob, 41.0, Color(NeonTheme.INK, 0.6))
		draw_circle(knob, 38.0, Color(IDLE_COLOR, 0.8))
	if input.is_one_handed:
		return
	_draw_button(input.absorb_center, input.absorb_radius, "ABSORBER", ABSORB_COLOR,
			input.is_held(TouchInput.Role.ABSORB))
	_draw_button(input.launch_center, input.launch_radius, "LANZAR", LAUNCH_COLOR,
			input.is_held(TouchInput.Role.LAUNCH))


func _draw_button(center: Vector2, radius: float, text: String, color: Color, held: bool) -> void:
	draw_circle(center, radius, Color(NeonTheme.INK, 0.62))
	draw_circle(center, radius, Color(color, 0.45 if held else 0.12))
	draw_arc(center, radius - 2.0, 0.0, TAU, 64, Color(color, 1.0 if held else 0.75), 4.0, true)
	var font: Font = NeonTheme.button_font()
	var font_size: int = maxi(roundi(FONT_SIZE * input.launch_radius / TouchInput.LAUNCH_RADIUS), LEAST_FONT_SIZE)
	var baseline: Vector2 = center + Vector2(-radius, font_size * 0.35)
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, font_size, Color.WHITE)

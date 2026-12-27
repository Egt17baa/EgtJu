class_name TouchControls
extends Control
## Draws the controls of a TouchInput and keeps them inside the safe area.

const IDLE_COLOR: Color = Color(0.75, 0.9, 1.0)
const ABSORB_COLOR: Color = NeonTheme.VIOLET
const LAUNCH_COLOR: Color = NeonTheme.CYAN
## Of the buttons as they come. It changes with them, down to what can be read.
const FONT_SIZE: float = 24.0
const LEAST_FONT_SIZE: int = 19
## Turning the phone around swaps the notch side without resizing anything,
## so the safe area is checked every so often.
const AREA_CHECK_SECONDS: float = 0.5
## Where the ring is in its texture, from the middle to the edge: the rest is its halo.
const RING_AT: float = 0.84

static var _ring: GradientTexture2D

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


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		queue_redraw()


func _draw() -> void:
	if input.is_held(TouchInput.Role.MOVE):
		var origin: Vector2 = input.joystick_origin
		var knob: Vector2 = origin + input.joystick_offset * TouchInput.JOYSTICK_RADIUS
		draw_circle(origin, TouchInput.JOYSTICK_RADIUS, Color(NeonTheme.INK, 0.36))
		_draw_ring(origin, TouchInput.JOYSTICK_RADIUS, IDLE_COLOR, 0.8)
		draw_circle(knob, 41.0, Color(NeonTheme.INK, 0.6))
		draw_circle(knob, 38.0, Color(IDLE_COLOR, 0.85), true, -1.0, true)
	if input.is_one_handed:
		return
	_draw_button(input.absorb_center, input.absorb_radius, "hud.absorb", ABSORB_COLOR,
			input.is_held(TouchInput.Role.ABSORB))
	_draw_button(input.launch_center, input.launch_radius, "hud.launch", LAUNCH_COLOR,
			input.is_held(TouchInput.Role.LAUNCH))


## A lens with a ring of light at its edge, and over the word, a sign of what it does.
func _draw_button(center: Vector2, radius: float, text: String, color: Color, held: bool) -> void:
	draw_circle(center, radius, Color(NeonTheme.INK, 0.56), true, -1.0, true)
	if held:
		draw_circle(center, radius, Color(color, 0.4))
	_draw_ring(center, radius, color, 1.0 if held else 0.85)
	var font: Font = NeonTheme.button_font()
	var font_size: int = maxi(roundi(FONT_SIZE * input.launch_radius / TouchInput.LAUNCH_RADIUS), LEAST_FONT_SIZE)
	var baseline: Vector2 = center + Vector2(-radius, radius * 0.3 + font_size * 0.35)
	draw_string(font, baseline, Texts.of(text), HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, font_size, Color.WHITE)
	var at: Vector2 = center - Vector2(0.0, radius * 0.24)
	var light: Color = color.lerp(Color.WHITE, 0.6 if held else 0.35)
	if text == "hud.launch":
		_draw_launch_sign(at, radius * 0.3, light)
	else:
		_draw_absorb_sign(at, radius * 0.3, light)


func _draw_ring(center: Vector2, radius: float, color: Color, strength: float) -> void:
	var half: Vector2 = Vector2.ONE * radius / RING_AT
	draw_texture_rect(_ring_texture(), Rect2(center - half, half * 2.0), false, Color(color, strength))


## Up and away.
func _draw_launch_sign(at: Vector2, reach: float, color: Color) -> void:
	for i: int in 2:
		var y: float = at.y + reach * (0.75 * i - 0.75)
		draw_polyline([Vector2(at.x - reach * 0.85, y + reach * 0.75), Vector2(at.x, y), Vector2(at.x + reach * 0.85, y + reach * 0.75)],
				Color(color, 1.0 - 0.45 * i), 4.0, true)


## Two arms that turn into the hole.
func _draw_absorb_sign(at: Vector2, reach: float, color: Color) -> void:
	draw_circle(at, reach * 0.34, color, true, -1.0, true)
	for i: int in 2:
		var arm: PackedVector2Array = []
		for step: int in 12:
			var along: float = step / 11.0
			arm.append(at + Vector2.from_angle(PI * i + along * 3.6) * reach * lerpf(1.15, 0.55, along))
		draw_polyline(arm, color, 3.5, true)


## A ring with a halo, for any color.
static func _ring_texture() -> GradientTexture2D:
	if _ring == null:
		var gradient: Gradient = Gradient.new()
		gradient.offsets = [0.0, RING_AT * 0.62, RING_AT * 0.93, RING_AT * 0.965, RING_AT, RING_AT * 1.035, 1.0]
		var colors: PackedColorArray = []
		for light: float in [0.0, 0.05, 0.38, 1.0, 1.0, 0.36, 0.0] as Array[float]:
			colors.append(Color(1.0, 1.0, 1.0, light))
		gradient.colors = colors
		_ring = GradientTexture2D.new()
		_ring.gradient = gradient
		_ring.width = 256
		_ring.height = 256
		_ring.fill = GradientTexture2D.FILL_RADIAL
		_ring.fill_from = Vector2(0.5, 0.5)
		_ring.fill_to = Vector2(1.0, 0.5)
	return _ring

class_name NeonTheme
extends RefCounted
## Colors, fonts and styles that every screen shares.

const CYAN: Color = Color(0.2, 0.95, 1.0)
const VIOLET: Color = Color(0.75, 0.45, 1.0)
const TEXT: Color = Color(0.93, 0.97, 1.0)
const DIM_TEXT: Color = Color(0.7, 0.78, 0.92)
const GOLD: Color = Color(1.0, 0.88, 0.35)
## The vortex about to burst, and low health.
const ALERT: Color = Color(1.0, 0.12, 0.22)
## The same as the enemy shots.
const DANGER: Color = Color(1.0, 0.36, 0.08)
const INK: Color = Color(0.03, 0.02, 0.08)

static var _theme: Theme


static func get_theme() -> Theme:
	if _theme == null:
		_theme = _build()
	return _theme


static func label(text: String, font_size: int, color: Color = TEXT) -> Label:
	var made: Label = Label.new()
	made.text = text
	made.add_theme_font_size_override(&"font_size", font_size)
	made.add_theme_color_override(&"font_color", color)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


static func _build() -> Theme:
	var font: FontVariation = FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = 0.7
	font.spacing_glyph = 1
	var theme: Theme = Theme.new()
	theme.default_font = font
	# The outline keeps the texts readable over any background.
	theme.set_color(&"font_outline_color", &"Label", Color(INK, 0.85))
	theme.set_constant(&"outline_size", &"Label", 10)

	theme.set_font_size(&"font_size", &"Button", 32)
	for state: StringName in [&"font_color", &"font_hover_color", &"font_focus_color",
			&"font_pressed_color", &"font_hover_pressed_color", &"font_disabled_color"] as Array[StringName]:
		theme.set_color(state, &"Button", TEXT)
	# Disabled looks normal: menus only disable their buttons for an instant.
	theme.set_stylebox(&"normal", &"Button", _box(Color(0.08, 0.06, 0.18, 0.92), Color(CYAN, 0.45), 2))
	theme.set_stylebox(&"disabled", &"Button", _box(Color(0.08, 0.06, 0.18, 0.92), Color(CYAN, 0.45), 2))
	theme.set_stylebox(&"hover", &"Button", _box(Color(0.1, 0.17, 0.3, 0.95), CYAN, 2))
	theme.set_stylebox(&"pressed", &"Button", _box(Color(0.1, 0.45, 0.55, 0.95), CYAN, 3))
	# Drawn on top of the others.
	var focus: StyleBoxFlat = _box(Color.TRANSPARENT, CYAN, 4)
	focus.draw_center = false
	focus.shadow_color = Color(CYAN, 0.28)
	focus.shadow_size = 12
	theme.set_stylebox(&"focus", &"Button", focus)

	var rail: StyleBoxFlat = _box(Color(0.08, 0.06, 0.18, 0.92), Color(CYAN, 0.45), 2)
	rail.set_content_margin_all(8)
	theme.set_stylebox(&"slider", &"HSlider", rail)
	var filled: StyleBoxFlat = _box(Color(CYAN, 0.7), Color(CYAN, 0.0), 2)
	filled.set_content_margin_all(8)
	theme.set_stylebox(&"grabber_area", &"HSlider", filled)
	theme.set_stylebox(&"grabber_area_highlight", &"HSlider", filled)
	theme.set_icon(&"grabber", &"HSlider", _knob(TEXT))
	theme.set_icon(&"grabber_highlight", &"HSlider", _knob(CYAN))
	theme.set_stylebox(&"focus", &"HSlider", focus)
	return theme


static func _knob(color: Color) -> GradientTexture2D:
	var gradient: Gradient = Gradient.new()
	gradient.offsets = [0.0, 0.86, 1.0]
	gradient.colors = [color, color, Color(color, 0.0)]
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 44
	texture.height = 44
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


static func _box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(14)
	box.set_content_margin_all(12)
	return box

class_name NeonTheme
extends RefCounted
## Colors, fonts and styles that every screen shares.
##
## The canvas is 720 units high, and a phone held sideways some 420 dp: 1 dp is about
## 1.7 units. So a finger needs 84 units (48 dp), and a text to be read, 24 or more.

const CYAN: Color = Color(0.42, 0.88, 1.0)
const MINT: Color = Color(0.5, 1.0, 0.74)
const VIOLET: Color = Color(0.75, 0.55, 1.0)
const AMBER: Color = Color(1.0, 0.8, 0.42)
const TEXT: Color = Color(0.93, 0.97, 1.0)
const DIM_TEXT: Color = Color(0.66, 0.75, 0.86)
const GOLD: Color = Color(1.0, 0.88, 0.45)
## The vortex about to burst, and low health.
const ALERT: Color = Color(1.0, 0.2, 0.3)
## The same as the enemy shots.
const DANGER: Color = Color(1.0, 0.36, 0.08)
const INK: Color = Color(0.012, 0.024, 0.045)
const PANEL: Color = Color(0.025, 0.05, 0.085, 0.88)

const TOUCH_SIZE: float = 84.0
## Cut off two opposite corners of every panel.
const CUT: int = 16

## With fingers and no keys. Main knows.
static var is_touch: bool = false

static var _theme: Theme
static var _text_font: Font
static var _title_font: Font
static var _button_font: Font
static var _mono_font: Font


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


## Wide capitals, for titles and for the small texts that name something.
static func title(text: String, font_size: int, color: Color = TEXT) -> Label:
	var made: Label = label(text.to_upper(), font_size, color)
	made.add_theme_font_override(&"font", title_font())
	return made


static func title_font() -> Font:
	get_theme()
	return _title_font


static func button_font() -> Font:
	get_theme()
	return _button_font


## Who speaks is told by the color and by the font: ECO in violet, the recordings in
## amber, and the robots in cold white, with a machine's letters; each VEGA has a color of
## its own. The voice that speaks to VEGA-4 has to be taken for ECO.
static func speaker_color(speaker: StringName) -> Color:
	match speaker:
		&"eco", &"voice":
			return VIOLET
		&"log", &"ibarra":
			return AMBER
		&"vega":
			return CYAN
		&"vega_4":
			return MINT
	return Color(0.86, 0.93, 1.0)


static func speaker_font(speaker: StringName) -> Font:
	get_theme()
	return _mono_font if speaker in [&"log", &"sentinel", &"guardian", &"vega", &"vega_4"] else _text_font


## A finger does not need to see which button a key would press.
static func hides_focus() -> bool:
	return is_touch


static func panel(accent: Color = CYAN, fill: Color = PANEL) -> StyleBoxFlat:
	return _box(fill, Color(accent, 0.38), 2)


## With a thick edge on the left.
static func tab(accent: Color, fill: Color = PANEL) -> StyleBoxFlat:
	var box: StyleBoxFlat = _box(fill, accent, 0)
	box.border_width_left = 5
	box.corner_radius_top_left = 0
	return box


static func _build() -> Theme:
	var font: FontVariation = FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = 0.35
	_text_font = font
	var wide: FontVariation = FontVariation.new()
	wide.base_font = ThemeDB.fallback_font
	wide.variation_embolden = 0.9
	wide.spacing_glyph = 3
	# Narrower letters, further apart.
	wide.variation_transform = Transform2D(Vector2(0.9, 0.0), Vector2(0.0, 1.0), Vector2.ZERO)
	_title_font = wide
	var heavy: FontVariation = FontVariation.new()
	heavy.base_font = ThemeDB.fallback_font
	heavy.variation_embolden = 0.75
	heavy.spacing_glyph = 1
	_button_font = heavy
	var mono: SystemFont = SystemFont.new()
	mono.font_names = ["monospace", "Consolas", "Courier New"]
	mono.fallbacks = [ThemeDB.fallback_font]
	_mono_font = mono

	var theme: Theme = Theme.new()
	theme.default_font = font
	# The shadow keeps the texts readable over any background.
	theme.set_color(&"font_outline_color", &"Label", Color(INK, 0.85))
	theme.set_constant(&"outline_size", &"Label", 8)

	theme.set_font_size(&"font_size", &"Button", 28)
	theme.set_font(&"font", &"Button", heavy)
	theme.set_color(&"icon_normal_color", &"Button", TEXT)
	_add_button(theme, &"Button", TEXT, Color(0.05, 0.095, 0.15, 0.9), Color(CYAN, 0.34),
			Color(0.08, 0.17, 0.25, 0.95), Color(0.13, 0.36, 0.46, 0.96))
	# The one that most people want.
	theme.set_type_variation(&"PrimaryButton", &"Button")
	_add_button(theme, &"PrimaryButton", INK, Color(CYAN, 0.94), Color(CYAN, 0.0),
			Color(0.66, 0.95, 1.0), Color(1, 1, 1))
	theme.set_type_variation(&"QuietButton", &"Button")
	theme.set_font_size(&"font_size", &"QuietButton", 24)
	_add_button(theme, &"QuietButton", TEXT, Color(INK, 0.7), Color(TEXT, 0.2),
			Color(0.08, 0.17, 0.25, 0.8), Color(0.13, 0.36, 0.46, 0.96))

	var rail: StyleBoxFlat = StyleBoxFlat.new()
	rail.bg_color = Color(CYAN, 0.18)
	rail.set_content_margin_all(4)
	rail.set_corner_radius_all(4)
	theme.set_stylebox(&"slider", &"HSlider", rail)
	var filled: StyleBoxFlat = rail.duplicate()
	filled.bg_color = CYAN
	theme.set_stylebox(&"grabber_area", &"HSlider", filled)
	theme.set_stylebox(&"grabber_area_highlight", &"HSlider", filled)
	theme.set_icon(&"grabber", &"HSlider", _knob(TEXT))
	theme.set_icon(&"grabber_highlight", &"HSlider", _knob(Color.WHITE))
	theme.set_stylebox(&"focus", &"HSlider", _focus())
	theme.set_stylebox(&"panel", &"PanelContainer", panel())
	var bar: StyleBoxFlat = rail.duplicate()
	theme.set_stylebox(&"scroll", &"VScrollBar", bar)
	for state: StringName in [&"grabber", &"grabber_highlight", &"grabber_pressed"] as Array[StringName]:
		theme.set_stylebox(state, &"VScrollBar", filled)
	return theme


static func _add_button(theme: Theme, kind: StringName, ink: Color, fill: Color, border: Color,
		hovered: Color, pressed: Color) -> void:
	for state: StringName in [&"font_color", &"font_hover_color", &"font_focus_color",
			&"font_pressed_color", &"font_hover_pressed_color", &"font_disabled_color"] as Array[StringName]:
		theme.set_color(state, kind, ink)
	# Disabled looks normal: menus only disable their buttons for an instant.
	theme.set_stylebox(&"normal", kind, _box(fill, border, 2))
	theme.set_stylebox(&"disabled", kind, _box(fill, border, 2))
	theme.set_stylebox(&"hover", kind, _box(hovered, Color(CYAN, 0.8), 2))
	theme.set_stylebox(&"pressed", kind, _box(pressed, CYAN, 2))
	theme.set_stylebox(&"focus", kind, _focus())


## Drawn on top of the others, and a bit outside.
static func _focus() -> StyleBoxFlat:
	var focus: StyleBoxFlat = _box(Color.TRANSPARENT, Color.WHITE, 3)
	focus.draw_center = false
	focus.set_expand_margin_all(5)
	return focus


static func _knob(color: Color) -> GradientTexture2D:
	var gradient: Gradient = Gradient.new()
	gradient.offsets = [0.0, 0.88, 1.0]
	gradient.colors = [color, color, Color(color, 0.0)]
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 36
	texture.height = 36
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


static func _box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	# A corner with a single step is a straight cut.
	box.corner_detail = 1
	box.corner_radius_top_left = CUT
	box.corner_radius_bottom_right = CUT
	box.content_margin_left = 20
	box.content_margin_right = 20
	box.content_margin_top = 10
	box.content_margin_bottom = 10
	return box

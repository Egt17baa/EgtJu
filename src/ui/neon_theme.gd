class_name NeonTheme
extends RefCounted
## Colors, fonts and styles that every screen shares.
##
## The canvas is 720 units high, and a phone held sideways some 420 dp: 1 dp is about
## 1.7 units. So a finger needs 84 units (48 dp), and a text to be read, 24 or more.

const CYAN: Color = Color(0.32, 0.88, 1.0)
const MINT: Color = Color(0.45, 1.0, 0.72)
const VIOLET: Color = Color(0.75, 0.55, 1.0)
## The other end of the light of the vortex, from violet.
const MAGENTA: Color = Color(1.0, 0.45, 0.9)
const AMBER: Color = Color(1.0, 0.8, 0.42)
const TEXT: Color = Color(0.93, 0.97, 1.0)
const DIM_TEXT: Color = Color(0.72, 0.8, 0.92)
const GOLD: Color = Color(1.0, 0.88, 0.45)
## The vortex about to burst, and low health.
const ALERT: Color = Color(1.0, 0.2, 0.3)
## The same as the enemy shots.
const DANGER: Color = Color(1.0, 0.36, 0.08)
const INK: Color = Color(0.012, 0.024, 0.045)
const PANEL: Color = Color(0.035, 0.06, 0.135, 0.9)
## How much of the light above the upper edge of the glass takes.
const GLASS_LIGHT: float = 0.13
const GLASS_TINT: Color = Color(0.45, 0.65, 1.0)

const MEDIUM: Font = preload("res://assets/chakra_petch/ChakraPetch-Medium.ttf")
const SEMIBOLD: Font = preload("res://assets/chakra_petch/ChakraPetch-SemiBold.ttf")
const BOLD: Font = preload("res://assets/chakra_petch/ChakraPetch-Bold.ttf")

const TOUCH_SIZE: float = 84.0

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
	var made: Label = label(text, font_size, color)
	made.uppercase = true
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
		&"log", &"ibarra", &"berrocal", &"odile", &"lito", &"nela":
			return AMBER
		&"vega":
			return CYAN
		&"vega_4":
			return MINT
	return Color(0.86, 0.93, 1.0)


static func speaker_font(speaker: StringName) -> Font:
	get_theme()
	return _mono_font if speaker in [&"log", &"sentinel", &"guardian", &"vega", &"vega_4"] else _text_font


static func panel(accent: Color = CYAN, fill: Color = PANEL) -> NeonPlate:
	return NeonPlate.new(_lit(fill), fill, accent, NeonPlate.Seam.BOTTOM)


## With the light on the left.
static func tab(accent: Color, fill: Color = PANEL) -> NeonPlate:
	return NeonPlate.new(_lit(fill), fill, accent, NeonPlate.Seam.LEFT)


## The upper end of a glass of this color.
static func _lit(fill: Color) -> Color:
	return Color(fill.lerp(GLASS_TINT, GLASS_LIGHT), fill.a)


static func _build() -> Theme:
	_text_font = _font(MEDIUM, 0)
	_title_font = _font(BOLD, 2)
	_button_font = _font(SEMIBOLD, 0)
	var mono: SystemFont = SystemFont.new()
	mono.font_names = ["monospace", "Consolas", "Courier New"]
	mono.fallbacks = [ThemeDB.fallback_font]
	_mono_font = mono

	var theme: Theme = Theme.new()
	theme.default_font = _text_font
	# The shadow keeps the texts readable over any background.
	theme.set_color(&"font_outline_color", &"Label", Color(INK, 0.85))
	theme.set_constant(&"outline_size", &"Label", 8)

	theme.set_font_size(&"font_size", &"Button", 28)
	theme.set_font(&"font", &"Button", _button_font)
	theme.set_color(&"icon_normal_color", &"Button", TEXT)
	_add_button(theme, &"Button", TEXT, NeonPlate.new(Color(0.12, 0.2, 0.36, 0.9), Color(0.04, 0.07, 0.16, 0.92),
			CYAN, NeonPlate.Seam.LEFT))
	# The one that most people want: all of it is light.
	theme.set_type_variation(&"PrimaryButton", &"Button")
	var primary: NeonPlate = NeonPlate.new(Color(0.66, 0.97, 1.0), Color(0.2, 0.74, 0.98), CYAN, NeonPlate.Seam.ALL)
	primary.halo = 26.0
	primary.sheen = 0.3
	_add_button(theme, &"PrimaryButton", INK, primary)
	theme.set_type_variation(&"QuietButton", &"Button")
	theme.set_font_size(&"font_size", &"QuietButton", 24)
	_add_button(theme, &"QuietButton", TEXT, NeonPlate.new(Color(0.12, 0.17, 0.3, 0.74), Color(0.04, 0.06, 0.13, 0.78), CYAN))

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
	theme.set_stylebox(&"focus", &"HSlider", focus())
	theme.set_stylebox(&"panel", &"PanelContainer", panel())
	var bar: StyleBoxFlat = rail.duplicate()
	theme.set_stylebox(&"scroll", &"VScrollBar", bar)
	for state: StringName in [&"grabber", &"grabber_highlight", &"grabber_pressed"] as Array[StringName]:
		theme.set_stylebox(state, &"VScrollBar", filled)
	return theme


static func _font(base: Font, spacing: int) -> FontVariation:
	var font: FontVariation = FontVariation.new()
	font.base_font = base
	font.spacing_glyph = spacing
	font.fallbacks = [ThemeDB.fallback_font]
	return font


## The other states come from the normal one: more light under the pointer, and full of it
## when it is pressed.
static func _add_button(theme: Theme, kind: StringName, ink: Color, normal: NeonPlate) -> void:
	for state: StringName in [&"font_color", &"font_hover_color", &"font_focus_color",
			&"font_pressed_color", &"font_hover_pressed_color", &"font_disabled_color"] as Array[StringName]:
		theme.set_color(state, kind, ink)
	# Disabled looks normal: menus only disable their buttons for an instant.
	theme.set_stylebox(&"normal", kind, normal)
	theme.set_stylebox(&"disabled", kind, normal)
	var light: Color = CYAN if ink == TEXT else Color.WHITE
	theme.set_stylebox(&"hover", kind, _brighter(normal, light, 0.16))
	theme.set_stylebox(&"pressed", kind, _brighter(normal, light, 0.4))
	theme.set_stylebox(&"focus", kind, focus())


static func _brighter(plate: NeonPlate, light: Color, amount: float) -> NeonPlate:
	var made: NeonPlate = NeonPlate.new(plate.top.lerp(light, amount), plate.bottom.lerp(light, amount),
			plate.accent, NeonPlate.Seam.ALL)
	made.halo = plate.halo
	made.sheen = plate.sheen
	return made


## Drawn on top of the others, and a bit outside.
static func focus(accent: Color = CYAN) -> NeonPlate:
	var ring: NeonPlate = NeonPlate.new(Color.TRANSPARENT, Color.TRANSPARENT, accent.lerp(Color.WHITE, 0.5), NeonPlate.Seam.ALL)
	ring.is_filled = false
	ring.seam_width = 4.0
	ring.halo = 18.0
	ring.grown = 6.0
	ring.cut = 18.0
	return ring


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

class_name ObjectivePanel
extends PanelContainer
## What to do now, how, and how much is left.

const WIDTH: float = 400.0
const BAR_HEIGHT: float = 6.0

var _header: Label
var _text: Label
var _hint: Label
var _bar: Control = Control.new()
var _ratio: float = 0.0
var _shown_ratio: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.x = WIDTH
	add_theme_stylebox_override(&"panel", NeonTheme.tab(NeonTheme.CYAN, Color(NeonTheme.INK, 0.8)))
	hide()
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	_header = NeonTheme.title("", 22, NeonTheme.CYAN)
	column.add_child(_header)
	_text = NeonTheme.label("", 27)
	_hint = NeonTheme.label("", 24, NeonTheme.DIM_TEXT)
	for label: Label in [_text, _hint] as Array[Label]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(label)
	_bar.custom_minimum_size.y = BAR_HEIGHT
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_bar)
	column.add_child(_bar)


func _process(delta: float) -> void:
	if visible:
		_shown_ratio = move_toward(_shown_ratio, _ratio, maxf(absf(_ratio - _shown_ratio) * 10.0, 0.2) * delta)
		_bar.queue_redraw()


func present(text: String, hint: String) -> void:
	_header.text = "hud.objective"
	_text.text = text
	set_hint(hint)
	_text.add_theme_color_override(&"font_color", NeonTheme.TEXT)
	_ratio = 0.0
	_shown_ratio = 0.0
	show()


## What to do has changed meanwhile, or the controls to do it with.
func set_hint(hint: String, color: Color = NeonTheme.DIM_TEXT) -> void:
	_hint.text = hint
	_hint.add_theme_color_override(&"font_color", color)


func set_progress(ratio: float) -> void:
	_ratio = clampf(ratio, 0.0, 1.0)


func complete() -> void:
	_ratio = 1.0
	_header.text = "hud.objective_done"
	_text.add_theme_color_override(&"font_color", NeonTheme.CYAN)


func _draw_bar() -> void:
	_bar.draw_rect(Rect2(Vector2.ZERO, _bar.size), Color(NeonTheme.CYAN, 0.2))
	if _shown_ratio <= 0.0:
		return
	var middle: float = _bar.size.y / 2.0
	NeonDraw.halo(_bar.get_canvas_item(), [Vector2(middle, middle), Vector2(maxf(_bar.size.x * _shown_ratio - middle, middle + 1.0), middle)],
			Color(NeonTheme.CYAN, 0.45), 10.0)
	_bar.draw_rect(Rect2(0.0, 0.0, _bar.size.x * _shown_ratio, _bar.size.y), NeonTheme.CYAN)

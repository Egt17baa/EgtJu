class_name OptionsMenu
extends HubMenu
## Base of the menus with a list of settings, one in each row, opened from another menu.
## Everything takes effect at once, with the game in view behind.

signal closed

const ROW_WIDTH: float = 720.0
const NAME_WIDTH: float = 250.0
const VALUE_WIDTH: float = 100.0
const NAME_SIDE: float = 22.0
const GAP_OF_ROWS: int = 8


func _ready() -> void:
	super()
	closes_with_b = true
	column.add_theme_constant_override(&"separation", GAP_OF_ROWS)


## The menu below has already darkened the game.
func _draw() -> void:
	pass


func open() -> void:
	_show_values()
	super()


func go_back() -> void:
	if has_submenu():
		super()
	else:
		close()
		closed.emit()


## What the settings are now, on every row.
func _show_values() -> void:
	pass


func _apply() -> void:
	Settings.apply()
	_show_values()


## The name to the left and the value, which is returned, to the right.
func _name_row(button: NeonButton, text: String) -> Label:
	button.custom_minimum_size.x = ROW_WIDTH
	var value: Label = NeonTheme.title("", 26, NeonTheme.CYAN)
	for label: Label in [NeonTheme.label(text, 28), value] as Array[Label]:
		button.add_child(label)
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		label.offset_left = NeonButton.SIDE
		label.offset_right = -NeonButton.SIDE
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return value


func _add_slider(slider: NeonSlider, text: String, name_width: float = NAME_WIDTH) -> Label:
	var row: HBoxContainer = HBoxContainer.new()
	row.custom_minimum_size = Vector2(ROW_WIDTH, NeonTheme.TOUCH_SIZE)
	column.add_child(row)
	row.add_child(_slider_name(text, name_width))
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)
	var value: Label = NeonTheme.title("", 26, NeonTheme.CYAN)
	value.custom_minimum_size.x = VALUE_WIDTH
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	return value


## A bit to the right, below the names of the buttons.
static func _slider_name(text: String, width: float) -> Label:
	var title: Label = NeonTheme.label(text, 28)
	title.custom_minimum_size.x = width
	var side: StyleBoxEmpty = StyleBoxEmpty.new()
	side.content_margin_left = NAME_SIDE
	title.add_theme_stylebox_override(&"normal", side)
	return title


## Side by side, or the screen would not be tall enough.
func _add_pair() -> HBoxContainer:
	var pair: HBoxContainer = HBoxContainer.new()
	pair.add_theme_constant_override(&"separation", GAP_OF_ROWS)
	column.add_child(pair)
	return pair


func _share_row(left: NeonButton, right: NeonButton) -> void:
	left.custom_minimum_size.x = 0.0
	right.custom_minimum_size.x = 0.0
	left.focus_neighbor_right = left.get_path_to(right)
	right.focus_neighbor_left = right.get_path_to(left)


## One of two that share a row.
func _add_half(pair: HBoxContainer, action: Callable) -> NeonButton:
	var button: NeonButton = NeonButton.new()
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pair.add_child(button)
	register(button, action)
	return button


static func _percent(value: float) -> String:
	return Texts.of("common.percent", {"amount": roundi(value * 100.0)})


static func _yes(value: bool) -> String:
	return "common.yes" if value else "common.no"

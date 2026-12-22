class_name Menu
extends Control
## Base of the full-screen menus: a dark veil with a column in the center. Works
## with touch, mouse, keyboard and gamepad. It swallows every touch, so the game
## behind gets none.

## The buttons wait this long, so that someone who was hammering a control when
## the menu appeared does not press one by accident.
const OPENING_SECONDS: float = 0.3
const GAP: int = 16

var buttons: Array[NeonButton] = []
var column: VBoxContainer


func _ready() -> void:
	theme = NeonTheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()
	var area: SafeArea = SafeArea.new()
	add_child(area)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(center)
	column = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", GAP)
	center.add_child(column)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(NeonTheme.INK, 0.72))


func add_text(text: String, font_size: int, color: Color = NeonTheme.TEXT) -> Label:
	var label: Label = NeonTheme.label(text, font_size, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(label)
	return label


func add_button(text: String, action: Callable) -> NeonButton:
	var button: NeonButton = NeonButton.new(text)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(action)
	column.add_child(button)
	buttons.append(button)
	return button


func open() -> void:
	show()
	for button: NeonButton in buttons:
		button.disabled = true
	buttons[0].grab_focus()
	# Real time: slow motion must not delay it.
	get_tree().create_timer(OPENING_SECONDS, true, false, true).timeout.connect(_enable)


func close() -> void:
	hide()


func _enable() -> void:
	for button: NeonButton in buttons:
		button.disabled = false

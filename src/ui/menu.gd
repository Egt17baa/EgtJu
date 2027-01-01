class_name Menu
extends Control
## Base of the full-screen menus: a dark veil with a column in a panel in the center.
## Works with touch, mouse, keyboard and gamepad. It swallows every touch, so the game
## behind gets none.

## The buttons wait this long, so that someone who was hammering a control when
## the menu appeared does not press one by accident.
var opening_seconds: float = 0.3
const GAP: int = 12
const VEIL: Color = Color(0.012, 0.022, 0.075, 0.66)

var buttons: Array[NeonButton] = []
## If the B button of a gamepad goes back from it.
var closes_with_b: bool = false
var area: SafeArea = SafeArea.new()
var panel: PanelContainer = PanelContainer.new()
var column: VBoxContainer = VBoxContainer.new()

var _lock: Timer = Timer.new()
var _last_focus: Control


func _ready() -> void:
	theme = NeonTheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()
	_lock.one_shot = true
	# Slow motion must not delay it.
	_lock.ignore_time_scale = true
	_lock.timeout.connect(_enable)
	add_child(_lock)
	add_child(area)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(center)
	var style: NeonPlate = NeonTheme.panel()
	style.set_content_margin_all(26)
	panel.add_theme_stylebox_override(&"panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(panel)
	column.add_theme_constant_override(&"separation", GAP)
	panel.add_child(column)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), VEIL)


func _input(event: InputEvent) -> void:
	# Esc and the back button of Android come from Main.
	if closes_with_b and is_visible_in_tree() and event.is_action_pressed(&"ui_cancel") \
			and not event.is_action(&"pause"):
		get_viewport().set_input_as_handled()
		go_back()


func _notification(what: int) -> void:
	# It was hidden for a moment, by a pause or by another menu on top.
	# Its buttons know that they are seen again only after it does.
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_node_ready() and is_visible_in_tree():
		_focus_again.call_deferred()


func _focus_again() -> void:
	if get_viewport().gui_get_focus_owner() == null and is_instance_valid(_last_focus) and _last_focus.is_visible_in_tree():
		_focus(_last_focus)


func add_text(text: String, font_size: int, color: Color = NeonTheme.TEXT) -> Label:
	return _add_label(NeonTheme.label(text, font_size, color))


func add_title(text: String, font_size: int = 44, color: Color = NeonTheme.TEXT) -> Label:
	return _add_label(NeonTheme.title(text, font_size, color))


func add_button(text: String, action: Callable, kind: StringName = &"") -> NeonButton:
	var button: NeonButton = NeonButton.new(text, kind)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(button)
	register(button, action)
	return button


## For a button that is not directly in the column.
func register(button: NeonButton, action: Callable) -> void:
	button.pressed.connect(action)
	button.focus_entered.connect(func() -> void: _last_focus = button)
	buttons.append(button)


func open() -> void:
	show()
	for button: NeonButton in buttons:
		button.disabled = true
	for button: NeonButton in buttons:
		if button.is_visible_in_tree() and not button.is_locked():
			_focus(button)
			break
	_lock.start(opening_seconds)


func close() -> void:
	_last_focus = null
	hide()


## The back button of Android, or Esc. By default it does nothing.
func go_back() -> void:
	pass


func _enable() -> void:
	for button: NeonButton in buttons:
		button.disabled = button.is_locked()


func _focus(control: Control) -> void:
	control.grab_focus(LastInput.hides_focus())


func _add_label(label: Label) -> Label:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(label)
	return label

class_name NeonButton
extends Button
## A button for any finger. The engine only turns the first finger on the screen
## into mouse clicks, and that one may still be on the joystick.

const MIN_SIZE: Vector2 = Vector2(400, NeonTheme.TOUCH_SIZE)
const PRIMARY: StringName = &"PrimaryButton"
const QUIET: StringName = &"QuietButton"
## With a note, the name goes to the left.
const SIDE: float = 26.0

var _finger: int = -1
var _name_label: Label
var _note_label: Label


func _init(label: String = "", kind: StringName = &"") -> void:
	text = label
	theme_type_variation = kind
	custom_minimum_size = MIN_SIZE


## A name with something more to say below it, instead of the plain text.
func set_note(title: String, note: String) -> void:
	text = ""
	if _name_label == null:
		var ink: Color = NeonTheme.INK if theme_type_variation == PRIMARY else NeonTheme.TEXT
		_name_label = _add_label(NeonTheme.label("", 28, ink), 6.0)
		_name_label.add_theme_font_override(&"font", NeonTheme.button_font())
		_note_label = _add_label(NeonTheme.label("", 21, Color(ink, 0.78)), 45.0)
	_name_label.text = title
	_note_label.text = note


func set_primary(is_primary: bool) -> void:
	theme_type_variation = PRIMARY if is_primary else &""
	var ink: Color = NeonTheme.INK if is_primary else NeonTheme.TEXT
	if _name_label != null:
		_name_label.add_theme_color_override(&"font_color", ink)
		_note_label.add_theme_color_override(&"font_color", Color(ink, 0.78))


## Off for good, until told otherwise, and it shows.
func set_locked(locked: bool) -> void:
	set_meta(&"locked", locked)
	disabled = locked
	focus_mode = Control.FOCUS_NONE if locked else Control.FOCUS_ALL
	self_modulate.a = 0.55 if locked else 1.0
	for label: Label in [_name_label, _note_label] as Array[Label]:
		if label != null:
			label.modulate.a = 0.6 if locked else 1.0


func is_locked() -> bool:
	return get_meta(&"locked", false)


func _gui_input(event: InputEvent) -> void:
	# The touch itself comes too, so its emulated click is not needed.
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		accept_event()
		return
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch == null:
		return
	accept_event()
	if touch.pressed:
		_finger = touch.index if not disabled and _finger == -1 else _finger
	elif touch.index == _finger:
		_finger = -1
		if not disabled and not touch.canceled and Rect2(Vector2.ZERO, size).has_point(touch.position):
			pressed.emit()
	modulate = Color(1.4, 1.4, 1.4) if _finger != -1 else Color.WHITE


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_finger = -1
		modulate = Color.WHITE


func _add_label(label: Label, y: float) -> Label:
	label.add_theme_constant_override(&"outline_size", 0)
	add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_left = SIDE
	label.offset_right = -SIDE
	label.offset_top = y
	return label

class_name NeonButton
extends Button
## A button for any finger. The engine only turns the first finger on the screen
## into mouse clicks, and that one may still be on the joystick.

const MIN_SIZE: Vector2 = Vector2(400, NeonTheme.TOUCH_SIZE)
const PRIMARY: StringName = &"PrimaryButton"
const QUIET: StringName = &"QuietButton"
## With a note, the name goes to the left.
const SIDE: float = 26.0

## What can be drawn at the right end, to be told apart at a glance. The one of the pause goes
## alone, in the middle.
enum Sign { NONE, PLAY, NEW, ENDLESS, PAUSE }

const SIGN_SIZE: float = 15.0

var _finger: int = -1
var _sign: Sign = Sign.NONE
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
		_name_label = _add_label(NeonTheme.label("", 28, ink), -36.0)
		_name_label.add_theme_font_override(&"font", NeonTheme.button_font())
		_note_label = _add_label(NeonTheme.label("", 24, Color(ink, 0.8)), 0.0)
	_name_label.text = title
	_note_label.text = note


func set_sign(kind: Sign) -> void:
	_sign = kind
	queue_redraw()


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
	label.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	label.offset_left = SIDE
	label.offset_right = -SIDE
	# The name over the middle, and the note under it.
	label.offset_top = y
	label.offset_bottom = y
	label.grow_vertical = Control.GROW_DIRECTION_END
	return label


func _draw() -> void:
	if _sign == Sign.NONE:
		return
	var at: Vector2 = Vector2(size.x - SIDE - SIGN_SIZE * 1.4, size.y / 2.0)
	var is_lit: bool = theme_type_variation == PRIMARY
	var color: Color = NeonTheme.INK if is_lit else NeonTheme.CYAN
	color.a = 0.5 if is_locked() else 1.0
	match _sign:
		Sign.PLAY:
			draw_colored_polygon([at + Vector2(-0.8, -1.1) * SIGN_SIZE, at + Vector2(1.1, 0.0) * SIGN_SIZE,
					at + Vector2(-0.8, 1.1) * SIGN_SIZE], color)
		Sign.NEW:
			_draw_sign([at - Vector2(SIGN_SIZE, 0.0), at + Vector2(SIGN_SIZE, 0.0)], color, is_lit)
			_draw_sign([at - Vector2(0.0, SIGN_SIZE), at + Vector2(0.0, SIGN_SIZE)], color, is_lit)
		Sign.ENDLESS:
			var path: PackedVector2Array = []
			for i: int in 40:
				var turn: float = TAU * i / 40.0
				path.append(at + Vector2(cos(turn), sin(turn) * cos(turn)) * SIGN_SIZE * 1.4 / (1.0 + sin(turn) * sin(turn)))
			_draw_sign(path, color, is_lit, true)
		Sign.PAUSE:
			for side: float in [-0.42, 0.42] as Array[float]:
				var bar: Vector2 = size / 2.0 + Vector2(side * SIGN_SIZE, 0.0)
				_draw_sign([bar - Vector2(0.0, SIGN_SIZE * 0.8), bar + Vector2(0.0, SIGN_SIZE * 0.8)], Color.WHITE, true)


func _draw_sign(path: PackedVector2Array, color: Color, is_lit: bool, is_closed: bool = false) -> void:
	if is_lit:
		NeonDraw.line(get_canvas_item(), path, color, 4.0, is_closed)
	else:
		NeonDraw.tube(get_canvas_item(), path, color, 3.0, 11.0, is_closed)

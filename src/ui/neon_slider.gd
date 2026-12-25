class_name NeonSlider
extends HSlider
## A slider for any finger, for the same reason as NeonButton. With a keyboard or a
## gamepad, left and right move it.

const HEIGHT: float = NeonTheme.TOUCH_SIZE

var _finger: int = -1


func _init(least: float = 0.0, most: float = 1.0, by: float = 0.1) -> void:
	min_value = least
	max_value = most
	step = by
	custom_minimum_size.y = HEIGHT


func _gui_input(event: InputEvent) -> void:
	# The touch itself comes too, so its emulated mouse is not needed.
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		accept_event()
		return
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	var drag: InputEventScreenDrag = event as InputEventScreenDrag
	if touch != null:
		accept_event()
		if touch.pressed and _finger == -1:
			_finger = touch.index
			grab_focus()
			_move_to(touch.position.x)
		elif not touch.pressed and touch.index == _finger:
			_finger = -1
	elif drag != null:
		accept_event()
		if drag.index == _finger:
			_move_to(drag.position.x)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_finger = -1


func _move_to(x: float) -> void:
	# The knob does not reach the very ends.
	var margin: float = get_theme_icon(&"grabber").get_width() / 2.0
	ratio = clampf((x - margin) / (size.x - margin * 2.0), 0.0, 1.0)

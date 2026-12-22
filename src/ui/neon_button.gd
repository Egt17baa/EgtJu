class_name NeonButton
extends Button
## A button for any finger. The engine only turns the first finger on the screen
## into mouse clicks, and that one may still be on the joystick.

const MIN_SIZE: Vector2 = Vector2(380, 76)

var _finger: int = -1


func _init(label: String = "") -> void:
	text = label
	custom_minimum_size = MIN_SIZE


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
	modulate = Color(1.5, 1.5, 1.5) if _finger != -1 else Color.WHITE


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_finger = -1
		modulate = Color.WHITE

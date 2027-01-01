class_name SafeArea
extends Control
## Covers the part of its parent that no notch or rounded corner hides. On a
## computer that is all of it. Place it inside a control that fills the canvas.

## Turning the phone around swaps the notch side without resizing anything,
## so the safe area is checked every so often.
const CHECK_SECONDS: float = 0.5

var _check_time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_parent_control().resized.connect(update)
	visibility_changed.connect(update)
	update()


func _process(delta: float) -> void:
	_check_time += delta
	# Each menu has its own one, and asking Android is not free.
	if _check_time >= CHECK_SECONDS and is_visible_in_tree() and OS.has_feature("mobile"):
		_check_time = 0.0
		update()


func update() -> void:
	var canvas: Vector2 = get_viewport_rect().size
	if not OS.has_feature("mobile"):
		# There the system reports the desktop without its bars, which is not about us.
		apply(Rect2(Vector2.ZERO, canvas))
		return
	var window: Rect2i = Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size())
	apply(TouchControls.to_canvas(DisplayServer.get_display_safe_area(), window, canvas))


## Puts something in one of the upper corners, away from the edges.
static func place_on_top(control: Control, is_left: bool, margin: float) -> void:
	control.set_anchors_and_offsets_preset(PRESET_TOP_LEFT if is_left else PRESET_TOP_RIGHT,
			PRESET_MODE_MINSIZE, roundi(margin))
	control.grow_horizontal = GROW_DIRECTION_END if is_left else GROW_DIRECTION_BEGIN


func apply(area: Rect2) -> void:
	position = area.position
	size = area.size

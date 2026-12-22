class_name WarmUpCover
extends CanvasLayer
## Hides the first frames, in which every effect is drawn once, and then fades. It
## goes on during a pause: losing the focus must not leave the menus behind it.

## Everything has been drawn.
signal ended

const FRAMES: int = 4
const FADE_RATE: float = 4.0

var _screen: ColorRect = ColorRect.new()
var _frames: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_screen.color = Color(0.02, 0.015, 0.06)
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_screen)


func _process(delta: float) -> void:
	_frames += 1
	if _frames <= FRAMES:
		return
	if _frames == FRAMES + 1:
		ended.emit()
		return
	_screen.color.a -= FADE_RATE * delta / Engine.time_scale
	if _screen.color.a <= 0.0:
		hide()
		set_process(false)

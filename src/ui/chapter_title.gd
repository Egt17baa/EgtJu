class_name ChapterTitle
extends Control
## The card between chapters, over black. Behind it the next place gets ready.

## It covers everything, and has reached the screen: now something slow can happen.
signal covered
## The game can go on. The card is still fading, but takes no touches.
signal ended

const FADE_IN: float = 0.35
const HOLD: float = 2.6
const FADE_OUT: float = 0.6
## Frames fully black before it tells.
const COVERED_FRAMES: int = 2

enum Phase { NONE, IN, HOLD, OUT }

var _phase: Phase = Phase.NONE
var _time: float = 0.0
var _frames: int = 0
var _chapter: int = 0
var _texts: VBoxContainer = VBoxContainer.new()
var _number: Label
var _name: Label


func _ready() -> void:
	theme = NeonTheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	var center: CenterContainer = CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_texts.add_theme_constant_override(&"separation", 4)
	center.add_child(_texts)
	_number = NeonTheme.title("", 26, NeonTheme.CYAN)
	_name = NeonTheme.title("", 84)
	for label: Label in [_number, _name] as Array[Label]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_texts.add_child(label)


func _process(delta: float) -> void:
	if _phase == Phase.NONE:
		return
	# The frame in which the place was built took long, and is not to be seen.
	_time += minf(RealTime.of(delta), 0.05)
	match _phase:
		Phase.IN:
			modulate.a = minf(_time / FADE_IN, 1.0)
			if modulate.a >= 1.0:
				_frames += 1
				if _frames > COVERED_FRAMES:
					_enter(Phase.HOLD)
					covered.emit()
		Phase.HOLD:
			_texts.modulate.a = clampf(_time / FADE_IN, 0.0, 1.0)
			if _time >= HOLD:
				skip()
		Phase.OUT:
			modulate.a = 1.0 - minf(_time / FADE_OUT, 1.0)
			if modulate.a <= 0.0:
				stop()
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	# A line that opens from the middle, under the texts.
	var open: float = _texts.modulate.a * minf(size.x * 0.32, 420.0)
	var middle: Vector2 = Vector2(size.x / 2.0, size.y / 2.0 + 92.0)
	draw_line(middle - Vector2(open, 0.0), middle + Vector2(open, 0.0), Color(NeonTheme.CYAN, 0.7), 2.0)


func _gui_input(event: InputEvent) -> void:
	accept_event()
	if event.device != InputEvent.DEVICE_ID_EMULATION and event.is_pressed() \
			and (event is InputEventScreenTouch or event is InputEventMouseButton):
		skip()


func _unhandled_input(event: InputEvent) -> void:
	# Once it is fading, the keys are for what comes next.
	if is_blocking() and is_visible_in_tree() and not event.is_echo() \
			and (event.is_action_pressed(&"ui_accept") or event.is_action_pressed(DialogueBox.SKIP_ACTION)):
		get_viewport().set_input_as_handled()
		skip()


func play(chapter: int, title: String, is_instant: bool = false) -> void:
	_chapter = chapter
	_show_number()
	_name.text = title
	_texts.modulate.a = 0.0
	modulate.a = 1.0 if is_instant else 0.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	show()
	_enter(Phase.IN)
	if is_instant:
		_time = FADE_IN


## Only once the place is ready.
func skip() -> void:
	if _phase == Phase.HOLD:
		_enter(Phase.OUT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		ended.emit()


func is_blocking() -> bool:
	return _phase in [Phase.IN, Phase.HOLD]


func stop() -> void:
	_phase = Phase.NONE
	hide()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_show_number()


func _show_number() -> void:
	_number.text = Texts.of("story.chapter", {"number": _chapter})


func _enter(phase: Phase) -> void:
	_phase = phase
	_time = 0.0
	_frames = 0

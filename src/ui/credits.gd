class_name Credits
extends Menu
## Who made what is in the game, and under which license. The addresses are only text:
## the game never opens a browser nor uses the network. It scrolls by itself until
## someone moves it.

signal closed

const WIDTH: float = 940.0
const SCROLL_SPEED: float = 34.0
const KEY_SCROLL_SPEED: float = 700.0
## Before it starts to move, and before it starts again.
const REST_SECONDS: float = 3.0

## Each with its title and its text in Texts.
const SECTIONS: Array[String] = ["game", "models", "music", "voices", "materials", "walls", "props", "wear", "font", "engine"]

var _scroll: ScrollContainer = ScrollContainer.new()
var _content: VBoxContainer = VBoxContainer.new()
var _heading: Label
var _message: Label
var _button: NeonButton
var _rest_time: float = 0.0
## Where it is, with decimals.
var _position: float = 0.0


func _ready() -> void:
	super()
	closes_with_b = true
	_scroll.custom_minimum_size = Vector2(WIDTH, 500)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.add_child(_content)
	_heading = _add_line(NeonTheme.title("", 52, NeonTheme.TEXT))
	_message = _add_line(NeonTheme.label("", 27, NeonTheme.AMBER))
	for section: String in SECTIONS:
		_add_gap(26.0)
		_add_line(NeonTheme.title("credits.%s" % section, 26, NeonTheme.CYAN))
		_add_line(NeonTheme.label("credits.%s_text" % section, 24, NeonTheme.TEXT))
	_add_gap(30.0)
	_add_line(NeonTheme.label("credits.notices", 22, NeonTheme.DIM_TEXT))
	_add_gap(40.0)
	_button = add_button("common.back", go_back, NeonButton.PRIMARY)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if absf(_scroll.scroll_vertical - _position) > 1.5:
		# A finger, the wheel or the bar moved it.
		_position = _scroll.scroll_vertical
		_rest_time = REST_SECONDS
	var keys: float = Input.get_axis(&"ui_up", &"ui_down")
	if keys != 0.0:
		_rest_time = REST_SECONDS
	_rest_time -= delta
	var speed: float = keys * KEY_SCROLL_SPEED
	if _rest_time <= 0.0:
		speed = SCROLL_SPEED
	var most: float = _content.size.y - _scroll.size.y
	_position = clampf(_position + speed * delta, 0.0, maxf(most, 0.0))
	_scroll.scroll_vertical = roundi(_position)


## The menu below has already darkened the game, but this is a lot to read.
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(NeonTheme.INK, 0.45))


## From the menu. At the end of the story it says something else.
func open() -> void:
	present("credits.title", "")


func present(heading: String, message: String, button: String = "common.back") -> void:
	_heading.text = heading
	_message.text = message
	_message.visible = not message.is_empty()
	_button.text = button
	_position = 0.0
	_scroll.scroll_vertical = 0
	_rest_time = REST_SECONDS
	super.open()


func go_back() -> void:
	close()
	closed.emit()


func _add_line(label: Label) -> Label:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(label)
	return label


func _add_gap(height: float) -> void:
	var gap: Control = Control.new()
	gap.custom_minimum_size.y = height
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(gap)

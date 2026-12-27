class_name BarkBox
extends PanelContainer
## What is said during the action: it never stops the game, and leaves by itself.

## As in DialogueBox.
signal line_shown(speaker: StringName, text: String)
signal typed(speaker: StringName, text: String, index: int)

const LETTERS_PER_SECOND: float = 60.0
## To read it once it is complete: a base, and more for each letter.
const LEAST_SECONDS: float = 1.5
const SECONDS_PER_LETTER: float = 0.041
const WIDTH: float = 600.0

var story: DialogueScript

var _queue: Array[Dictionary] = []
var _time_left: float = 0.0
var _letters: float = 0.0
var _glyph: SpeakerGlyph = SpeakerGlyph.new()
var _speaker: Label
var _text: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.x = WIDTH
	hide()
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 10)
	add_child(row)
	_glyph.custom_minimum_size = Vector2.ONE * 44.0
	_glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_glyph)
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", -2)
	row.add_child(column)
	_speaker = NeonTheme.title("", 22)
	column.add_child(_speaker)
	_text = NeonTheme.label("", 24)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	column.add_child(_text)


func _process(delta: float) -> void:
	if not visible:
		return
	var real: float = RealTime.of(delta)
	var before: int = int(_letters)
	_letters += LETTERS_PER_SECOND * real
	_text.visible_characters = int(_letters)
	for i: int in range(before, mini(int(_letters), _text.text.length())):
		typed.emit(_glyph.speaker, _text.text, i)
	_glyph.is_talking = _letters < _text.text.length()
	_time_left -= real
	modulate.a = clampf(_time_left * 5.0, 0.0, 1.0)
	if _time_left <= 0.0:
		_show_next()


## After what is being said.
func say(speaker: StringName, text: String) -> void:
	_queue.append({"speaker": speaker, "text": text})
	if not visible:
		_show_next()


## After what is being said, but before what is waiting. Each line with its speaker and its text.
func say_next(lines: Array[Dictionary]) -> void:
	_queue = lines + _queue
	if not visible:
		_show_next()


## How many lines wait for their turn.
func waiting() -> int:
	return _queue.size()


## The one of them that has waited the most is not said.
func drop_oldest(speaker_id: StringName) -> void:
	var index: int = _queue.find_custom(func(line: Dictionary) -> bool: return line["speaker"] == speaker_id)
	if index >= 0:
		_queue.remove_at(index)


## If that is on the screen, whole or not.
func is_showing(text: String) -> bool:
	return visible and _text.text == text


## If letters are still coming.
func is_typing() -> bool:
	return visible and _letters < _text.text.length()


## In place of whatever was being said.
func interrupt(speaker: StringName, text: String) -> void:
	clear()
	say(speaker, text)


func has_text() -> bool:
	return is_visible_in_tree()


func is_busy() -> bool:
	return visible


## Who is talking now, or nobody.
func speaker() -> StringName:
	return _glyph.speaker if visible else &""


## Until everything that is waiting has been said, in real time.
func seconds_left() -> float:
	if not visible:
		return 0.0
	var seconds: float = _time_left
	for line: Dictionary in _queue:
		seconds += seconds_for(line["text"])
	return seconds


## That a text stays.
static func seconds_for(text: String) -> float:
	return LEAST_SECONDS + text.length() * (1.0 / LETTERS_PER_SECOND + SECONDS_PER_LETTER)


func clear() -> void:
	_queue.clear()
	hide()


func _show_next() -> void:
	if _queue.is_empty():
		hide()
		return
	var line: Dictionary = _queue.pop_front()
	var speaker: StringName = line["speaker"]
	var color: Color = NeonTheme.speaker_color(speaker)
	_glyph.speaker = speaker
	_speaker.text = story.speaker_name(speaker)
	_speaker.add_theme_color_override(&"font_color", color)
	_text.text = line["text"]
	_text.add_theme_font_override(&"font", NeonTheme.speaker_font(speaker))
	_letters = 0.0
	_text.visible_characters = 0
	_time_left = seconds_for(_text.text)
	var style: NeonPlate = NeonTheme.tab(color, Color(NeonTheme.INK, 0.8))
	style.content_margin_top = 6
	style.content_margin_bottom = 8
	add_theme_stylebox_override(&"panel", style)
	modulate.a = 1.0
	show()
	line_shown.emit(speaker, _text.text)

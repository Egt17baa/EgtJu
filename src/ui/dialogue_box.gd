class_name DialogueBox
extends Control
## What the characters say, letter by letter. A tap or a key completes the line, and
## another one goes on. SALTAR leaves it all behind, at any moment.
##
## By itself, with play(), it goes through a conversation. A cutscene shows its texts
## with show_line() and listens to the taps.
##
## A line that somebody has recorded is written at the pace of its voice, also when nobody hears it.
## Changing the language leaves the one on the screen as it is.

## Another tap, with the line complete.
signal tapped
signal skipped
## The conversation is over, read or skipped.
signal ended
## A new line, before its first letter. text: as in the story, whatever the language.
signal line_shown(speaker: StringName, text: String)
## The letter of what is read that has just appeared, counting from 0.
signal typed(speaker: StringName, text: String, index: int)

const LETTERS_PER_SECOND: float = 46.0
## A few words weigh more, and are said slower.
const SHORT_LINE: int = 26
const SHORT_LETTERS_PER_SECOND: float = 27.0
## Silences after each of these, in seconds: "..." takes over a second to be said.
const PAUSES: Dictionary[String, float] = {".": 0.38, "?": 0.38, "!": 0.3, ",": 0.14, ":": 0.2}
const SKIP_ACTION: StringName = &"skip"
const MAX_WIDTH: float = 1000.0
const HEIGHT: float = 158.0
const MARGIN: float = 26.0
## Smaller, for the texts of a cutscene, which is what has to be seen.
const CAPTION_HEIGHT: float = 128.0
const GLYPH_SIZE: float = 92.0
## A new step does not listen to SALTAR this long: a double tap must not leave it too.
const SKIP_WAIT: float = 0.5
const HINT_SECONDS: float = 0.9

var story: DialogueScript

var _lines: Array = []
var _next: int = 0
var _is_playing: bool = false
var _letters: float = 0.0
var _pause: float = 0.0
## Of the line on the screen: as in the story, how long its voice lasts and when each letter comes with it.
var _line: String = ""
var _voice_seconds: float = 0.0
var _pace: PackedFloat32Array = []
## Since the line came.
var _line_time: float = 0.0
## Since the whole line can be read.
var _complete_time: float = 0.0
var _time: float = 0.0
## Since the step began.
var _open_time: float = 0.0
var _area: SafeArea = SafeArea.new()
var _panel: PanelContainer = PanelContainer.new()
var _glyph: SpeakerGlyph = SpeakerGlyph.new()
var _speaker: Label
var _text: Label
var _more: Control = Control.new()
var _skip: NeonButton


func _ready() -> void:
	theme = NeonTheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()
	add_child(_area)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_area.add_child(_panel)
	_area.resized.connect(_place)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 22)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(row)
	_glyph.custom_minimum_size = Vector2.ONE * GLYPH_SIZE
	_glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_glyph)
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override(&"separation", 2)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(column)
	_speaker = NeonTheme.title("", 24)
	column.add_child(_speaker)
	_text = NeonTheme.label("", 30)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	# The panel stays the same with one line or two.
	_text.custom_minimum_size.y = 84.0
	_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	column.add_child(_text)
	for label: Label in [_speaker, _text] as Array[Label]:
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_more.custom_minimum_size = Vector2(26, 16)
	_more.size_flags_vertical = Control.SIZE_SHRINK_END
	_more.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_more.draw.connect(func() -> void: _more.draw_colored_polygon(
			[Vector2.ZERO, Vector2(26, 0), Vector2(13, 16)], Color.WHITE))
	row.add_child(_more)
	_skip = NeonButton.new("", NeonButton.QUIET)
	_skip.custom_minimum_size = Vector2(180, NeonTheme.TOUCH_SIZE)
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.pressed.connect(_on_skip_asked)
	_area.add_child(_skip)
	Settings.changed.connect(_place_skip)
	_place_skip()


func _process(delta: float) -> void:
	if not visible:
		return
	var real: float = RealTime.of(delta)
	_time += real
	_open_time += real
	_line_time += real
	_skip.text = LastInput.with_key(Texts.of("hud.skip") + "  »", LastInput.skip_key, "Y")
	if is_complete():
		_complete_time += real
	else:
		_write(real)
	_glyph.is_talking = _line_time < _voice_seconds if _voice_seconds > 0.0 else not is_complete()
	_more.self_modulate.a = 0.0 if not is_complete() else 0.35 + 0.65 * absf(sin(_time * PI / HINT_SECONDS / 2.0))


func _gui_input(event: InputEvent) -> void:
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	var click: InputEventMouseButton = event as InputEventMouseButton
	accept_event()
	# The touch itself comes too, so its emulated click is not needed.
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if touch != null and touch.pressed or click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		tap()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or event.is_echo():
		return
	if event.is_action_pressed(SKIP_ACTION):
		get_viewport().set_input_as_handled()
		_on_skip_asked()
	elif event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		tap()


## A conversation: each line has a speaker and a text.
func play(lines: Array) -> void:
	_lines = lines
	_next = 0
	_is_playing = true
	_go_on()


## One line on its own; {} for a silent moment, with only the button to skip.
func show_line(line: Dictionary, is_caption: bool = false) -> void:
	if not visible:
		_open_time = 0.0
	show()
	_panel.visible = line.has("text")
	_text.text = ""
	_letters = 0.0
	_pause = 0.0
	_complete_time = 0.0
	_line_time = 0.0
	_line = ""
	_voice_seconds = 0.0
	if not line.has("text"):
		return
	var speaker: StringName = line["speaker"]
	var color: Color = NeonTheme.speaker_color(speaker)
	_glyph.speaker = speaker
	_line = line["text"]
	_speaker.text = Texts.of(story.speaker_name(speaker))
	_speaker.add_theme_color_override(&"font_color", color)
	_text.text = Texts.of(_line)
	_voice_seconds = VoiceBank.seconds(speaker, _line)
	_pace = VoiceBank.pace(_text.text, _voice_seconds) if _voice_seconds > 0.0 else PackedFloat32Array()
	_text.visible_characters = 0
	_text.add_theme_font_override(&"font", NeonTheme.speaker_font(speaker))
	_text.add_theme_color_override(&"font_color", NeonTheme.TEXT.lerp(color, 0.25))
	_more.visible = not is_caption
	_more.modulate = color
	var style: NeonPlate = NeonTheme.tab(color, Color(NeonTheme.INK, 0.8) if is_caption else NeonTheme.PANEL)
	style.content_margin_left = 24
	_panel.add_theme_stylebox_override(&"panel", style)
	_panel.set_meta(&"height", CAPTION_HEIGHT if is_caption else HEIGHT)
	_place()
	line_shown.emit(speaker, _line)


## If there are words on the screen: some shots of the story have none.
func has_text() -> bool:
	return is_visible_in_tree() and _panel.visible


## If that line, as in the story, is on the screen.
func is_showing(text: String) -> bool:
	return has_text() and _line == text


func is_complete() -> bool:
	return _text.text.is_empty() or _letters >= _text.text.length()


## How long the line has been there to be read.
func rest_time() -> float:
	return _complete_time


## If whoever says it has finished, with the silence that comes after. rest: for how long it has to be there
## to be read, if nobody says it.
func is_over(rest: float) -> bool:
	return is_complete() and (_line_time >= _voice_seconds + VoiceBank.REST if _voice_seconds > 0.0 else rest_time() >= rest)


## What a finger or a key does.
func tap() -> void:
	if not is_complete():
		_letters = _text.text.length()
		_text.visible_characters = -1
	elif _is_playing:
		_go_on()
	else:
		tapped.emit()


func skip() -> void:
	if _is_playing:
		_end()
	else:
		skipped.emit()


## Leaves without telling anyone.
func stop() -> void:
	_is_playing = false
	_text.text = ""
	_line = ""
	hide()


## On the side of the hand that they have.
func _place_skip() -> void:
	SafeArea.place_on_top(_skip, Settings.data.hands == SettingsData.Hands.LEFT, MARGIN)


func _on_skip_asked() -> void:
	if _open_time >= SKIP_WAIT:
		skip()


## One letter at a time, stopping where the voice would.
func _write(delta: float) -> void:
	if _voice_seconds > 0.0:
		_write_with_the_voice()
		return
	_pause -= delta
	if _pause > 0.0:
		return
	var is_short: bool = _text.text.length() <= SHORT_LINE
	var before: int = int(_letters)
	_letters += (SHORT_LETTERS_PER_SECOND if is_short else LETTERS_PER_SECOND) * delta
	for i: int in range(before, mini(int(_letters), _text.text.length() - 1)):
		var seconds: float = PAUSES.get(_text.text[i], 0.0)
		if seconds > 0.0:
			_letters = i + 1.0
			_pause = seconds
			break
	_text.visible_characters = int(_letters)
	for i: int in range(before, mini(int(_letters), _text.text.length())):
		typed.emit(_glyph.speaker, _text.text, i)


func _write_with_the_voice() -> void:
	var before: int = int(_letters)
	_letters = _pace.bsearch(_line_time, false)
	_text.visible_characters = int(_letters)
	for i: int in range(before, int(_letters)):
		typed.emit(_glyph.speaker, _text.text, i)


func _go_on() -> void:
	if _next >= _lines.size():
		_end()
		return
	show_line(_lines[_next])
	_next += 1


func _end() -> void:
	stop()
	ended.emit()


func _place() -> void:
	var width: float = minf(_area.size.x - MARGIN * 2.0, MAX_WIDTH)
	var height: float = _panel.get_meta(&"height", HEIGHT)
	# By its offsets, and not by its size: that would keep whatever the text needed for
	# an instant, before it knew its width.
	_panel.offset_left = (_area.size.x - width) / 2.0
	_panel.offset_right = _panel.offset_left + width
	_panel.offset_top = _area.size.y - MARGIN - height
	_panel.offset_bottom = _area.size.y - MARGIN

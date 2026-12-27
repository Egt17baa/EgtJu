class_name UpgradeMenu
extends Menu
## Three cards, one for each upgrade on offer. The game does not go on without one.

signal chosen(id: StringName)
## As in DialogueBox, but whole at once.
signal line_shown(speaker: StringName, text: String)

const CARD_SIZE: Vector2 = Vector2(350, 448)
const SOCKET_HEIGHT: float = 148.0
const MARK_SIZE: Vector2 = Vector2(50, 10)
## From the edge of the card to the socket, and to the texts.
const EDGE: float = 12.0
const SIDE: float = 14.0
## The numbers are as large as two lines allow.
const NUMBER_SIZES: Array[int] = [40, 34, 28]
const WORD_SIZE: int = 23
const NUMBER_LINES: int = 2
const NUMBERS_HEIGHT: float = 104.0
## The cards come in one after another.
const COME_SECONDS: float = 0.22
const COME_GAP: float = 0.07
## A number with its sign and its unit, and the one that comes after an arrow.
const NUMBER: String = "\\+?\\d[\\d,.]*( ?%| m/s| m\\b| s\\b)?"
const NO_BREAK: String = "\u00a0"

var story: DialogueScript
## Some words are others there.
var is_endless: bool = false

var _speech: Label
## What it was asked to present, to say it again in another language.
var _upgrades: UpgradeModel
var _lines: Array = []
var _note: String = ""
var _note_values: Dictionary = {}
var _cards: HBoxContainer = HBoxContainer.new()


func _ready() -> void:
	super()
	# It comes in the middle of a fight.
	opening_seconds = 0.7
	panel.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	column.add_theme_constant_override(&"separation", 14)
	add_title("upgrade.title", 40)
	_speech = add_text("", 25, NeonTheme.speaker_color(&"eco"))
	_cards.add_theme_constant_override(&"separation", 22)
	_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(_cards)


## note: instead of the lines, if nobody says anything.
func present(offer: Array[StringName], upgrades: UpgradeModel, lines: Array, note: String = "",
		values: Dictionary = {}) -> void:
	_upgrades = upgrades
	_lines = lines
	_note = note
	_note_values = values
	_show_speech()
	_clear()
	for id: StringName in offer:
		_add_card(id, upgrades.level(id))
	open()
	for line: Dictionary in lines:
		line_shown.emit(line["speaker"], line["text"])


## As in DialogueBox: if that line of the story is on the screen.
func is_showing(text: String) -> bool:
	return is_visible_in_tree() and _lines.any(func(line: Dictionary) -> bool: return line["text"] == text)


func close() -> void:
	super()
	_clear()


func _notification(what: int) -> void:
	if what != NOTIFICATION_TRANSLATION_CHANGED or _cards.get_child_count() == 0:
		return
	_show_speech()
	for card: Node in _cards.get_children():
		var old: Control = card.find_children("*", "RichTextLabel", true, false)[0]
		var id: StringName = card.get_meta(&"upgrade")
		old.add_sibling(_numbers(UpgradeText.numbers(id, _upgrades.level(id), is_endless), UpgradeIcon.COLORS[id]))
		old.free()


func _show_speech() -> void:
	_speech.text = Texts.of(_note, _note_values) if _lines.is_empty() else "\n".join(PackedStringArray(_lines.map(
			func(line: Dictionary) -> String: return "%s: %s" % [Texts.of(story.speaker_name(line["speaker"])), Texts.of(line["text"])])))


func _clear() -> void:
	buttons.clear()
	for card: Node in _cards.get_children():
		card.queue_free()
		_cards.remove_child(card)


func _add_card(id: StringName, level: int) -> void:
	var color: Color = UpgradeIcon.COLORS[id]
	var card: NeonButton = NeonButton.new()
	card.custom_minimum_size = CARD_SIZE
	card.set_meta(&"upgrade", id)
	_dress(card, color)
	_cards.add_child(card)
	var content: VBoxContainer = VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override(&"separation", 6)
	card.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, roundi(EDGE))
	var icon: UpgradeIcon = UpgradeIcon.new()
	icon.upgrade = id
	icon.has_socket = true
	icon.custom_minimum_size.y = SOCKET_HEIGHT
	content.add_child(icon)
	var name_label: Label = NeonTheme.label(story.upgrade_name(id), 29)
	name_label.add_theme_font_override(&"font", NeonTheme.button_font())
	content.add_child(name_label)
	content.add_child(_numbers(UpgradeText.numbers(id, level, is_endless), color))
	var text: Label = NeonTheme.label(story.upgrade_text(id, is_endless), 24, NeonTheme.DIM_TEXT)
	# The same place for everything on the three cards.
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	content.add_child(text)
	for label: Label in [name_label, text] as Array[Label]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_constant_override(&"outline_size", 0)
		label.add_theme_constant_override(&"line_spacing", -2)
	content.add_child(UpgradeRow.marks(level, UpgradeModel.max_level(id), MARK_SIZE, color))
	register(card, func() -> void: chosen.emit(id))
	card.modulate.a = 0.0
	var come: Tween = card.create_tween().set_ignore_time_scale(true)
	come.tween_property(card, ^"modulate:a", 1.0, COME_SECONDS).set_delay(COME_GAP * card.get_index())


## The numbers of a family, and the brightest glass that they can have behind.
static func ink_of(color: Color) -> Color:
	return color.lerp(Color.WHITE, 0.3)


static func glass_of(color: Color) -> Color:
	return NeonTheme.PANEL.lerp(color, 0.3)


## In the color of its family.
func _dress(card: NeonButton, color: Color) -> void:
	var top: Color = glass_of(color)
	var bottom: Color = NeonTheme.PANEL.lerp(color, 0.06)
	for state: Array in [[&"normal", 0.0], [&"disabled", 0.0], [&"hover", 0.12], [&"pressed", 0.3]] as Array[Array]:
		var plate: NeonPlate = NeonPlate.new(Color(top.lerp(color, state[1]), 0.95), Color(bottom.lerp(color, state[1]), 0.95),
				color, NeonPlate.Seam.BOTTOM if state[1] == 0.0 else NeonPlate.Seam.ALL)
		plate.cut = 24.0
		card.add_theme_stylebox_override(state[0], plate)
	var ring: NeonPlate = NeonTheme.focus(color)
	ring.cut = 26.0
	card.add_theme_stylebox_override(&"focus", ring)


## Its numbers are what is read first.
func _numbers(text: String, color: Color) -> RichTextLabel:
	var changes: Array[RegExMatch] = RegEx.create_from_string("%s( → %s)?" % [NUMBER, NUMBER]).search_all(text)
	var number_size: int = NUMBER_SIZES[-1]
	for one: int in NUMBER_SIZES:
		if _count_lines(text, changes, one) <= NUMBER_LINES:
			number_size = one
			break
	var label: RichTextLabel = RichTextLabel.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.scroll_active = false
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.custom_minimum_size.y = NUMBERS_HEIGHT
	label.add_theme_constant_override(&"line_separation", -4)
	label.add_theme_font_size_override(&"normal_font_size", WORD_SIZE)
	label.add_theme_color_override(&"default_color", NeonTheme.TEXT)
	var from: int = 0
	for change: RegExMatch in changes:
		label.add_text(text.substr(from, change.get_start() - from))
		label.push_font(NeonTheme.title_font(), number_size)
		label.push_color(ink_of(color))
		# Never cut in two lines.
		label.add_text(change.get_string().replace(" ", NO_BREAK))
		label.pop()
		label.pop()
		from = change.get_end()
	label.add_text(text.substr(from))
	return label


## How many lines it takes with the numbers of this size.
func _count_lines(text: String, changes: Array[RegExMatch], number_size: int) -> int:
	var font: Font = NeonTheme.get_theme().default_font
	var space: float = font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, WORD_SIZE).x
	var widths: PackedFloat32Array = []
	var from: int = 0
	for change: RegExMatch in changes + ([null] as Array[RegExMatch]):
		var to: int = change.get_start() if change != null else text.length()
		for word: String in text.substr(from, to - from).split(" ", false):
			widths.append(font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD_SIZE).x)
		if change != null:
			widths.append(NeonTheme.title_font().get_string_size(change.get_string(), HORIZONTAL_ALIGNMENT_LEFT, -1, number_size).x)
			from = change.get_end()
	var lines: int = 1
	var x: float = 0.0
	for width: float in widths:
		if x > 0.0 and x + space + width > CARD_SIZE.x - 2.0 * SIDE:
			lines += 1
			x = 0.0
		x += width + (space if x > 0.0 else 0.0)
	return lines

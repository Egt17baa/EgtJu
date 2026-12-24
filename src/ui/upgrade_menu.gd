class_name UpgradeMenu
extends Menu
## Three cards, one for each upgrade on offer. The game does not go on without one.

signal chosen(id: StringName)

const CARD_SIZE: Vector2 = Vector2(350, 416)
const ICON_SIZE: float = 80.0
const MARK_SIZE: Vector2 = Vector2(44, 8)
## A number with its sign and its unit, and the arrow that goes to the next one.
const NUMBER: String = "\\+?\\d[\\d,]*( %| m/s| m\\b| s\\b)?|→"

var story: DialogueScript
## Some words are others there.
var is_endless: bool = false

var _speech: Label
var _cards: HBoxContainer = HBoxContainer.new()


func _ready() -> void:
	super()
	# It comes in the middle of a fight.
	opening_seconds = 0.7
	panel.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	column.add_theme_constant_override(&"separation", 14)
	add_title("Elige una mejora", 40)
	_speech = add_text("", 25, NeonTheme.speaker_color(&"eco"))
	_cards.add_theme_constant_override(&"separation", 22)
	_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(_cards)


## note: instead of the lines, if nobody says anything.
func present(offer: Array[StringName], upgrades: UpgradeModel, lines: Array, note: String = "") -> void:
	_speech.text = note if lines.is_empty() else "\n".join(PackedStringArray(lines.map(
			func(line: Dictionary) -> String: return "%s: %s" % [story.speaker_name(line["speaker"]), line["text"]])))
	_clear()
	for id: StringName in offer:
		_add_card(id, upgrades.level(id))
	open()


func close() -> void:
	super()
	_clear()


func _clear() -> void:
	buttons.clear()
	for card: Node in _cards.get_children():
		card.queue_free()
		_cards.remove_child(card)


func _add_card(id: StringName, level: int) -> void:
	var card: NeonButton = NeonButton.new()
	card.custom_minimum_size = CARD_SIZE
	card.set_meta(&"upgrade", id)
	_cards.add_child(card)
	var content: VBoxContainer = VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override(&"separation", 12)
	card.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24)
	var icon: UpgradeIcon = UpgradeIcon.new()
	icon.upgrade = id
	icon.custom_minimum_size.y = ICON_SIZE
	content.add_child(icon)
	var name_label: Label = NeonTheme.label(story.upgrade_name(id), 28)
	name_label.add_theme_font_override(&"font", NeonTheme.button_font())
	var text: Label = NeonTheme.label(story.upgrade_text(id, is_endless), 24, NeonTheme.DIM_TEXT)
	for label: Label in [name_label, text] as Array[Label]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(label)
	content.add_child(_numbers(UpgradeText.numbers(id, level, is_endless)))
	content.move_child(text, -1)
	# The same place for everything on the three cards.
	text.custom_minimum_size.y = 108.0
	content.add_child(UpgradeRow.marks(level, UpgradeModel.max_level(id), MARK_SIZE))
	register(card, func() -> void: chosen.emit(id))


## Its numbers are what is read first.
func _numbers(text: String) -> RichTextLabel:
	var label: RichTextLabel = RichTextLabel.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.bbcode_enabled = true
	label.scroll_active = false
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Two lines, for the longest ones.
	label.custom_minimum_size.y = 80.0
	label.add_theme_font_size_override(&"normal_font_size", 22)
	label.add_theme_color_override(&"default_color", NeonTheme.TEXT)
	label.text = RegEx.create_from_string(NUMBER).sub(text,
			"[font_size=28][color=#%s]$0[/color][/font_size]" % NeonTheme.CYAN.to_html(false), true)
	return label

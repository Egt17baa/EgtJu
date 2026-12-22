class_name UpgradeMenu
extends Menu
## Three cards, one for each upgrade on offer. The game does not go on without one.

signal chosen(id: StringName)

const CARD_SIZE: Vector2 = Vector2(350, 356)
const ICON_SIZE: float = 92.0

var story: DialogueScript

var _speech: Label
var _cards: HBoxContainer = HBoxContainer.new()


func _ready() -> void:
	super()
	panel.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	column.add_theme_constant_override(&"separation", 14)
	add_title("Elige una mejora", 40)
	_speech = add_text("", 25, NeonTheme.speaker_color(&"eco"))
	_cards.add_theme_constant_override(&"separation", 22)
	_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(_cards)


func present(offer: Array[StringName], upgrades: UpgradeModel, lines: Array) -> void:
	_speech.text = "\n".join(PackedStringArray(lines.map(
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
	var text: Label = NeonTheme.label(story.upgrade_text(id), 24, NeonTheme.DIM_TEXT)
	for label: Label in [name_label, text] as Array[Label]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(label)
	# The same place for everything on the three cards.
	text.custom_minimum_size.y = 108.0
	content.add_child(_levels(level, UpgradeModel.max_level(id)))
	register(card, func() -> void: chosen.emit(id))


## A mark for each level: the ones that the player has, the one on offer, and the rest.
func _levels(level: int, most: int) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for i: int in most:
		var mark: Panel = Panel.new()
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.custom_minimum_size = Vector2(44, 8)
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = NeonTheme.CYAN if i < level else Color(NeonTheme.CYAN, 0.55 if i == level else 0.15)
		mark.add_theme_stylebox_override(&"panel", style)
		row.add_child(mark)
	return row

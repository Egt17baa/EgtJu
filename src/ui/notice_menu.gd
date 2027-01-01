class_name NoticeMenu
extends Menu
## What the game may do to somebody, said once before the first game, also to who comes from a version that did not say it.
## From the settings it can be read again.

signal closed
signal answered

const MARGIN: float = 60.0
const HEIGHT: float = 96.0

## From the settings: there is nothing to answer.
var only_reads: bool = false
var comfort_button: NeonButton
var normal_button: NeonButton


func _ready() -> void:
	super()
	closes_with_b = true
	area.resized.connect(_spread)
	_spread()
	column.add_theme_constant_override(&"separation", 18)
	add_title("notice.title", 42)
	_add_paragraph("notice.what", NeonTheme.CYAN)
	_add_paragraph("notice.risk")
	_add_paragraph("notice.stop")
	if only_reads:
		add_button("common.back", go_back, NeonButton.PRIMARY)
		return
	comfort_button = _add_answer(true, "notice.comfort", "notice.comfort_note")
	normal_button = _add_answer(false, "notice.normal", "notice.normal_note")


## The menu below has already darkened the game.
func _draw() -> void:
	pass


## Without an answer: it will be shown again.
func go_back() -> void:
	close()
	closed.emit()


func _add_paragraph(text: String, color: Color = NeonTheme.TEXT) -> void:
	var label: Label = add_text(text, 29, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


## Both as large: neither of them is the right one. From one side to the other, close to any thumb.
func _add_answer(is_calm: bool, text: String, note: String) -> NeonButton:
	var button: NeonButton = add_button("", _answer.bind(is_calm))
	button.set_note(text, note)
	button.size_flags_horizontal = Control.SIZE_FILL
	button.custom_minimum_size.y = HEIGHT
	return button


func _answer(is_calm: bool) -> void:
	Settings.data.set_comfort(is_calm)
	Settings.data.notice_read = true
	Settings.apply()
	answered.emit()


func _spread() -> void:
	panel.custom_minimum_size.x = area.size.x - MARGIN * 2.0

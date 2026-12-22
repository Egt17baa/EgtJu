class_name ChoiceMenu
extends Menu
## A question and what can be done, with what it means. It comes in slowly and waits for as
## long as it takes. In the last decision a tap only picks up an option: it is asked again
## before it counts. The other questions go below what they are about, and leave it in sight.

signal chosen(id: StringName)

const CARD_SIZE: Vector2 = Vector2(480, 250)
const PROMPT_WIDTH: float = 1000.0
const SMALL_CARD_SIZE: Vector2 = Vector2(440, 124)
## Where the lower part of the screen begins, for the small ones.
const LOWER_PART: float = 0.66
const COLORS: Array[Color] = [NeonTheme.CYAN, NeonTheme.VIOLET]
const FADE_SECONDS: float = 0.9

## The last decision, or just a question.
var is_final: bool = true

var _center: Control
var _prompt: Label
var _cards: HBoxContainer = HBoxContainer.new()
var _confirm: VBoxContainer = VBoxContainer.new()
var _picked: StringName = &""
var _picked_title: Label
var _picked_text: Label
var _accept: NeonButton
var _back: NeonButton
var _time: float = 0.0


func _ready() -> void:
	super()
	# Nobody decides this by accident.
	opening_seconds = 0.8
	closes_with_b = true
	_center = panel.get_parent_control()
	panel.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	column.add_theme_constant_override(&"separation", 40)
	_prompt = add_title("", 42)
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt.custom_minimum_size.x = PROMPT_WIDTH
	_cards.add_theme_constant_override(&"separation", 36)
	_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(_cards)
	_confirm.add_theme_constant_override(&"separation", GAP)
	column.add_child(_confirm)
	_picked_title = NeonTheme.title("", 42)
	_picked_text = NeonTheme.label("", 28)
	for label: Label in [_picked_title, _picked_text] as Array[Label]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 760.0
		_confirm.add_child(label)
	var gap: Control = Control.new()
	gap.custom_minimum_size.y = 20.0
	_confirm.add_child(gap)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 24)
	_confirm.add_child(row)
	_back = NeonButton.new("Pensarlo más")
	_accept = NeonButton.new("Decidido")
	for button: NeonButton in [_back, _accept] as Array[NeonButton]:
		button.custom_minimum_size = Vector2(340, NeonTheme.TOUCH_SIZE)
		row.add_child(button)
	register(_back, go_back)
	register(_accept, _on_accepted)


func _process(delta: float) -> void:
	if visible and modulate.a < 1.0:
		_time += delta / Engine.time_scale
		modulate.a = smoothstep(0.0, 1.0, _time / FADE_SECONDS)


func present(prompt: String, options: Array, is_the_last: bool = true) -> void:
	is_final = is_the_last
	_prompt.text = prompt.to_upper()
	_prompt.add_theme_font_size_override(&"font_size", 42 if is_final else 30)
	column.add_theme_constant_override(&"separation", 40 if is_final else 14)
	_center.anchor_top = 0.0 if is_final else LOWER_PART
	queue_redraw()
	_clear()
	for i: int in options.size():
		_add_card(options[i], COLORS[i % COLORS.size()])
	_time = 0.0
	modulate.a = 0.0
	_show_cards(true)
	open()


func _draw() -> void:
	if is_final:
		super()
		return
	# Dark only behind the words.
	var top: float = size.y * (LOWER_PART - 0.1)
	var clear: Color = Color(VEIL, 0.0)
	draw_polygon([Vector2(0.0, top), Vector2(size.x, top), Vector2(size.x, size.y * LOWER_PART), Vector2(0.0, size.y * LOWER_PART)],
			[clear, clear, VEIL, VEIL])
	draw_rect(Rect2(0.0, size.y * LOWER_PART, size.x, size.y * (1.0 - LOWER_PART)), VEIL)


func close() -> void:
	super()
	_clear()


func is_confirming() -> bool:
	return visible and _confirm.visible


## From the second question to the first.
func go_back() -> void:
	if is_confirming():
		_show_cards(true)
		open()


func _show_cards(are_shown: bool) -> void:
	_prompt.visible = are_shown
	_cards.visible = are_shown
	_confirm.visible = not are_shown


func _on_picked(option: Dictionary, color: Color) -> void:
	if not is_final:
		chosen.emit(option["id"])
		return
	_picked = option["id"]
	_picked_title.text = (option["title"] as String).to_upper()
	_picked_title.add_theme_color_override(&"font_color", color)
	_picked_text.text = option["text"]
	_show_cards(false)
	open()


func _on_accepted() -> void:
	chosen.emit(_picked)


func _clear() -> void:
	buttons.assign([_back, _accept])
	for card: Node in _cards.get_children():
		card.queue_free()
		_cards.remove_child(card)


func _add_card(option: Dictionary, color: Color) -> void:
	var card: NeonButton = NeonButton.new()
	card.custom_minimum_size = CARD_SIZE if is_final else SMALL_CARD_SIZE
	card.set_meta(&"option", option["id"])
	for state: StringName in [&"normal", &"disabled"] as Array[StringName]:
		card.add_theme_stylebox_override(state, NeonTheme.panel(color, Color(NeonTheme.INK, 0.86)))
	card.add_theme_stylebox_override(&"hover", NeonTheme.panel(Color.WHITE, Color(color, 0.25)))
	card.add_theme_stylebox_override(&"pressed", NeonTheme.panel(Color.WHITE, Color(color, 0.45)))
	_cards.add_child(card)
	var content: VBoxContainer = VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override(&"separation", 14 if is_final else 2)
	card.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24 if is_final else 12)
	for label: Label in [NeonTheme.title(option["title"], 34 if is_final else 28, color),
			NeonTheme.label(option["text"], 26 if is_final else 24)] as Array[Label]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(label)
	register(card, _on_picked.bind(option, color))

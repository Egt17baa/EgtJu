class_name HandsMenu
extends Menu
## Asks once, before the first game, what they play with, if the glove launches by itself and, on
## a phone, if it may vibrate. The answers go from one side of
## the screen to the other, so that they are close to any thumb, and any half of a keyboard
## works too.

signal closed
signal answered

## With what each one is called on a computer and on a phone, which has no keys.
const ANSWERS: Array[Array] = [
	[SettingsData.Hands.BOTH, "Con ratón", "Dos manos"],
	[SettingsData.Hands.LEFT, "Solo izquierda", "Solo izquierda"],
	[SettingsData.Hands.RIGHT, "Solo derecha", "Solo derecha"],
	[SettingsData.Hands.KEYS, "Solo teclado", ""],
]
const NOTES: Dictionary[SettingsData.Hands, Array] = {
	SettingsData.Hands.BOTH: ["Teclado y ratón, o mando", "Un pulgar te mueve y el otro apunta, absorbe y lanza"],
	SettingsData.Hands.LEFT: ["WASD y espacio, sin ratón. La vista gira sola", "Un dedo basta para todo. La vista gira sola"],
	SettingsData.Hands.RIGHT: ["Flechas e Intro, sin ratón. La vista gira sola", "Un dedo basta para todo. La vista gira sola"],
	SettingsData.Hands.KEYS: ["Ideal para portátiles. La vista gira sola", ""],
}
const VIBRATION_TEXT: String = "¿Quieres que el móvil vibre con los golpes?"
const LAUNCH_TEXT: String = "¿Que el guante lance solo?"
const MARGIN: float = 60.0
const HEIGHT: float = 88.0
const UNCHOSEN: Color = Color(NeonTheme.DIM_TEXT, 0.7)


## Switches between both answers, wherever it is pressed: with one of them on each side, the
## far one would be out of reach for a thumb.
class Question extends NeonButton:
	var _yes: Label = NeonTheme.title("Sí", 30)
	var _no: Label = NeonTheme.title("No", 30)


	func _init(question: String) -> void:
		super()
		var row: HBoxContainer = HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override(&"separation", 34)
		add_child(row)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = SIDE
		row.offset_right = -SIDE
		var text_label: Label = NeonTheme.label(question, 28)
		text_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for label: Label in [text_label, _yes, _no] as Array[Label]:
			label.size_flags_vertical = Control.SIZE_FILL
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(label)


	func show_answer(is_yes: bool) -> void:
		_yes.add_theme_color_override(&"font_color", NeonTheme.CYAN if is_yes else UNCHOSEN)
		_no.add_theme_color_override(&"font_color", UNCHOSEN if is_yes else NeonTheme.CYAN)


var vibration_button: Question = Question.new(VIBRATION_TEXT)
var launch_button: Question = Question.new(LAUNCH_TEXT)


func _ready() -> void:
	super()
	closes_with_b = true
	add_title("¿Cómo vas a jugar?", 42)
	column.add_child(vibration_button)
	column.add_child(launch_button)
	for answer: Array in ANSWERS:
		var button: NeonButton = add_button("", _answer.bind(answer[0]),
				NeonButton.PRIMARY if answer[0] == SettingsData.Hands.BOTH else &"")
		button.set_meta(&"hands", answer[0])
		button.size_flags_horizontal = Control.SIZE_FILL
		button.custom_minimum_size.y = HEIGHT
	# The easiest one for who has no mouse, right below it.
	column.move_child(answer_button(SettingsData.Hands.KEYS), answer_button(SettingsData.Hands.LEFT).get_index())
	add_text("Puedes cambiarlo en Ajustes", 26, NeonTheme.DIM_TEXT)
	# After the others, which are the ones that open the game.
	register(vibration_button, _switch_vibration)
	register(launch_button, _switch_launch)
	_show_answers()
	area.resized.connect(_spread)
	_spread()


## The menu below has already darkened the game.
func _draw() -> void:
	pass


func open() -> void:
	_show_answers()
	super()


## Without an answer: it will be asked again.
func go_back() -> void:
	close()
	closed.emit()


func answer_button(hands: SettingsData.Hands) -> NeonButton:
	return buttons[ANSWERS.find_custom(func(answer: Array) -> bool: return answer[0] == hands)]


func _switch_vibration() -> void:
	ControlsMenu.switch_vibration()
	_show_answers()


func _switch_launch() -> void:
	Settings.data.auto_launch = not Settings.data.auto_launch
	Settings.apply()
	_show_answers()


func _show_answers() -> void:
	var is_touch: bool = ControlsMenu.has_touch
	for i: int in ANSWERS.size():
		var notes: Array = NOTES[ANSWERS[i][0]]
		buttons[i].set_note((ANSWERS[i][2 if is_touch else 1] as String).to_upper(), notes[1 if is_touch else 0])
	answer_button(SettingsData.Hands.KEYS).visible = not is_touch
	vibration_button.visible = is_touch
	vibration_button.show_answer(Settings.data.vibration)
	launch_button.show_answer(Settings.data.auto_launch)


func _answer(hands: SettingsData.Hands) -> void:
	Settings.data.hands = hands
	Settings.data.hands_asked = true
	Settings.apply()
	answered.emit()


func _spread() -> void:
	panel.custom_minimum_size.x = area.size.x - MARGIN * 2.0

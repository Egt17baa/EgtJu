class_name HandsMenu
extends Menu
## Asks once, before the first game, what they play with and, on a phone, if it may vibrate.
## The answers go from one side of
## the screen to the other, so that they are close to any thumb, and any half of a keyboard
## works too.

signal closed
signal answered

const ANSWERS: Array[Array] = [
	[SettingsData.Hands.BOTH, "Dos manos"],
	[SettingsData.Hands.LEFT, "Solo izquierda"],
	[SettingsData.Hands.RIGHT, "Solo derecha"],
]
const NOTES: Dictionary[SettingsData.Hands, Array] = {
	SettingsData.Hands.BOTH: ["Con teclado y ratón, o con mando", "Un pulgar te mueve y el otro apunta, absorbe y lanza"],
	SettingsData.Hands.LEFT: ["WASD y espacio, sin ratón. La vista gira sola", "Un dedo basta para todo. La vista gira sola"],
	SettingsData.Hands.RIGHT: ["Flechas e Intro, sin ratón. La vista gira sola", "Un dedo basta para todo. La vista gira sola"],
}
const VIBRATION_TEXT: String = "¿Quieres que el móvil vibre con los golpes?"
const MARGIN: float = 60.0
const HEIGHT: float = 104.0
const UNCHOSEN: Color = Color(NeonTheme.DIM_TEXT, 0.7)

## Switches between both answers, wherever it is pressed: with one of them on each side, the
## far one would be out of reach for a thumb.
var vibration_button: NeonButton

var _yes: Label
var _no: Label


func _ready() -> void:
	super()
	closes_with_b = true
	add_title("¿Cómo vas a jugar?", 42)
	vibration_button = NeonButton.new()
	column.add_child(vibration_button)
	_fill_vibration()
	for answer: Array in ANSWERS:
		var button: NeonButton = add_button("", _answer.bind(answer[0]),
				NeonButton.PRIMARY if answer[0] == SettingsData.Hands.BOTH else &"")
		button.set_meta(&"hands", answer[0])
		button.size_flags_horizontal = Control.SIZE_FILL
		button.custom_minimum_size.y = HEIGHT
	add_text("Puedes cambiarlo en Ajustes", 26, NeonTheme.DIM_TEXT)
	# After the others, which are the ones that open the game.
	register(vibration_button, _switch_vibration)
	area.resized.connect(_spread)
	_spread()


## The menu below has already darkened the game.
func _draw() -> void:
	pass


func open() -> void:
	for i: int in ANSWERS.size():
		var notes: Array = NOTES[ANSWERS[i][0]]
		buttons[i].set_note((ANSWERS[i][1] as String).to_upper(), notes[1 if ControlsMenu.has_touch else 0])
	vibration_button.visible = ControlsMenu.has_touch
	_show_vibration()
	super()


## Without an answer: it will be asked again.
func go_back() -> void:
	close()
	closed.emit()


func _switch_vibration() -> void:
	ControlsMenu.switch_vibration()
	_show_vibration()


func _show_vibration() -> void:
	var is_on: bool = Settings.data.vibration
	_yes.add_theme_color_override(&"font_color", NeonTheme.CYAN if is_on else UNCHOSEN)
	_no.add_theme_color_override(&"font_color", UNCHOSEN if is_on else NeonTheme.CYAN)


func _fill_vibration() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 34)
	vibration_button.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = NeonButton.SIDE
	row.offset_right = -NeonButton.SIDE
	var question: Label = NeonTheme.label(VIBRATION_TEXT, 28)
	question.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_yes = NeonTheme.title("Sí", 30)
	_no = NeonTheme.title("No", 30)
	for label: Label in [question, _yes, _no] as Array[Label]:
		label.size_flags_vertical = Control.SIZE_FILL
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(label)


func _answer(hands: SettingsData.Hands) -> void:
	Settings.data.hands = hands
	Settings.data.hands_asked = true
	Settings.apply()
	answered.emit()


func _spread() -> void:
	panel.custom_minimum_size.x = area.size.x - MARGIN * 2.0

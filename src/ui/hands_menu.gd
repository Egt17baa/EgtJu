class_name HandsMenu
extends Menu
## Asks once, before the first game, what they play with. The answers go from one side of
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
const MARGIN: float = 60.0
const HEIGHT: float = 104.0


func _ready() -> void:
	super()
	closes_with_b = true
	add_title("¿Cómo vas a jugar?", 42)
	for answer: Array in ANSWERS:
		var button: NeonButton = add_button("", _answer.bind(answer[0]),
				NeonButton.PRIMARY if answer[0] == SettingsData.Hands.BOTH else &"")
		button.set_meta(&"hands", answer[0])
		button.size_flags_horizontal = Control.SIZE_FILL
		button.custom_minimum_size.y = HEIGHT
	add_text("Puedes cambiarlo en Ajustes", 26, NeonTheme.DIM_TEXT)
	area.resized.connect(_spread)
	_spread()


## The menu below has already darkened the game.
func _draw() -> void:
	pass


func open() -> void:
	for i: int in ANSWERS.size():
		var notes: Array = NOTES[ANSWERS[i][0]]
		buttons[i].set_note((ANSWERS[i][1] as String).to_upper(), notes[1 if ControlsMenu.has_touch else 0])
	super()


## Without an answer: it will be asked again.
func go_back() -> void:
	close()
	closed.emit()


func _answer(hands: SettingsData.Hands) -> void:
	Settings.data.hands = hands
	Settings.data.hands_asked = true
	Settings.apply()
	answered.emit()


func _spread() -> void:
	panel.custom_minimum_size.x = area.size.x - MARGIN * 2.0

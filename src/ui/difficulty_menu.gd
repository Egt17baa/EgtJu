class_name DifficultyMenu
extends Menu
## Asks, before each new game, how hard it should be. The one of the last time has the focus.
## The answers go from one side of the screen to the other, as in HandsMenu: within reach of
## any thumb, and of any half of a keyboard.

signal closed
signal chosen

## By Difficulty.Level.
const NOTES: Array[String] = [
	"Avisan mucho antes de atacar, descansan más y hacen poco daño",
	"Avisan un poco antes y hacen menos daño",
	"El juego tal y como está pensado",
	"Hacen más daño, aguantan más y avisan con menos tiempo",
	"Pegan muy fuerte, apenas descansan y te apuntan más a la vez",
]
const MARGIN: float = 60.0
const HEIGHT: float = 94.0


func _ready() -> void:
	super()
	closes_with_b = true
	# The second tap on the answer to the hands could choose without having read it.
	opening_seconds = 0.6
	add_title("¿Qué dificultad?", 42)
	for level: int in NOTES.size():
		var button: NeonButton = add_button("", _choose.bind(level))
		button.set_note(Difficulty.NAMES[level], NOTES[level])
		button.size_flags_horizontal = Control.SIZE_FILL
		button.custom_minimum_size.y = HEIGHT
	area.resized.connect(_spread)
	_spread()


## The menu below has already darkened the game.
func _draw() -> void:
	pass


func open() -> void:
	for level: int in buttons.size():
		buttons[level].set_primary(level == Settings.data.difficulty)
	super()
	_focus(buttons[Settings.data.difficulty])


## Without an answer, there is no game.
func go_back() -> void:
	close()
	closed.emit()


func _choose(level: int) -> void:
	Settings.data.difficulty = level
	Settings.apply()
	chosen.emit()


func _spread() -> void:
	panel.custom_minimum_size.x = area.size.x - MARGIN * 2.0

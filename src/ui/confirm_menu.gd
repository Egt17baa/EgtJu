class_name ConfirmMenu
extends Menu
## Asks before a new game takes the place of the saved one.

signal accepted
signal closed


func _ready() -> void:
	super()
	closes_with_b = true
	add_title("¿Empezar de nuevo?", 38)
	add_text("Perderás el avance de la partida guardada.\nEl modo infinito, si lo tienes, sigue abierto.",
			25, NeonTheme.DIM_TEXT)
	add_button("Volver", go_back, NeonButton.PRIMARY)
	add_button("Empezar de nuevo", accepted.emit)


## The menu below has already darkened the game.
func _draw() -> void:
	pass


func go_back() -> void:
	close()
	closed.emit()

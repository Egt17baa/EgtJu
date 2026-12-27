class_name ConfirmMenu
extends Menu
## Asks before a new game takes the place of the saved one.

signal accepted
signal closed


func _ready() -> void:
	super()
	closes_with_b = true
	add_title("new_game.title", 38)
	add_text("new_game.text",
			25, NeonTheme.DIM_TEXT)
	add_button("common.back", go_back, NeonButton.PRIMARY)
	add_button("new_game.accept", accepted.emit)


## The menu below has already darkened the game.
func _draw() -> void:
	pass


func go_back() -> void:
	close()
	closed.emit()

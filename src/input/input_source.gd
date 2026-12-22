class_name InputSource
extends Node
## Turns some kind of control into a PlayerIntent. Whatever happens between two
## physics ticks adds up and is handed over once, so aiming does not depend on
## the frame rate. In look, positive x turns right and positive y looks up.


func _notification(what: int) -> void:
	# On resuming too: the click or key that closed the pause is not for the game.
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_UNPAUSED:
		reset()


## Returns a new intent. Call it exactly once per physics tick.
func poll(_delta: float) -> PlayerIntent:
	return PlayerIntent.new()


## Forgets every held control and any pending look.
func reset() -> void:
	pass

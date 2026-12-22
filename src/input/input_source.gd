class_name InputSource
extends Node
## Turns some kind of control into a PlayerIntent. Whatever happens between two
## physics ticks adds up and is handed over once, so aiming does not depend on
## the frame rate. In look, positive x turns right and positive y looks up.
## Meanwhile the last intent shows the turn to come in pending_look, so that the
## camera can answer on the next rendered frame.

## Multiplies every turn.
var sensitivity: float = 1.0

var _last_intent: PlayerIntent = PlayerIntent.new()


func _notification(what: int) -> void:
	# On resuming too: the click or key that closed the pause is not for the game.
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_UNPAUSED:
		reset()


## Returns a new intent. Call it exactly once per physics tick.
func poll(_delta: float) -> PlayerIntent:
	return PlayerIntent.new()


## Forgets every held control and any pending look.
func reset() -> void:
	_last_intent.pending_look = Vector2.ZERO


func _add_look(turn: Vector2) -> void:
	_last_intent.pending_look += turn * sensitivity


## A new intent that takes the pending look with it.
func _next_intent() -> PlayerIntent:
	var intent: PlayerIntent = PlayerIntent.new()
	intent.look = _last_intent.pending_look
	_last_intent.pending_look = Vector2.ZERO
	_last_intent = intent
	return intent

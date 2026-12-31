class_name InputSource
extends Node
## Turns some kind of control into a PlayerIntent. Whatever happens between two
## physics ticks adds up and is handed over once, so aiming does not depend on
## the frame rate. In look, positive x turns right and positive y looks up.
## Meanwhile the last intent shows the turn to come in pending_look, so that the
## camera can answer on the next rendered frame.

## Multiplies every turn.
var sensitivity: float = 1.0
## Does what the player does not do. Null without a game to look at.
var assist: Assist
var is_one_handed: bool = false

var _last_intent: PlayerIntent = PlayerIntent.new()


## Subclasses with a _process of their own call this one.
func _process(delta: float) -> void:
	if is_one_handed and assist != null:
		# On every frame, like any other turn, and not in steps.
		_last_intent.pending_look += assist.turn(delta)


func _notification(what: int) -> void:
	# On resuming too: the click or key that closed the pause is not for the game.
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_UNPAUSED:
		reset()


## Takes the settings about the controls. It works at any moment.
func configure(data: SettingsData) -> void:
	sensitivity = data.sensitivity
	is_one_handed = data.is_one_handed()
	if assist != null:
		assist.is_one_handed = is_one_handed
		assist.auto_launch = data.auto_launch
		assist.is_calm = data.comfort


## Returns a new intent. Call it exactly once per physics tick.
func poll(_delta: float) -> PlayerIntent:
	return PlayerIntent.new()


## Forgets every held control and any pending look.
func reset() -> void:
	_last_intent.pending_look = Vector2.ZERO
	if assist != null:
		assist.reset()


func _add_look(turn: Vector2) -> void:
	_last_intent.pending_look += turn * sensitivity


## A new intent that takes the pending look with it.
func _next_intent() -> PlayerIntent:
	var intent: PlayerIntent = PlayerIntent.new()
	intent.look = _last_intent.pending_look
	_last_intent.pending_look = Vector2.ZERO
	_last_intent = intent
	return intent


## The last thing to do with an intent: what the player does not do.
func _helped(intent: PlayerIntent, delta: float) -> PlayerIntent:
	if assist != null:
		assist.help(intent, delta)
	return intent

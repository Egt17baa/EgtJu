class_name BotInput
extends InputSource
## Plays on its own, for tests and screenshots (--bot). Runs in a circle that no
## obstacle crosses, looking around.

const TURN_SPEED: float = 1.1
const PITCH_SWING: float = 0.15

var _time: float = 0.0


func poll(delta: float) -> PlayerIntent:
	_time += delta
	var intent: PlayerIntent = PlayerIntent.new()
	intent.move = Vector2(0.0, 1.0)
	intent.look = Vector2(TURN_SPEED, PITCH_SWING * cos(_time)) * delta
	return intent

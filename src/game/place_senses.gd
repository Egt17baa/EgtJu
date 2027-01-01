class_name PlaceSenses
extends Node
## What the place feels of the fight, so that its machines and who works there answer to it: see Level.feel(). It says it
## once, when it happens. Whether there is a fight now is for GravityKeeper, which tells it all the time.

## A blow that is heard all over the place, and the power of what hits something at that speed or more.
const HEAVY: float = 0.6

var session: GameSession


func _ready() -> void:
	name = "Senses"
	session.wave_started.connect(func(_wave: int) -> void: _tell(Level.Feeling.WAVE))
	session.wave_cleared.connect(func(_wave: int) -> void: _tell(Level.Feeling.CALM))
	session.blasted.connect(func(at: Vector3, radius: float) -> void: _tell(Level.Feeling.BLOW, at, clampf(radius / 6.0, 0.3, 1.0)))
	session.struck.connect(func(at: Vector3, radius: float) -> void: _tell(Level.Feeling.BLOW, at, clampf(radius / 6.0, 0.3, 1.0)))
	session.thudded.connect(_on_thudded)
	session.player_hurt.connect(_on_player_hurt)


func _on_thudded(at: Vector3, power: float) -> void:
	if power >= HEAVY:
		_tell(Level.Feeling.BLOW, at, minf(power, 1.0) * 0.5)


## How much health is missing goes with it.
func _on_player_hurt(_amount: float) -> void:
	_tell(Level.Feeling.HURT, session.player.global_position, 1.0 - session.health.current / HealthModel.MAX)


func _tell(what: Level.Feeling, at: Vector3 = Vector3.ZERO, strength: float = 1.0) -> void:
	if session.arena is Level:
		(session.arena as Level).feel(what, at, strength)

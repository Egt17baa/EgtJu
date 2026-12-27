class_name LineKeeper
extends Node
## In a place with a line that nobody crosses, it pushes the player back beyond it, softly, in every
## step of the story but the one that is about it.

## Where nobody goes any further.
const REACH: float = 6.0

var session: GameSession
var player: Player

var _line: Vector3 = Vector3.INF
var _way: Vector3 = Vector3.ZERO
var _is_pushing: bool = false


func _ready() -> void:
	set_physics_process(false)


func _physics_process(_delta: float) -> void:
	var over: float = Errand._flat(player.global_position - _line).dot(_way)
	if over > 0.0:
		_is_pushing = true
		var most: float = minf(player.base_speed, minf(player.speed_limit, player.ground_limit))
		player.tide = -_way * most * minf(over / REACH, 1.0)
	elif _is_pushing:
		_is_pushing = false
		player.tide = Vector3.ZERO


## If this place has one.
func watch() -> void:
	stop()
	var level: Level = session.arena as Level
	if level == null:
		return
	_line = level.point(&"line")
	var beyond: Vector3 = level.point(&"lever")
	if _line.is_finite() and beyond.is_finite():
		_way = Errand._flat(beyond - _line).normalized()
		set_physics_process(true)


func stop() -> void:
	set_physics_process(false)
	if _is_pushing:
		_is_pushing = false
		player.tide = Vector3.ZERO

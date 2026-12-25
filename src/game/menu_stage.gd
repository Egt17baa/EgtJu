class_name MenuStage
extends Node
## What is seen behind the menu: the robot before the heart of the reactor, with the vortex
## open over its glove and some pieces around it. It is the game itself, posing: nothing of it
## is left when the game begins.

## In the reactor, looking away from its heart.
const STAND: Vector3 = Vector3(0.0, 0.0, 9.0)
const YAW: float = PI
const PITCH: float = 0.05
const PIECES: Array[Debris.Kind] = [Debris.Kind.BARREL, Debris.Kind.SCRAP, Debris.Kind.BARREL, Debris.Kind.SCRAP]

var player: Player
var vortex: Vortex
var spawner: DebrisSpawner

var _pieces: Array[Debris] = []


## Call it with everything calm, and after whatever moves the player.
func enter() -> void:
	leave()
	player.look_yaw = YAW
	player.look_pitch = PITCH
	player.teleport(STAND)
	player.show_pointing(INF)
	for kind: Debris.Kind in PIECES:
		var piece: Debris = Debris.create(kind)
		piece.position = player.vortex_center() + Vector3(1.0, 0.0, 0.0).rotated(Vector3.UP, TAU * _pieces.size() / PIECES.size())
		spawner.add_child(piece)
		_pieces.append(piece)
	vortex.carry(_pieces)


## Before anybody plays. Its pieces are not for the game.
func leave() -> void:
	for piece: Debris in _pieces:
		if is_instance_valid(piece) and not piece.is_queued_for_deletion():
			piece.get_parent().remove_child(piece)
			piece.queue_free()
	_pieces.clear()

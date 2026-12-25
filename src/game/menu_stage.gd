class_name MenuStage
extends Node
## What is seen behind the menu: the robot in the light of the heart of the reactor, with the vortex
## open over its glove and some pieces around it. It is the game itself, posing: nothing of it
## is left when the game begins.

## In the reactor, with its heart at the side. The camera goes around the robot and never turns to that heart, which
## is half of what there is to draw in the room: see CampaignDirector.MENU_FROM.
const STAND: Vector3 = Vector3(0.0, 0.0, 12.0)
const YAW: float = 1.35
const PITCH: float = 0.05
## Of the picture: see Settings.view_share. The words are not part of it.
const VIEW_SHARE: float = 0.82
## Small ones: they pass between the robot and the camera.
const PIECES: Array[Debris.Kind] = [Debris.Kind.SCRAP, Debris.Kind.SCRAP]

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
	# None is left so near the player: it could hide the robot.
	spawner.restock()
	player.show_pointing(INF)
	for kind: Debris.Kind in PIECES:
		var piece: Debris = Debris.create(kind)
		piece.position = player.vortex_center() + Vector3(1.0, 0.0, 0.0).rotated(Vector3.UP, TAU * _pieces.size() / PIECES.size())
		spawner.add_child(piece)
		_pieces.append(piece)
	vortex.carry(_pieces)
	Settings.view_share = VIEW_SHARE


## Before anybody plays. Its pieces are not for the game.
func leave() -> void:
	Settings.view_share = 1.0
	for piece: Debris in _pieces:
		if is_instance_valid(piece) and not piece.is_queued_for_deletion():
			piece.get_parent().remove_child(piece)
			piece.queue_free()
	_pieces.clear()

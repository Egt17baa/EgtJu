class_name Dock
extends Level
## The maintenance dock: a small workshop. The bed of the robot is to the south, the door
## to the cargo deck to the north and the window, with the black hole, to the east.
## tools/assetlib/dock.py places and lights what is seen; the measures here follow it.

const HALF_X: float = 10.0
const HALF_Z: float = 7.5
const CEILING: float = 6.25
## How far one can walk from the middle, away from the walls.
const REACH: Vector2 = Vector2(8.4, 6.0)
## Where the robot slept. The game starts further from the wall, so that the camera fits, but
## not in the middle: the enemies need room to arrive away from the player.
const BED: Vector3 = Vector3(0.0, 0.0, 4.85)
## Lower than from the other places, so that it is seen through the window from all the room.
const HOLE: Vector3 = Vector3(0.78, 0.03, -0.58)


func _ready() -> void:
	bounds = AABB(Vector3(-REACH.x, -1.0, -REACH.y), Vector3(REACH.x * 2.0, 12.0, REACH.y * 2.0))
	_add_model("dock", 12.0, Vector3(1.0, 2.2, 0.0), Vector2(9.0, CEILING))
	_add_lights()
	add_child(SpaceSky.create_panes([PackedVector3Array([Vector3(HALF_X + 0.3, 1.0, -HALF_Z),
			Vector3(0.0, 0.0, HALF_Z * 2.0), Vector3(0.0, 3.2, 0.0)])], SpaceSky.create_material(HOLE)))
	_add_floor_and_limits()
	_add_solids_of_model()
	_add_markers()
	_add_shots()
	apply_quality(SettingsData.Quality.MEDIUM)


func _add_lights() -> void:
	# Through the window, but higher, so that the shadows are short.
	look.key.look_at_from_position(Vector3(SpaceSky.HOLE.x, 1.1, SpaceSky.HOLE.z), Vector3.ZERO)
	look.key.light_color = Color(1.0, 0.94, 0.84)
	look.key.light_energy = 1.2
	for x: float in [-5.0, 5.0] as Array[float]:
		look.add_lamp(Vector3(x, 5.4, 2.0), Color(1.0, 0.95, 0.88), 2.2, 14.0)


func _add_markers() -> void:
	start = _add_marker(Vector3(0.0, 0.0, 2.5), Vector3(0.0, 0.0, -6.0), "PlayerStart")
	_add_spawns([Vector2(1.2, -3.8), Vector2(6, 0), Vector2(-1.8, -2.6)], [Vector2(2.6, 1.6), Vector2(-1.9, 1.2),
			Vector2(6.6, 3.2), Vector2(4.6, -1.6), Vector2(-3.6, 3.8), Vector2(1.4, -2.0)])


func _add_shots() -> void:
	var bed: Vector3 = BED
	_add_stand([&"dock_window", &"dock_alarm", &"vega_wakes", &"vega_glove"], bed, Vector3.ZERO)
	_add_shot(&"dock_window", Vector3(-0.6, 2.0, 5.8), Vector3(9.0, 2.5, -0.9))
	_add_shot(&"dock_alarm", Vector3(-3.6, 2.6, -2.8), Vector3(0.4, 1.3, 6.0))
	_add_shot(&"vega_wakes", bed + Vector3(0.75, 1.55, -2.2), bed + Vector3(0.0, 1.35, 0.0))
	_add_shot(&"vega_glove", bed + Vector3(1.5, 1.2, -1.5), bed + Vector3(0.2, 1.05, 0.0))
	var door: Vector3 = Vector3(0.2, 0.0, -3.6)
	_add_stand([&"dock_door", &"dock_exit"], door, Vector3(0.2, 0.0, -7.0))
	_add_shot(&"dock_door", Vector3(2.6, 1.9, 1.6), Vector3(-0.4, 1.7, -7.0))
	_add_shot(&"dock_exit", door + Vector3(-1.2, 1.35, -2.0), door + Vector3(0.1, 1.35, 0.0))

extends TestLevel
## See TestLevel. A lane from the south to an opening in the north.

func _ready() -> void:
	bounds = AABB(Vector3(-24.0, -1.0, -30.0), Vector3(48.0, 15.0, 58.0))
	_add_world(Color(0.02, 0.02, 0.05), Color(0.9, 0.95, 1.0))
	_add_floor(Rect2(-26.0, -32.0, 52.0, 62.0))
	_add_floor_and_limits()
	_add_points({&"hangar_start": Vector2(0, 22), &"empty_pad": Vector2(-15, 14), &"board": Vector2(17, 21), &"gate_02": Vector2(-17, -4),
		&"container_to": Vector2(-17, 24), &"engine_half": Vector2(1, 8), &"hover_1": Vector2(15, 6), &"hover_2": Vector2(4, -2), &"ride_1": Vector2(-6, 0), &"ride_2": Vector2(4, -10), &"engine_to": Vector2(12, -3), &"line": Vector2(0, -14),
		&"lane": Vector2(0, -11), &"lever": Vector2(0, -28.5), &"limit": Vector2(0, -24.5), &"line_home": Vector2(0, -6),
		&"gate_00": Vector2(3, 25), &"still_star": Vector2(0, -90), &"ship": Vector2(9, -7)})
	_areas[&"hangar_south"] = _outline(Rect2(-24.0, -14.0, 48.0, 42.0))
	_add_load(&"container", Vector2(-8, 4), Vector3(2.4, 2.4, 5.0), Color(0.8, 0.45, 0.1))
	_add_load(&"engine", Vector2(17, 13), Vector3(1.8, 1.8, 3.0), Color(0.3, 0.35, 0.45))
	_add_block(Vector2(15, -8), Vector3(6, 4, 9), Color(0.75, 0.75, 0.8))
	_add_block(Vector2(-9, 12), Vector3(1.4, 1.2, 8))
	_add_block(Vector2(9, 15), Vector3(5, 2.4, 3))
	_add_block(Vector2(-12, -20), Vector3(5, 3, 5))
	_add_block(Vector2(10, -22), Vector3(4, 1.4, 6))
	_add_shot(&"hangar_mouth", Vector3(3, 3, 6), Vector3(0, 2, -30))
	_add_shot(&"hangar_ships", Vector3(-10, 5, 10), Vector3(15, 1, -8))
	_add_shot(&"hangar_vega", Vector3(3, 1.6, 18), Vector3(0, 1.2, 22))
	_add_shot(&"ship_seats", Vector3(10, 2, -6), Vector3(9, 1, -8))
	_add_stand([&"hangar_mouth", &"hangar_ships", &"hangar_vega"], Vector3(0, 0, 22), Vector3(0, 0, -20))
	_add_stand([&"ship_seats"], Vector3(9, 0, -2), Vector3(0, 0, -20))
	start = _add_marker(Vector3(0, 0, 22), Vector3(0, 0, -30), "PlayerStart")
	_add_spawns([], [Vector2(3, 17), Vector2(-3, 12), Vector2(4, 4), Vector2(-3, -2), Vector2(4, -10), Vector2(-5, -17), Vector2(3, -20)])


## Each one ends turned in its own way, whichever way it comes.
func tow_turn(_load: StringName, to: StringName) -> float:
	return {&"container_to": 0.0, &"engine_half": deg_to_rad(60.0), &"engine_to": deg_to_rad(-100.0)}.get(to, NAN)


func _change(id: StringName) -> void:
	match id:
		&"container_placed":
			_put_load(&"container", _points[&"container_to"])
		&"engine_half":
			_put_load(&"engine", _points[&"engine_half"], deg_to_rad(60.0))
		&"engine_on":
			_put_load(&"engine", Vector3(12, 1.0, -6), deg_to_rad(-100.0))
		&"engine_torn":
			_loads[&"engine"].hide()


func forget() -> void:
	super()
	_put_load(&"container", Vector3(-8, 0, 4))
	_put_load(&"engine", Vector3(17, 0, 13))
	_loads[&"engine"].show()

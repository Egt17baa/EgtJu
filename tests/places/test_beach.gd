extends TestLevel
## See TestLevel. Loose slabs with nothing between them, and little weight.

const WALK_SPEED: float = 8.0
const GRAVITY: float = 0.35
const SLABS: Dictionary[StringName, Rect2] = {
	&"lock": Rect2(-27.0, 16.0, 12.0, 12.0), &"out_a": Rect2(-27.0, -2.0, 11.0, 10.0), &"out_b": Rect2(-27.0, -24.0, 11.0, 12.0),
	&"rock": Rect2(-8.0, -30.0, 32.0, 48.0), &"ledge_1": Rect2(32.0, -14.0, 16.0, 18.0), &"ledge_2": Rect2(30.0, 12.0, 18.0, 16.0),
	&"back": Rect2(4.0, 28.0, 14.0, 12.0),
}

var _grounds: Array[Curve2D] = []


func _ready() -> void:
	bounds = AABB(Vector3(-27.0, -1.0, -30.0), Vector3(75.0, 15.0, 70.0))
	_add_world(Color(0.01, 0.01, 0.03), Color(1.0, 0.86, 0.66))
	for id: StringName in SLABS:
		var outline: PackedVector2Array = _outline(SLABS[id])
		_add_floor(SLABS[id].grow(1.0))
		_add_walls(_limits, outline)
		_grounds.append(_closed(outline))
	_areas[&"ledge_1"] = _outline(SLABS[&"ledge_1"])
	_areas[&"ledge_2"] = _outline(SLABS[&"ledge_2"])
	_areas[&"field"] = _outline(Rect2(-8.0, -18.0, 32.0, 36.0))
	_add_points({&"lock_out": Vector2(-21, 25), &"out_1": Vector2(-21, 18.5), &"in_1": Vector2(-21, 5), &"out_2": Vector2(-21, 1),
		&"in_2": Vector2(-21, -15), &"out_3": Vector2(-19, -21), &"in_3": Vector2(-3, -23), &"recorder": Vector2(4, -25), &"chairs": Vector2(8, -24),
		&"chairs_side": Vector2(13, -25), &"stones": Vector2(12, -20), &"field_start": Vector2(8, -8), &"guard_1": Vector2(0, 4),
		&"guard_2": Vector2(5, 4), &"guard_3": Vector2(10, 4), &"guard_4": Vector2(15, 4), &"back_1": Vector2(21, -4), &"land_1": Vector2(35, -5),
		&"back_2": Vector2(40, 1), &"land_2": Vector2(39, 15), &"back_3": Vector2(33, 22), &"land_3": Vector2(15, 33), &"back_4": Vector2(7, 34),
		&"land_4": Vector2(-20, 23), &"hole": Vector2(0, -200)})
	_add_block(Vector2(-2, -8), Vector3(3, 1.4, 3))
	_add_block(Vector2(18, 10), Vector3(3, 2, 4))
	_add_block(Vector2(44, -9), Vector3(3, 2, 3))
	_add_shot(&"beach_airlock", Vector3(-19, 2, 20), Vector3(-21, 1.2, 26))
	_add_shot(&"beach_wide", Vector3(-24, 6, 27), Vector3(0, 0, -30))
	_add_shot(&"beach_plate", Vector3(12, 1.4, -19), Vector3(12, 0.4, -21))
	_add_shot(&"beach_salute", Vector3(8, 2.6, -11), Vector3(6, 1, 4))
	_add_stand([&"beach_airlock", &"beach_wide"], Vector3(-21, 0, 25), Vector3(-21, 0, 0))
	_add_stand([&"beach_plate"], Vector3(12, 0, -20), Vector3(12, 0, -30))
	_add_stand([&"beach_salute"], Vector3(8, 0, -8), Vector3(6, 0, 4))
	start = _add_marker(Vector3(8, 0, 12), Vector3(8, 0, -40), "PlayerStart")
	_add_spawns([], [Vector2(3, 9), Vector2(12, 8), Vector2(4, -4), Vector2(14, -6), Vector2(1, -14), Vector2(18, -14)])


func _limit_distance(ground: Vector2) -> float:
	var best: float = -INF
	for outline: Curve2D in _grounds:
		best = maxf(best, _distance_in(outline, ground))
	return best

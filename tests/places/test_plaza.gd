extends TestLevel
## See TestLevel. A street with doors at both sides, and a square with a tree.

const HIVE_DOOR: Vector3 = Vector3(-8.0, 1.0, -10.0)
const HOME: Vector3 = Vector3(18.0, 1.3, -5.0)
const HOME_OUT: Vector3 = Vector3(14.0, 1.6, -5.0)
const BEDS: Array[StringName] = [&"flowers_1", &"flowers_2", &"flowers_3", &"flowers_4", &"flowers_5", &"flowers_6"]

var bees: BeeCloud = BeeCloud.new()
var marked: Array[StringName] = []
var dripping: Node3D


func mark_flowers(ids: Array[StringName]) -> void:
	marked = ids


func forget() -> void:
	super()
	bees.reset(_bee_places())


func _change(id: StringName) -> void:
	match id:
		&"open_41":
			bees.move_group(0, HOME_OUT)
		&"bees_home":
			for group: int in 7:
				bees.join(group)
			bees.enter(HIVE_DOOR)


## As the real one: who drips, or null.
func set_dripping(who: Node3D) -> void:
	dripping = who


func _bee_places() -> PackedVector3Array:
	var places: PackedVector3Array = [HOME]
	for bed: StringName in BEDS:
		places.append(_points[bed] + Vector3.UP * 0.8)
	return places


func _ready() -> void:
	bounds = AABB(Vector3(-20.0, -1.0, -30.0), Vector3(40.0, 15.0, 60.0))
	_add_world(Color(0.55, 0.7, 0.95), Color(1.0, 0.93, 0.8))
	_add_floor(Rect2(-22.0, -32.0, 44.0, 64.0))
	_add_floor_and_limits()
	_add_points({&"plaza_start": Vector2(0, 27), &"blanket": Vector2(-5, 21), &"odile_door": Vector2(-15, 14), &"lito_door": Vector2(15, 12),
		&"nela_door": Vector2(-14, -3), &"door_41": Vector2(14, -5), &"flowers_1": Vector2(-6, 8), &"flowers_2": Vector2(16, 3),
		&"flowers_3": Vector2(-16, 6), &"flowers_4": Vector2(4, -14), &"flowers_5": Vector2(-15, -14), &"flowers_6": Vector2(14, -16),
		&"hive": Vector2(-7, -9), &"lemon_tree": Vector2(-3, -6), &"guard_a": Vector2(-17, 24), &"guard_b": Vector2(17, 24),
		&"guard_c": Vector2(17, -24), &"airlock": Vector2(0, -26), &"airlock_guard": Vector2(1, -21), &"airlock_aside": Vector2(9, -23)})
	_points[&"bed"] = Vector3(17.0, 0.7, -7.0)
	_points[&"socket"] = Vector3(18.0, 1.3, -5.0)
	_points[&"message"] = Vector3(17.0, 1.7, -3.5)
	_add_block(Vector2(0, -1), Vector3(3.6, 1.2, 3.6), Color(0.3, 0.55, 0.3))
	_add_block(Vector2(9, 18), Vector3(3, 3, 3))
	_add_block(Vector2(-7, -20), Vector3(6, 2.6, 2))
	_add_shot(&"plaza_street_view", Vector3(0, 4, 29), Vector3(0, 1, 0))
	_add_shot(&"plaza_speaker", Vector3(-3, 1.8, 24), Vector3(-5, 1, 20))
	_add_shot(&"plaza_light", Vector3(8, 2, 2), Vector3(16, 2, -6))
	_add_shot(&"house_41", Vector3(12, 1.8, -5), Vector3(17, 1.2, -5))
	_add_stand([&"plaza_street_view", &"plaza_speaker"], Vector3(0, 0, 27), Vector3(0, 0, 0))
	_add_stand([&"plaza_light", &"house_41"], Vector3(11, 0, -5), Vector3(20, 0, -5))
	start = _add_marker(Vector3(0, 0, 27), Vector3(0, 0, 0), "PlayerStart")
	_add_spawns([], [Vector2(3, 18), Vector2(-3, 15), Vector2(6, 8), Vector2(-8, 0), Vector2(8, -10), Vector2(-3, -15), Vector2(5, -22)])
	add_child(bees)
	for at: Vector3 in _bee_places():
		bees.add_group(10, at)

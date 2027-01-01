extends TestCase
## What the place is stocked with costs the same in each tick, instead of a lot in some of them.

## It counts what it is asked in each tick.
class AskedPlace extends Place:
	var asked: int = 0
	var searched: int = 0

	func is_inside(point: Vector3) -> bool:
		asked += 1
		return super(point)

	func random_point(rng: RandomNumberGenerator, margin: float, _clearance: float = OBSTACLE_CLEARANCE) -> Vector3:
		searched += 1
		return Vector3(rng.randf_range(-30.0 + margin, 30.0 - margin), 0.0, rng.randf_range(-30.0 + margin, 30.0 - margin))


var _root: Node3D
var _place: AskedPlace
var _spawner: DebrisSpawner


func test_they_are_looked_at_in_turns() -> void:
	await _setup()
	var most: int = 0
	var all: int = 0
	for i: int in 60:
		_place.asked = 0
		await tree.physics_frame
		most = maxi(most, _place.asked)
		all += _place.asked
	var count: int = _spawner.get_child_count()
	check_eq(count, DebrisSpawner.MAX_COUNT)
	check(most <= 2, "%d in one tick" % most)
	check(all >= count and all <= count * 3, "each one twice in a second: %d" % all)
	_teardown()


func test_the_lost_comes_back_as_soon_as_before() -> void:
	await _setup()
	var piece: Debris = _spawner.get_child(20)
	piece.freeze = true
	piece.global_position = Vector3(0, -5, 0)
	await _ticks(roundi(DebrisSpawner.LOST_SECONDS * 60.0) - 40)
	check(is_instance_valid(piece), "not at once")
	await _ticks(90)
	check(not is_instance_valid(piece), "another one instead of it")
	await _ticks(100)
	check_eq(_spawner.get_child_count(), DebrisSpawner.MAX_COUNT)
	_teardown()


## A dozen at once would be noticed.
func test_what_is_missing_comes_one_by_one() -> void:
	await _setup()
	for i: int in 12:
		_spawner.get_child(i).queue_free()
	await _ticks(1)
	var most: int = 0
	for i: int in 60 * 3:
		var had: int = _spawner.get_child_count()
		await tree.physics_frame
		most = maxi(most, _spawner.get_child_count() - had)
	check_eq(most, 1, "in one tick")
	check_eq(_spawner.get_child_count(), DebrisSpawner.MAX_COUNT)
	_teardown()


func _setup() -> void:
	_root = Node3D.new()
	_place = AskedPlace.new()
	_root.add_child(_place)
	var player: Player = Player.new()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	_root.add_child(player)
	_spawner = DebrisSpawner.new()
	_spawner.arena = _place
	_spawner.player = player
	_root.add_child(_spawner)
	tree.root.add_child(_root)
	for piece: Debris in _spawner.get_children():
		piece.gravity_scale = 0.0
	await _ticks(2)


func _ticks(count: int) -> void:
	for i: int in count:
		await tree.physics_frame


func _teardown() -> void:
	_root.free()

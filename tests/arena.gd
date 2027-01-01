class_name Arena
extends Place
## A flat room with some boxes, for the tests that need a place but not a level: always
## the same, whatever happens to the levels. The floor is at y = 0, centered on the origin.

const HALF_SIZE: float = 30.0
const WALL_HEIGHT: float = 30.0

## Top view of each obstacle, with x and z.
var _footprints: Array[Rect2] = []


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	environment = Environment.new()
	_add_collider(Vector3(0, -1, 0), Vector3(HALF_SIZE * 2.0 + 4.0, 2.0, HALF_SIZE * 2.0 + 4.0), Level.LAYER_WORLD)
	for side: int in 4:
		var turned: Basis = Basis(Vector3.UP, side * PI / 2.0)
		_add_collider(turned * Vector3(0, WALL_HEIGHT / 2.0, -HALF_SIZE - 1.0),
				(turned * Vector3(HALF_SIZE * 2.0 + 4.0, WALL_HEIGHT, 2.0)).abs(), Level.LAYER_BARRIER)
	# Off the main axes, to have room to run. One goes above the shoulder of the player, set back.
	_add_obstacle(Vector2(-19, -18), Vector3(7, 2.4, 5))
	_add_collider(Vector3(-19, 3.0, -18), Vector3(4.4, 1.2, 2.4), Level.LAYER_WORLD)
	for at: Vector2 in [Vector2(17, -20), Vector2(21.5, -20), Vector2(-21, 13)] as Array[Vector2]:
		_add_obstacle(at, Vector3(3.2, 1.9, 2.8))
	_add_obstacle(Vector2(20, 9), Vector3(1.4, 1.2, 12))
	_add_obstacle(Vector2(-13, 21), Vector3(11, 1.2, 1.4))
	_add_obstacle(Vector2(-20, -7), Vector3(1.4, 1.2, 8))
	_add_obstacle(Vector2(16, 19), Vector3(4, 2.4, 4))
	_add_obstacle(Vector2(11, -13), Vector3(2, 1.3, 2))
	_add_obstacle(Vector2(-10, 11), Vector3(2, 1.3, 2))


## Takes a game that is already loaded there, whatever level it starts in.
static func enter(session: GameSession) -> void:
	var room: Arena = Arena.new()
	var world: Node = session.arena.get_parent()
	var index: int = session.arena.get_index()
	var old: Place = session.arena
	world.remove_child(old)
	old.free()
	world.add_child(room)
	world.move_child(room, index)
	session.arena = room
	session.spawner.arena = room
	session.set("_ground", null)
	session.set("_guardian_ground", null)
	session.set("_boss_ground", null)


func random_point(rng: RandomNumberGenerator, margin: float, clearance: float = OBSTACLE_CLEARANCE) -> Vector3:
	var limit: float = maxf(HALF_SIZE - margin, 0.0)
	for attempt: int in 32:
		var point: Vector2 = Vector2(rng.randf_range(-limit, limit), rng.randf_range(-limit, limit))
		if not _footprints.any(func(footprint: Rect2) -> bool: return footprint.grow(clearance).has_point(point)):
			return Vector3(point.x, 0.0, point.y)
	# The center is always free.
	return Vector3.ZERO


func is_inside(point: Vector3) -> bool:
	return point.y > -0.5 and absf(point.x) < HALF_SIZE and absf(point.z) < HALF_SIZE


func _add_obstacle(at: Vector2, size: Vector3) -> void:
	_add_collider(Vector3(at.x, size.y / 2.0, at.y), size, Level.LAYER_WORLD)
	_footprints.append(Rect2(at.x - size.x / 2.0, at.y - size.z / 2.0, size.x, size.z))


func _add_collider(center: Vector3, size: Vector3, layer: int) -> void:
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = box
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.position = center
	body.add_child(collider)
	add_child(body)

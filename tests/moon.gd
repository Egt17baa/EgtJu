class_name TestMoon
extends Place
## A place with nothing of a station: open sky, ground that goes up and down, and low
## gravity. For the tests of what the rules may not take for granted.

const HALF_SIZE: float = 32.0
const HILLS: float = 1.6
const START: Vector3 = Vector3(0, 0, 10)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	environment = Environment.new()
	climb = 0.6
	var faces: PackedVector3Array = []
	var last: int = int(HALF_SIZE) + 2
	for x: int in range(-last, last, 2):
		for z: int in range(-last, last, 2):
			var corners: Array[Vector3] = []
			for corner: Vector2 in [Vector2(x, z), Vector2(x + 2, z), Vector2(x + 2, z + 2), Vector2(x, z + 2)] as Array[Vector2]:
				corners.append(Vector3(corner.x, floor_height(Vector3(corner.x, 0, corner.y)), corner.y))
			for i: int in [0, 1, 2, 0, 2, 3] as Array[int]:
				faces.append(corners[i])
	var shape: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	_add(shape, Vector3.ZERO, Level.LAYER_WORLD)
	for side: int in 4:
		var wall: BoxShape3D = BoxShape3D.new()
		var turned: Basis = Basis(Vector3.UP, side * PI / 2.0)
		wall.size = (turned * Vector3(HALF_SIZE * 2.0 + 4.0, 80.0, 2.0)).abs()
		_add(wall, turned * Vector3(0, 0, -HALF_SIZE - 1.0), Level.LAYER_BARRIER)


func player_start() -> Transform3D:
	return Transform3D(Basis.IDENTITY, START + Vector3.UP * floor_height(START))


func floor_height(at: Vector3) -> float:
	return HILLS * sin(at.x * 0.17) * cos(at.z * 0.14)


func random_point(rng: RandomNumberGenerator, margin: float, _clearance: float = OBSTACLE_CLEARANCE) -> Vector3:
	var most: float = HALF_SIZE - margin
	var at: Vector3 = Vector3(rng.randf_range(-most, most), 0.0, rng.randf_range(-most, most))
	at.y = floor_height(at)
	return at


func is_inside(point: Vector3) -> bool:
	return absf(point.x) < HALF_SIZE and absf(point.z) < HALF_SIZE and point.y > floor_height(point) - 1.0


func _add(shape: Shape3D, at: Vector3, layer: int) -> void:
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = shape
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.position = at
	body.add_child(collider)
	add_child(body)

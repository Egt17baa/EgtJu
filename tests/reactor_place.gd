class_name ReactorPlace
extends Place
## The reactor room as the place of the game, for the tests of the enemies: they have to
## find their way among real obstacles.

var level: Reactor = Reactor.new()


func _ready() -> void:
	add_child(level)
	environment = level.look.environment


func player_start() -> Transform3D:
	return level.player_start.global_transform


func random_point(rng: RandomNumberGenerator, _margin: float,
		clearance: float = Place.OBSTACLE_CLEARANCE) -> Vector3:
	var point: Vector3 = player_start().origin
	for attempt: int in 32:
		var tried: Vector3 = Vector3(rng.randf_range(-27, 27), 0.1, rng.randf_range(-1, 27))
		var is_free: bool = true
		for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK] as Array[Vector3]:
			is_free = is_free and level.is_inside(tried + side * clearance)
		if is_free:
			point = Vector3(tried.x, 0.0, tried.z)
			break
	return point


func shot(id: StringName) -> Transform3D:
	return level.shot(id)


func apply_quality(quality: SettingsData.Quality) -> void:
	level.apply_quality([&"low", &"medium", &"high"][quality])


## Takes the game there. Call it with the game loaded.
static func enter(session: GameSession) -> void:
	var place: ReactorPlace = ReactorPlace.new()
	var world: Node = session.arena.get_parent()
	var index: int = session.arena.get_index()
	var old: Place = session.arena
	world.remove_child(old)
	old.free()
	world.add_child(place)
	world.move_child(place, index)
	session.arena = place
	session.spawner.arena = place
	session.set("_ground", null)
	session.set("_guardian_ground", null)

extends TestCase
## What every level of the campaign has to be: with room for everybody, without traps,
## with the shots of the story and light enough for a phone.

const PLAYABLE: Array[StringName] = [&"reactor"]
## The scene has to leave room for the characters: the budget of a view is 300 and 500,000.
const MAX_SURFACES: int = 100
const MAX_TRIANGLES: int = 340_000
const LOW_TRIANGLES: float = 0.85
## Of the sentinels, which are the widest enemies that walk.
const ENEMY_RADIUS: float = 1.7
## Views of the game that are tried in each level, and how many of them can hide the player.
const VIEWS: int = 1500
const MOST_HIDDEN: float = 0.01
const MOST_CLOSE: float = 0.04
## A layer of its own for what is seen.
const LAYER_VISIBLE: int = 1 << 20

var _level: Level


func test_has_places_for_everybody() -> void:
	for title: StringName in PLAYABLE:
		await _setup(title)
		var enemies: int = 3 if title == &"dock" else 6
		check(_level.enemy_spawns.size() >= enemies, "%s: enemies have places" % title)
		check(_level.debris_spawns.size() >= 6, "%s: debris has places" % title)
		check(not _hits_solid(_level.player_start().origin, Level.BODY_RADIUS), "%s: the player starts free" % title)
		for marker: Marker3D in _level.enemy_spawns:
			check(not _hits_solid(marker.position, ENEMY_RADIUS), "%s: a sentinel fits at %s" % [title, marker.position])
			check(_level.can_reach(_ground(marker.position)), "%s: %s can be reached" % [title, marker.position])
		for marker: Marker3D in _level.debris_spawns:
			check(not _hits_solid(marker.position, Level.BODY_RADIUS), "%s: %s is free" % [title, marker.position])
			check(_level.can_reach(_ground(marker.position)), "%s: %s can be reached" % [title, marker.position])
		_teardown()


func test_random_points_are_free_and_can_be_reached() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4
	for title: StringName in PLAYABLE:
		await _setup(title)
		var bad: int = 0
		for i: int in 300:
			var point: Vector3 = _level.random_point(rng, 1.0)
			if _hits_solid(point, Level.BODY_RADIUS) or not _level.can_reach(_ground(point)):
				bad += 1
		check_eq(bad, 0, "%s: random points" % title)
		_teardown()


func test_nobody_leaves() -> void:
	for title: StringName in PLAYABLE:
		await _setup(title)
		var player: Player = Player.new()
		_level.add_child(player)
		for i: int in 8:
			player.teleport(_level.player_start().origin)
			player.look_yaw = TAU * i / 8.0
			player.intent.move = Vector2(0, 1)
			var before: Vector3 = Vector3.INF
			for tick: int in 540:
				await tree.physics_frame
				if tick % 60 == 59:
					if player.position.distance_to(before) < 0.05:
						break
					before = player.position
			var at: Vector3 = player.position
			check(_level.edge_distance(_ground(at)) > 0.0 and absf(at.y) < 0.2,
					"%s: still on the floor going to %d degrees: %s" % [title, i * 45, at])
			# Something has stopped them: the edge or a cover.
			check(minf(_level.edge_distance(_ground(at)), _level.obstacle_distance(_ground(at))) < 0.6,
					"%s: stopped by nothing at %s" % [title, at])
		_teardown()


## Against the visible mesh, not against the colliders that are meant to follow it.
func test_neither_the_player_nor_the_camera_go_into_things() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	for title: StringName in PLAYABLE:
		rng.seed = 9
		await _setup(title)
		_add_visible()
		await tree.physics_frame
		await tree.physics_frame
		var space: PhysicsDirectSpaceState3D = _level.get_world_3d().direct_space_state
		var body: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		var capsule: CapsuleShape3D = CapsuleShape3D.new()
		capsule.radius = 0.35
		capsule.height = 1.5
		body.shape = capsule
		body.collision_mask = LAYER_VISIBLE
		var player: Player = Player.new()
		_level.add_child(player)
		var rig: CameraRig = CameraRig.new()
		rig.target = player
		_level.add_child(rig)
		var inside: PackedVector3Array = []
		var hidden: int = 0
		# The camera is on the shoulder: they fill the screen.
		var shortest: int = 0
		var tried: int = 0
		while tried < VIEWS:
			var feet: Vector3 = Vector3(rng.randf_range(_level.bounds.position.x, _level.bounds.end.x), 0.0,
					rng.randf_range(_level.bounds.position.z, _level.bounds.end.z))
			if _level.edge_distance(_ground(feet)) < 0.4 or _level.obstacle_distance(_ground(feet)) < 0.4:
				continue
			tried += 1
			body.transform.origin = feet + Vector3.UP * 0.95
			if not space.intersect_shape(body, 1).is_empty():
				inside.append(feet)
			player.look_yaw = rng.randf_range(-PI, PI)
			player.look_pitch = rng.randf_range(Player.MIN_PITCH, Player.MAX_PITCH)
			# The camera goes straight to its place.
			player.teleport(feet)
			var eye: Vector3 = rig.camera.global_position
			shortest += 1 if eye.distance_to(CameraRig.aim_origin(player)) < 1.0 else 0
			if _is_hidden(space, feet, Basis(Vector3.UP, player.look_yaw).x, eye):
				hidden += 1
		check_eq(inside.size(), 0, "%s: the player is inside something at %s" % [title, inside.slice(0, 5)])
		check(hidden <= VIEWS * MOST_HIDDEN, "%s: %d views of %d do not see the player" % [title, hidden, VIEWS])
		check(shortest <= VIEWS * MOST_CLOSE, "%s: %d views of %d are too close" % [title, shortest, VIEWS])
		_teardown()


## What stops the camera also stops the scrap: wherever a piece lands, the glove takes it.
func test_scrap_never_rests_out_of_reach() -> void:
	const GLOVE_HEIGHT: float = 1.0
	for title: StringName in PLAYABLE:
		await _setup(title)
		var space: PhysicsDirectSpaceState3D = _level.get_world_3d().direct_space_state
		var spots: Array[Vector2] = []
		for x: int in range(floori(_level.bounds.position.x), ceili(_level.bounds.end.x)):
			for z: int in range(floori(_level.bounds.position.z), ceili(_level.bounds.end.z)):
				var above: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
				above.position = Vector3(x, 13.5, z)
				above.collision_mask = Level.LAYER_BARRIER
				if _level.edge_distance(Vector2(x, z)) > 0.2 and space.intersect_point(above, 1).is_empty():
					spots.append(Vector2(x, z))
		var stands: Array[Vector2] = spots.filter(func(spot: Vector2) -> bool: return _level.can_reach(spot))
		var lost: PackedVector3Array = []
		for spot: Vector2 in spots:
			var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
					Vector3(spot.x, 13.5, spot.y), Vector3(spot.x, -0.5, spot.y), Debris.LOOSE_MASK & ~Debris.LAYER_DEBRIS)
			var hit: Dictionary = space.intersect_ray(query)
			if hit.is_empty() or (hit["normal"] as Vector3).y < 0.5:
				continue
			var at: Vector3 = hit["position"]
			if not stands.any(func(stand: Vector2) -> bool:
					return at.distance_to(Vector3(stand.x, GLOVE_HEIGHT, stand.y)) < Vortex.PULL_RADIUS - 1.0):
				lost.append(at)
		check(stands.size() > spots.size() / 2, "%s: most of the floor can be reached" % title)
		check_eq(lost.size(), 0, "%s: scrap would be lost at %s" % [title, lost.slice(0, 5)])
		_teardown()


## Launched everywhere, against everything: none goes through a wall nor stays where it is lost.
func test_scrap_does_not_get_out() -> void:
	const PIECES: int = 160
	const TICKS: int = 540
	const GLOVE_HEIGHT: float = 1.0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	for title: StringName in PLAYABLE:
		rng.seed = 12
		await _setup(title)
		var pieces: Array[Debris] = []
		for i: int in PIECES:
			var piece: Debris = Debris.create((i % Debris.Kind.size()) as Debris.Kind)
			_level.add_child(piece)
			piece.launch(Transform3D(Basis.IDENTITY, _level.random_point(rng, 1.5, 1.5) + Vector3.UP * 1.4),
					Vector3.FORWARD.rotated(Vector3.RIGHT, rng.randf_range(-0.2, 1.2)).rotated(
					Vector3.UP, rng.randf_range(-PI, PI)), 1.0)
			pieces.append(piece)
		for tick: int in TICKS:
			await tree.physics_frame
		var lost: PackedVector3Array = []
		for piece: Debris in pieces:
			if not is_instance_valid(piece):
				continue
			var at: Vector3 = piece.global_position
			if at.y < -0.2 or at.y + GLOVE_HEIGHT > Vortex.PULL_RADIUS or _level.edge_distance(_ground(at)) < -0.1:
				lost.append(at)
		check_eq(lost.size(), 0, "%s: scrap is lost at %s" % [title, lost.slice(0, 6)])
		_teardown()


func test_keeps_to_its_budget() -> void:
	for title: StringName in PLAYABLE:
		await _setup(title)
		var surfaces: int = 0
		_level.apply_quality(SettingsData.Quality.MEDIUM)
		var all: int = TriangleCount.whole(_level)
		_level.apply_quality(SettingsData.Quality.LOW)
		var low: int = TriangleCount.whole(_level)
		for node: Node in _level.find_children("*", "MeshInstance3D", true, false):
			surfaces += (node as MeshInstance3D).mesh.get_surface_count()
		check(surfaces <= MAX_SURFACES, "%s: %d surfaces" % [title, surfaces])
		check(all <= MAX_TRIANGLES, "%s: %d triangles" % [title, all])
		check(low <= all * LOW_TRIANGLES, "%s: %d triangles in low, of %d" % [title, low, all])
		_teardown()


func test_low_quality_is_cheaper() -> void:
	await _setup(&"reactor")
	_level.apply_quality(SettingsData.Quality.LOW)
	check(not _level.look.key.shadow_enabled and not _level.look.environment.glow_enabled, "no shadows nor glow in low")
	_level.apply_quality(SettingsData.Quality.MEDIUM)
	check(_level.look.key.shadow_enabled and _level.look.environment.glow_enabled, "both in medium")
	check(not _level.look.environment.volumetric_fog_enabled, "no volumetric fog in medium")
	_teardown()


func test_a_level_leaves_the_memory_when_it_goes() -> void:
	Level.load_ahead("reactor")
	await _setup(&"reactor")
	var surroundings: String = "res://assets/godot_tps_demo/reactor/surroundings.hdr"
	check(ResourceLoader.has_cached(surroundings), "it is there while it is used")
	_teardown()
	await tree.process_frame
	check(not ResourceLoader.has_cached(surroundings), "it is not kept")


## If none of five points of the body can be seen.
func _is_hidden(space: PhysicsDirectSpaceState3D, feet: Vector3, right: Vector3, eye: Vector3) -> bool:
	for point: Vector3 in [Vector3.UP * 1.6, Vector3.UP * 1.3 + right * 0.3, Vector3.UP * 1.3 - right * 0.3,
			Vector3.UP * 0.9, Vector3.UP * 0.4] as Array[Vector3]:
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(feet + point, eye, LAYER_VISIBLE)
		if space.intersect_ray(ray).is_empty():
			return false
	return true


## What is seen of the room, without its floor, as a body.
func _add_visible() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = LAYER_VISIBLE
	body.collision_mask = 0
	for node: Node in _level.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		var material: Material = part.mesh.surface_get_material(0)
		if not part.is_visible_in_tree() or material == null or material.resource_name.is_empty() \
				or material.resource_name.ends_with(Look.FLOOR_MARK):
			continue
		var shape: ConcavePolygonShape3D = part.mesh.create_trimesh_shape()
		shape.backface_collision = true
		var collider: CollisionShape3D = CollisionShape3D.new()
		collider.shape = shape
		collider.transform = part.global_transform
		body.add_child(collider)
	_level.add_child(body)


func _hits_solid(at: Vector3, radius: float) -> bool:
	var cylinder: CylinderShape3D = CylinderShape3D.new()
	cylinder.radius = radius
	cylinder.height = 1.6
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = cylinder
	query.transform.origin = at + Vector3.UP * 0.95
	query.collision_mask = Level.LAYER_WORLD | Level.LAYER_BARRIER
	for hit: Dictionary in _level.get_world_3d().direct_space_state.intersect_shape(query):
		# Not what another test left behind if it ran out of time.
		if _level.is_ancestor_of(hit["collider"] as Node):
			return true
	return false


func _ground(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func _setup(title: StringName) -> void:
	check_eq(title, &"reactor", "the only one for now")
	_level = Reactor.new()
	tree.root.add_child(_level)
	await tree.physics_frame
	await tree.physics_frame


func _teardown() -> void:
	_level.free()

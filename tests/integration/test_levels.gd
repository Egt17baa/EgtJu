extends TestCase
## What every level of the campaign has to be: with room for everybody, without traps,
## with the shots of the story and light enough for a phone.

const PLAYABLE: Array[StringName] = [&"dock", &"cargo_deck", &"reactor", &"hangar", &"yard", &"plaza", &"beach"]
## The scene has to leave room for the characters: the budget of a view is 300 and 500,000.
const MAX_SURFACES: int = 100
const MAX_TRIANGLES: int = 340_000
const LOW_TRIANGLES: float = 0.9
## Of the sentinels, which are the widest enemies that walk.
const ENEMY_RADIUS: float = 1.7
## Views of the game that are tried in each level, and how many of them can hide the player.
const VIEWS: int = 1500
const MOST_HIDDEN: float = 0.01
## The same for the views in which the player is out of the picture, from up in a column.
const MOST_GONE: float = 0.03
const MOST_CLOSE: float = 0.04
## Of all the surface of a level, how much its lines of light can have.
const MOST_NEON: float = 0.05
const RAYS: int = 20_000
## More than from one corner of the farthest sky to the opposite one.
const SIGHT: float = 800.0
## A layer of its own for what is seen.
const LAYER_VISIBLE: int = 1 << 20
## Nearer to the camera than this, the leaves have vanished by half: see leaves.gdshader.
const LEAVES_VANISH: float = 1.1

var _level: Level
## What is seen of the leaves, which do not hide the player from as near as that.
var _leaves: StaticBody3D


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


## The hangar is the largest place: there is room for more, and they come from everywhere.
func test_the_hangar_is_larger_than_the_reactor() -> void:
	const MORE: float = 1.6
	const SECTORS: int = 8
	await _setup(&"reactor")
	var walkers: int = _free_places(Walker.CLEARANCE)
	var boss: int = _free_places(Miniboss.BOSS_CLEARANCE)
	_teardown()
	await _setup(&"hangar")
	check(_level is Hangar, "it is the hangar")
	var wide: int = _free_places(Walker.CLEARANCE)
	var widest: int = _free_places(Miniboss.BOSS_CLEARANCE)
	print("free places, reactor and hangar: walkers %d and %d, the miniboss %d and %d" % [walkers, wide, boss, widest])
	check(wide >= walkers * MORE, "walkers: %d places, and %d in the reactor" % [wide, walkers])
	check(widest >= boss, "the miniboss: %d places, and %d in the reactor" % [widest, boss])
	check(_level.enemy_spawns.size() >= 10, "%d places for enemies" % _level.enemy_spawns.size())
	var middle: Vector2 = _ground(_level.bounds.get_center())
	var sectors: Dictionary[int, bool] = {}
	for marker: Marker3D in _level.enemy_spawns:
		sectors[posmod(floori((_ground(marker.position) - middle).angle() / TAU * SECTORS), SECTORS)] = true
	check(sectors.size() >= SECTORS - 1, "all around: in %d of %d sectors" % [sectors.size(), SECTORS])
	_teardown()


## Under the ship that stands on its legs one walks, fights and sees.
func test_one_goes_under_the_hauler() -> void:
	await _setup(&"hangar")
	var under: Vector3 = Vector3(Hangar.HAULER.x, 0.0, Hangar.HAULER.y)
	check(not _hits_solid(under, Miniboss.BOSS_CLEARANCE), "there is room")
	check(_level.can_reach(_ground(under)), "it can be reached")
	check(_level.is_inside(under + Vector3.UP), "scrap can be there")
	check(not _level.is_inside(under + Vector3.UP * 6.0), "but not inside of the ship")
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


## Held up by a column they see over what the floor never does, and their camera goes back into it: the ships, the arches.
func test_the_camera_sees_who_floats() -> void:
	const MANY: int = 3000
	const STEPS: Dictionary[StringName, Array] = {&"hangar": [&"", &"hangar_ready"], &"cargo_deck": [&""]}
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	for title: StringName in STEPS:
		await _setup(title)
		# Not what goes by: the crane and what hangs from it.
		for part: Node in _level.find_children("crane*", "MeshInstance3D", true, false):
			(part as MeshInstance3D).visible = false
		_add_visible()
		await tree.physics_frame
		await tree.physics_frame
		var space: PhysicsDirectSpaceState3D = _level.get_world_3d().direct_space_state
		var body: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		var capsule: CapsuleShape3D = CapsuleShape3D.new()
		capsule.radius = 0.4
		capsule.height = 1.8
		body.shape = capsule
		body.collision_mask = Level.LAYER_WORLD | Level.LAYER_BARRIER
		var player: Player = Player.new()
		_level.add_child(player)
		var rig: CameraRig = CameraRig.new()
		rig.target = player
		_level.add_child(rig)
		for step: StringName in STEPS[title] as Array:
			for zone: Dictionary in _level.gravity(step):
				if zone["kind"] == GravityField.Kind.HEAVY:
					continue
				var column: GravityZone = GravityZone.new(zone["kind"] as GravityField.Kind, zone["radius"] as float, zone["height"] as float)
				var hold: float = column.hold()
				column.free()
				rng.seed = 9
				var hidden: int = 0
				var gone: int = 0
				var tried: int = 0
				while tried < MANY:
					var aside: Vector2 = Vector2.from_angle(rng.randf_range(-PI, PI)) * (zone["radius"] as float) * sqrt(rng.randf())
					# Half of them on their way up.
					var feet: Vector3 = (zone["at"] as Vector3) + Vector3(aside.x, hold * (1.0 if tried % 2 == 0 else rng.randf()), aside.y)
					body.transform.origin = feet + Vector3.UP * 0.95
					if not space.intersect_shape(body, 1).is_empty():
						continue
					tried += 1
					player.look_yaw = rng.randf_range(-PI, PI)
					player.look_pitch = rng.randf_range(Player.MIN_PITCH, Player.MAX_PITCH)
					player.teleport(feet)
					var right: Vector3 = Basis(Vector3.UP, player.look_yaw).x
					if _is_covered(space, feet, right, rig.camera.global_position):
						hidden += 1
					if not _body_points(right).any(func(point: Vector3) -> bool: return rig.camera.is_position_in_frustum(feet + point)):
						gone += 1
				check(hidden <= MANY * MOST_HIDDEN, "%s: from the column at %s, %d views of %d do not see the player" % [title, zone["at"], hidden, MANY])
				check(gone <= MANY * MOST_GONE, "%s: from the column at %s, the player is out of %d views of %d" % [title, zone["at"], gone, MANY])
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


## Heaped at a joint of its invisible walls, where the ground also has several, and everywhere: neither lets anything
## through, nor keeps it up in the wedge between two of them.
func test_scrap_does_not_get_out_by_a_joint() -> void:
	const PIECES: int = 160
	const TICKS: int = 540
	const JOINT_AT: Vector2 = Vector2(17.0, -19.0)
	const NEAR: float = 9.0
	const HIGHEST: float = 9.0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	await _setup(&"beach")
	for turn: int in 12:
		var reach: float = NEAR if turn < 8 else INF
		rng.seed = turn if turn < 8 else turn + 24
		var pieces: Array[Debris] = []
		while pieces.size() < PIECES:
			var spot: Vector3 = _level.random_point(rng, 1.5, 1.5)
			if _ground(spot).distance_to(JOINT_AT) >= reach:
				continue
			var piece: Debris = Debris.create((pieces.size() % Debris.Kind.size()) as Debris.Kind)
			_level.add_child(piece)
			piece.launch(Transform3D(Basis.IDENTITY, spot + Vector3.UP * 1.4), Vector3.FORWARD.rotated(Vector3.RIGHT,
					rng.randf_range(-0.2, 1.2)).rotated(Vector3.UP, rng.randf_range(-PI, PI)), 1.0)
			pieces.append(piece)
		for tick: int in TICKS:
			await tree.physics_frame
		var lost: PackedVector3Array = []
		for piece: Debris in pieces:
			var at: Vector3 = piece.global_position
			if at.y < -0.2 or at.y > HIGHEST or _level.edge_distance(_ground(at)) < -0.1:
				lost.append(at)
			piece.free()
		check_eq(lost.size(), 0, "turn %d: scrap is lost at %s" % [turn, lost.slice(0, 6)])
	_teardown()


## From each corner of its outline to the middle there is a line on which the engine may take the inside for the outside.
func test_the_middle_of_a_place_is_never_outside() -> void:
	await _setup(&"beach")
	var outside: PackedVector2Array = []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3
	for i: int in 4000:
		var at: Vector2 = Vector2(16.59, -17.94) + Vector2(rng.randf_range(-0.01, 0.01), rng.randf_range(-0.01, 0.01))
		if i % 2 == 1:
			at = Vector2(4.654401, -44.66821) + Vector2(rng.randf_range(-0.0001, 0.0001), rng.randf_range(-0.0001, 0.0001))
		if _level.edge_distance(at) < 0.0:
			outside.append(at)
	check_eq(outside.size(), 0, "taken for outside: %s" % outside.slice(0, 4))
	_teardown()


## A piece that flies up to the ceiling comes back: there is no room between it and the top of the invisible walls.
func test_the_ceiling_is_not_over_the_invisible_walls() -> void:
	for title: StringName in PLAYABLE:
		await _setup(title)
		var middle: Vector3 = _level.bounds.get_center()
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(middle, middle + Vector3.UP * 60.0,
				Debris.LOOSE_MASK & ~Debris.LAYER_DEBRIS)
		var hit: Dictionary = _level.get_world_3d().direct_space_state.intersect_ray(query)
		check(not hit.is_empty(), "%s: it has a ceiling" % title)
		if not hit.is_empty():
			check((hit["position"] as Vector3).y < Level.LIMIT_HEIGHT + 0.05, "%s: it is at %s" % [title, hit["position"]])
		_teardown()


## Dropped on any place where they can walk, at the height at which they appear: nothing
## overhead may keep them, and nobody starts above the ceiling.
func test_what_appears_reaches_the_floor() -> void:
	for title: StringName in PLAYABLE:
		await _setup(title)
		var space: PhysicsDirectSpaceState3D = _level.get_world_3d().direct_space_state
		var ground: WalkGrid = WalkGrid.new(space, _level.player_start().origin, ENEMY_RADIUS)
		check(ground.free_places.size() > 40, "%s: %d places" % [title, ground.free_places.size()])
		var body: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		var cylinder: CylinderShape3D = CylinderShape3D.new()
		cylinder.radius = 1.0
		cylinder.height = 2.0
		body.shape = cylinder
		body.collision_mask = Level.LAYER_WORLD | Level.LAYER_BARRIER
		var kept: PackedVector3Array = []
		for place: Vector3 in ground.free_places:
			for height: float in [Drone.APPEAR_HEIGHT, GameSession.SPAWN_HEIGHT] as Array[float]:
				var from: Vector3 = Place.below_ceiling(_level, place, height)
				check(from.y > 1.9 and from.y <= height, "%s: from %s" % [title, from])
				body.transform.origin = from
				body.motion = Vector3.DOWN * (from.y - 1.2)
				if space.cast_motion(body)[0] < 1.0 or not space.intersect_shape(body, 1).is_empty():
					kept.append(from)
		check_eq(kept.size(), 0, "%s: kept at %s" % [title, kept.slice(0, 5)])
		_teardown()


func test_only_the_floor_is_lit_as_a_floor() -> void:
	for title: StringName in PLAYABLE + [&"outside"] as Array[StringName]:
		for quality: SettingsData.Quality in SettingsData.Quality.values() as Array[SettingsData.Quality]:
			await _setup(title)
			_level.apply_quality(quality)
			var floors: int = 0
			for node: Node in _level.find_children("*", "MeshInstance3D", true, false):
				var part: MeshInstance3D = node as MeshInstance3D
				var material: ShaderMaterial = part.mesh.surface_get_material(0) as ShaderMaterial
				if material == null or not material.resource_path.contains("/materials/"):
					continue
				var is_floor: bool = FileAccess.get_file_as_string(material.resource_path).contains("room_floor.gdshader")
				floors += 1 if is_floor else 0
				check_eq(Look.is_floor(material), is_floor,
						"%s: %s" % [title, material.resource_path.get_file()])
			check(floors > 0, "%s has a floor" % title)
			_teardown()


## Reading every texture of a room in another size is dear: only what asks for it pays, and never in the low quality.
func test_only_what_asks_for_it_is_blurred_from_afar() -> void:
	for title: StringName in PLAYABLE:
		for quality: SettingsData.Quality in SettingsData.Quality.values() as Array[SettingsData.Quality]:
			await _setup(title)
			_level.apply_quality(quality)
			var blurred: int = 0
			for node: Node in _level.find_children("*", "MeshInstance3D", true, false):
				var material: ShaderMaterial = (node as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial
				if material == null or not material.resource_path.contains("/materials/"):
					continue
				var asks: bool = FileAccess.get_file_as_string(material.resource_path).contains("/far_blur")
				blurred += 1 if asks else 0
				check_eq(material.shader.code.contains("#define FAR_BLUR"), asks and quality != SettingsData.Quality.LOW,
						"%s, quality %d: %s" % [title, quality, material.resource_path.get_file()])
			check_eq(blurred > 0, title in [&"hangar", &"beach"], "%s: with parts that ask for it" % title)
			_teardown()


## Scrap that is lost comes back when is_inside() says so, wherever it is.
func test_inside_is_only_where_the_glove_gets() -> void:
	for title: StringName in PLAYABLE:
		await _setup(title)
		var space: PhysicsDirectSpaceState3D = _level.get_world_3d().direct_space_state
		var ground: WalkGrid = WalkGrid.new(space, _level.player_start().origin, Level.BODY_RADIUS)
		for at: Vector3 in _level.high_places():
			ground.add_high(at)
		var query: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
		query.collision_mask = Level.LAYER_WORLD | Level.LAYER_BARRIER
		var wrong: PackedVector3Array = []
		var inside: int = 0
		var from: Vector3 = _level.bounds.position - Vector3(4.0, 0.0, 4.0)
		var size: Vector3 = _level.bounds.size + Vector3(8.0, 0.0, 8.0)
		for x: int in ceili(size.x / 0.7):
			for z: int in ceili(size.z / 0.7):
				for y: float in [-0.7, 0.25, 1.0, 2.6, 4.0, 6.0, 8.5, 11.0, 16.0] as Array[float]:
					var point: Vector3 = Vector3(from.x + x * 0.7, y, from.z + z * 0.7)
					if not _level.is_inside(point):
						continue
					inside += 1
					query.position = point
					# The sides of the invisible walls are straight, and a round room is not.
					var is_solid: bool = _level.edge_distance(_ground(point)) > 0.3 \
							and not space.intersect_point(query, 1).is_empty()
					# The grid ends at some distance from the start.
					var away: Vector3 = (point - _level.player_start().origin).abs()
					var is_far: bool = maxf(away.x, away.z) > WalkGrid.REACH * WalkGrid.CELL
					if is_solid or not (is_far or ground.is_near(point, 4)) or point.y > Vortex.PULL_RADIUS - 1.0:
						wrong.append(point)
		check(inside > 500, "%s: %d points inside" % [title, inside])
		check_eq(wrong.size(), 0, "%s: nobody gets to %s" % [title, wrong.slice(0, 6)])
		for place: Vector3 in ground.free_places:
			check(_level.is_inside(place + Vector3.UP * 0.3), "%s: %s is inside" % [title, place])
		_teardown()


## It was too narrow for anything else that walks: the player got lost in there.
func test_the_gap_behind_the_bottles_is_closed() -> void:
	await _setup(&"reactor")
	for at: Vector3 in [Vector3(-15.5, 0, 16.5), Vector3(-16.2, 0, 17.2), Vector3(-14.3, 0, 17.1), Vector3(-16.1, 0, 17.9)] as Array[Vector3]:
		check(_hits_solid(at, 0.4), "nobody fits at %s" % at)
		check(not _level.is_inside(at + Vector3.UP * 0.4), "nor scrap: %s" % at)
	for at: Vector3 in [Vector3(-15.0, 0, 19.0), Vector3(-12.0, 0, 16.0), Vector3(-15.0, 0, 21.0)] as Array[Vector3]:
		check(not _hits_solid(at, 0.4) and _level.is_inside(at), "in front of it nothing changes: %s" % at)
	_teardown()


## Where the obstacles close a corner, nobody gets, whatever fits in it.
func test_a_closed_corner_is_not_inside() -> void:
	await _setup(&"reactor")
	var middle: Vector3 = Vector3(0.0, 0.4, 12.0)
	check(_level.is_inside(middle), "open")
	for side: float in [-6.0, 6.0] as Array[float]:
		_level.call("_add_solid", Transform3D(Basis.IDENTITY, middle + Vector3(side, 0.6, 0.0)), Vector3(1.0, 2.0, 13.0))
		_level.call("_add_solid", Transform3D(Basis.IDENTITY, middle + Vector3(0.0, 0.6, side)), Vector3(13.0, 2.0, 1.0))
	(_level.get("_reached") as Dictionary).clear()
	check(not _level.is_inside(middle), "closed")
	check(_level.is_inside(middle + Vector3(0.0, 0.0, 9.0)), "and only there")
	_teardown()


## From the camera of the game, in any place and direction: only the windows let the outside in.
func test_there_are_no_holes_in_the_walls() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9
	for title: StringName in PLAYABLE:
		await _setup(title)
		_add_visible(true)
		await tree.physics_frame
		await tree.physics_frame
		var space: PhysicsDirectSpaceState3D = _level.get_world_3d().direct_space_state
		var holes: PackedVector3Array = []
		for i: int in RAYS:
			var from: Vector3 = _level.random_point(rng, 0.6, 0.6) + Vector3.UP * rng.randf_range(0.5, 4.0)
			var way: Vector3 = Vector3(rng.randfn(), rng.randfn() * 0.5, rng.randfn()).normalized()
			var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + way * SIGHT, LAYER_VISIBLE)
			if space.intersect_ray(ray).is_empty():
				holes.append(from + way * 30.0)
		check_eq(holes.size(), 0, "%s: seen through at %s" % [title, holes.slice(0, 5)])
		_teardown()


## They wake up against a wall: the game starts where the camera sees them whole.
func test_the_player_is_seen_at_the_start() -> void:
	for title: StringName in PLAYABLE:
		await _setup(title)
		var player: Player = Player.new()
		_level.add_child(player)
		var rig: CameraRig = CameraRig.new()
		rig.target = player
		_level.add_child(rig)
		player.look_yaw = _level.player_start().basis.get_euler().y
		player.look_pitch = Player.START_PITCH
		player.teleport(_level.player_start().origin)
		await tree.physics_frame
		await tree.process_frame
		for height: float in [1.6, 0.9] as Array[float]:
			check(rig.camera.is_position_in_frustum(player.global_position + Vector3.UP * height),
					"%s: seen at %.1f m, from %s" % [title, height, rig.camera.global_position])
		_teardown()


## Some things are only there in their shots.
func test_what_a_shot_shows_goes_with_it() -> void:
	for entry: Array in [[&"dock", &"sentinel_down", &""], [&"cargo_deck", &"vega_waves", &"close"], [&"cargo_deck", &"sentinels_down", &""],
			[&"reactor", &"reactor_dims", &"close"], [&"outside", &"rescue_ship", &"release"]]:
		await _setup(entry[0])
		check_eq(_shown(), 0, "%s: nothing before" % entry[0])
		_level.begin_shot(entry[1], entry[2])
		check(_shown() > 0, "%s: something in %s" % [entry[0], entry[1]])
		_level.end_shots()
		check_eq(_shown(), 0, "%s: nothing after" % entry[0])
		_teardown()


## All the shots of the script, each one where it is filmed.
func test_has_the_shots_of_the_story() -> void:
	var story: DialogueScript = CampaignModel.new().story
	var wanted: Dictionary[StringName, Array] = {}
	for step: Dictionary in story.steps:
		if step["type"] not in [&"cutscene", &"ask"]:
			continue
		for shot: Dictionary in step.get("shots", [{"id": step.get("shot")}]) as Array:
			var tag: StringName = shot.get("ending", step.get("ending", &""))
			var endings: Array[StringName] = [&""]
			if not tag.is_empty():
				endings = [tag]
			elif step["id"] == &"epilogue":
				endings = [&"close", &"release"]
			for ending: StringName in endings:
				var place: StringName = Place.resolve(
						Place.level_of_shot(shot["id"], ending, story.chapter_level(step["chapter"])))
				if not wanted.has(place):
					wanted[place] = []
				wanted[place].append([shot["id"], ending])
	check_eq(wanted.size(), 7, "the story goes through all the places")
	for title: StringName in wanted:
		await _setup(title)
		for entry: Array in wanted[title]:
			_level.begin_shot(entry[0], entry[1])
			var view: Transform3D = _level.shot(entry[0])
			check(view != Transform3D.IDENTITY, "%s: %s %s has a framing" % [title, entry[0], entry[1]])
			check(view.basis.is_finite() and view.origin.is_finite(), "%s: %s is a view" % [title, entry[0]])
			var stand: Transform3D = _level.stand(entry[0])
			check(stand == Transform3D.IDENTITY or not _hits_solid(stand.origin, 0.4),
					"%s: the player fits at %s for %s" % [title, stand.origin, entry[0]])
		_level.end_shots()
		check_eq(_level.shot(&"nothing"), Transform3D.IDENTITY, "unknown shots are the identity")
		_teardown()


## Where the player starts, where they have to go and where someone waits for them.
func test_every_place_of_the_script_can_be_reached() -> void:
	var story: DialogueScript = CampaignModel.new().story
	var tried: int = 0
	# A walk without a start goes on from where the one before ended.
	var before: Vector3 = Vector3.INF
	var last_title: StringName = &""
	for step: Dictionary in story.steps:
		if step["type"] not in [&"truce", &"marks"]:
			continue
		var title: StringName = step.get("level", story.chapter_level(step["chapter"]))
		if title != last_title:
			before = Vector3.INF
		last_title = title
		await _setup(title)
		# What there is in the way depends on it.
		_level.set_story(true)
		await tree.physics_frame
		await tree.physics_frame
		var start: Vector3 = _named(step["start"]) if step.has("start") else before if before.is_finite() \
				else _level.player_start().origin
		check(start.is_finite(), "%s: its start is somewhere" % step["id"])
		var ground: WalkGrid = WalkGrid.new(_level.get_world_3d().direct_space_state, start, 0.5)
		check(not _hits_solid(start, 0.4), "%s: the player fits at the start" % step["id"])
		var places: Array = (step["marks"] as Array).map(func(mark: Dictionary) -> Variant: return mark["place"]) \
				if step.has("marks") else [step["place"]]
		for place: Variant in places:
			var at: Vector3 = _named(place)
			check(at.is_finite(), "%s: %s is somewhere" % [step["id"], place])
			check(not _hits_solid(at, 0.4 if step.has("marks") else Walker.RADIUS), "%s: %s is free" % [step["id"], place])
			check(ground.is_near(at, 2), "%s: the way to %s" % [step["id"], place])
			tried += 1
			before = at
		_teardown()
	check(tried >= 30, "all of them: %d" % tried)


## A point of the script: two numbers, or a name that the place knows.
func _named(place: Variant) -> Vector3:
	return Vector3(place[0], 0.0, place[1]) if place is Array else _level.point(place)


func test_keeps_to_its_budget() -> void:
	for title: StringName in PLAYABLE + [&"outside"] as Array[StringName]:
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
	await _setup(&"dock")
	_level.apply_quality(SettingsData.Quality.LOW)
	check(not _level.look.key.shadow_enabled and not _level.look.environment.glow_enabled, "no shadows nor glow in low")
	_level.apply_quality(SettingsData.Quality.MEDIUM)
	check(_level.look.key.shadow_enabled and _level.look.environment.glow_enabled, "both in medium")
	check(not _level.look.environment.volumetric_fog_enabled, "no volumetric fog in medium")
	_teardown()


## Medium has it on a phone, as always, and not on a computer. The plaza has shaders of its own.
func test_a_computer_keeps_the_wear_for_the_high_quality() -> void:
	for title: StringName in [&"reactor", &"plaza"] as Array[StringName]:
		await _setup(title)
		for is_pc: bool in [true, false] as Array[bool]:
			Look.is_pc = is_pc
			for quality: SettingsData.Quality in [SettingsData.Quality.MEDIUM, SettingsData.Quality.HIGH] as Array[SettingsData.Quality]:
				_level.apply_quality(quality)
				for material: ShaderMaterial in _level.look.get("_materials") as Array[ShaderMaterial]:
					check_eq(material.get_shader_parameter(&"is_worn"), not is_pc or quality == SettingsData.Quality.HIGH,
							"%s in %d, computer: %s" % [material.resource_path.get_file(), quality, is_pc])
		Look.is_pc = true
		_teardown()


## The low one goes without wear, and only the high one has its relief.
func test_the_wear_depends_on_the_quality() -> void:
	await _setup(&"reactor")
	for quality: SettingsData.Quality in SettingsData.Quality.values() as Array[SettingsData.Quality]:
		_level.apply_quality(quality)
		for node: Node in _level.find_children("*", "MeshInstance3D", true, false):
			var material: ShaderMaterial = (node as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial
			if material == null or not material.resource_path.contains("/reactor/materials/"):
				continue
			if material.shader == Look.NEON_SHADER:
				# Light does not wear.
				continue
			check_eq(material.shader.code.contains("#define CHEAP"), quality == SettingsData.Quality.LOW, "%s: cheap in %d" % [material.resource_path.get_file(), quality])
			check_eq(material.shader.code.contains("#define RICH"), quality == SettingsData.Quality.HIGH, "%s: rich in %d" % [material.resource_path.get_file(), quality])
			check(material.get_shader_parameter(&"wear_map") == Look.WEAR, "it has the wear")
	_teardown()


## Neon is a line in the edge of something, not a wall of light, and it goes with the lamps.
func test_the_lines_of_light_are_thin_and_go_out() -> void:
	for title: StringName in PLAYABLE:
		await _setup(title)
		var lit: float = 0.0
		var all: float = 0.0
		var neons: Array[ShaderMaterial] = []
		for node: Node in _level.find_children("*", "MeshInstance3D", true, false):
			var part: MeshInstance3D = node as MeshInstance3D
			var material: ShaderMaterial = part.mesh.surface_get_material(0) as ShaderMaterial
			if material == null or not material.resource_path.contains("/materials/") or part.material_override != null:
				continue
			var area: float = _area(part.mesh)
			all += area
			if material.shader == Look.NEON_SHADER:
				lit += area
				neons.append(material)
				neons.append((part.get_node("Spill") as MeshInstance3D).material_override as ShaderMaterial)
				_level.apply_quality(SettingsData.Quality.LOW)
				check(not (part.get_node("Spill") as Node3D).visible, "%s: only the lines in low" % title)
		check(lit <= all * MOST_NEON, "%s: %.0f of %.0f m2" % [title, lit, all])
		check(title != &"reactor" or not neons.is_empty(), "the reactor has them")
		_level.look.dim(1.0, 0.0)
		for neon: ShaderMaterial in neons:
			check_eq(neon.get_shader_parameter(&"lamp_energy"), 0.0, "%s: out with the lamps" % title)
		_teardown()


func test_a_level_leaves_the_memory_when_it_goes() -> void:
	Place.prepare(&"dock")
	Place.prepare(&"cargo_deck")
	await _setup(&"cargo_deck")
	var surroundings: String = "res://assets/godot_tps_demo/cargo_deck/surroundings.hdr"
	check(ResourceLoader.has_cached(surroundings), "it is there while it is used")
	_teardown()
	await _setup(&"reactor")
	for path: String in [surroundings, "res://assets/godot_tps_demo/cargo_deck/cargo_deck.glb",
			"res://assets/godot_tps_demo/dock/dock.glb", "res://assets/godot_tps_demo/dock/surroundings.hdr"] as Array[String]:
		check(not ResourceLoader.has_cached(path), "%s is not kept" % path)
	_teardown()


## The gas of the disc shines only where it is: a ray that falls into the hole does not cross it again on its way.
func test_nothing_shines_inside_the_hole() -> void:
	var image: Image = (SpaceSky.create_material().get_shader_parameter(&"paths") as Texture2D).get_image()
	var broken: int = 0
	for column: int in image.get_width():
		var before: float = 0.0
		for row: int in image.get_height():
			var closeness: float = image.get_pixel(column, row).r
			# It gets nearer or farther little by little; only what is about to fall in goes fast, and inwards.
			broken += 1 if closeness < before - 0.2 else 0
			before = closeness
	check_eq(broken, 0, "rays that leave the hole after having fallen")


## The other seat of the capsule is empty, or has the loudspeaker that was given it in the hangar.
func test_the_loudspeaker_goes_in_the_capsule() -> void:
	await _setup(&"outside")
	var speaker: Node3D = _level.find_children("speaker_seat", "MeshInstance3D", true, false)[0] as Node3D
	check(not speaker.visible, "the seat is free")
	_level.restore_acts([&"speaker_on_seat"] as Array[StringName])
	check(speaker.visible, "it is there")
	_level.forget()
	check(not speaker.visible, "not in another game")
	_teardown()


func test_nothing_appears_outside() -> void:
	await _setup(&"outside")
	check(not _level.random_point(RandomNumberGenerator.new(), 1.0).is_finite(), "there is no place for debris")
	_teardown()


func _area(mesh: Mesh) -> float:
	var faces: PackedVector3Array = mesh.get_faces()
	var area: float = 0.0
	for i: int in range(0, faces.size(), 3):
		area += (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).length() / 2.0
	return area


## If none of five points of the body can be seen.
func _is_hidden(space: PhysicsDirectSpaceState3D, feet: Vector3, right: Vector3, eye: Vector3) -> bool:
	for point: Vector3 in _body_points(right):
		var from: Vector3 = feet + point
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, eye, LAYER_VISIBLE, [_leaves.get_rid()])
		if space.intersect_ray(ray).is_empty():
			ray.to = eye.move_toward(from, LEAVES_VANISH)
			ray.exclude = []
			if space.intersect_ray(ray).is_empty():
				return false
	return true


## The same by what is drawn: nobody sees the back of anything, and the nose of a ship can be around the camera.
func _is_covered(space: PhysicsDirectSpaceState3D, feet: Vector3, right: Vector3, eye: Vector3) -> bool:
	for point: Vector3 in _body_points(right):
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, feet + point, LAYER_VISIBLE)
		ray.hit_back_faces = false
		if space.intersect_ray(ray).is_empty():
			return false
	return true


static func _body_points(right: Vector3) -> Array[Vector3]:
	return [Vector3.UP * 1.6, Vector3.UP * 1.3 + right * 0.3, Vector3.UP * 1.3 - right * 0.3, Vector3.UP * 0.9, Vector3.UP * 0.4]


func _free_places(clearance: float) -> int:
	return WalkGrid.new(_level.get_world_3d().direct_space_state, _level.player_start().origin, clearance).free_places.size()


func _shown() -> int:
	return (_level.get("_extras") as Dictionary).keys().filter(func(one: Node3D) -> bool: return one.visible).size()


## What is seen of the room as a body, without its floor. with_all: with it, and with the sky.
func _add_visible(with_all: bool = false) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	_leaves = StaticBody3D.new()
	for one: StaticBody3D in [body, _leaves] as Array[StaticBody3D]:
		one.collision_layer = LAYER_VISIBLE
		one.collision_mask = 0
	for node: Node in _level.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		var material: Material = part.mesh.surface_get_material(0)
		if with_all:
			if not part.is_visible_in_tree() or part.name == &"Halo":
				continue
		elif not part.is_visible_in_tree() or material == null or material.resource_name.is_empty() \
				or part.layers == Look.LAYER_FLOOR:
			continue
		var shape: ConcavePolygonShape3D = part.mesh.create_trimesh_shape()
		shape.backface_collision = true
		var collider: CollisionShape3D = CollisionShape3D.new()
		collider.shape = shape
		collider.transform = part.global_transform
		var are_leaves: bool = material != null and material.resource_name == "leaves"
		(_leaves if are_leaves else body).add_child(collider)
	_level.add_child(body)
	_level.add_child(_leaves)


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
	_level = Place.create(title) as Level
	tree.root.add_child(_level)
	await tree.physics_frame
	await tree.physics_frame


func _teardown() -> void:
	_level.free()


## While it waits for a part, what was put off runs: also the tidying up of that same level.
func test_what_is_being_taken_is_not_thrown_away() -> void:
	for title: String in ["hangar", "cargo_deck", "hangar"] as Array[String]:
		Level.load_ahead(title)
		Level._forget_others("")
		for path: String in Level._paths(title):
			check(Level._take(path) != null, "%s is there" % path.get_file())
		await tree.process_frame
		check(Level.is_loaded_ahead(title), "and nothing is left behind")


## Each waits for what is being loaded, and meanwhile the engine runs the others.
func test_a_level_can_be_thrown_away_twice_at_once() -> void:
	for title: String in ["hangar", "cargo_deck", "hangar"] as Array[String]:
		Level.load_ahead(title)
		Level._forget_others("")
		Level._drop.call_deferred(title)
		Level._drop.call_deferred(title)
		await tree.process_frame
		await tree.process_frame
		check(Level.is_loaded_ahead(title), "%s is gone" % title)

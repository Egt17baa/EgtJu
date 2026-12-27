class_name Level
extends Place
## A place of the campaign: what is seen, what is solid and where everybody appears.
## Each level builds itself in _ready(), before its parent, and lets nothing move:
## what moves belongs to the game. The floor is at y = 0.

const LAYER_WORLD: int = 1
## Invisible limits, which the camera may cross.
const LAYER_BARRIER: int = 2
## What is seen but nobody can reach: only the camera stops there.
const LAYER_CAMERA: int = 64
## Room that a creature needs around it, in metres.
const BODY_RADIUS: float = 0.6
## An obstacle that starts above this lets everybody pass under it.
const HEADROOM: float = 3.0
## Side of what a sentinel covers, also when it lies on the floor.
const FALLEN_SIZE: float = 4.0
const POINT_ATTEMPTS: int = 48
const SOLID_MARK: String = "solid_"
const LIMIT_HEIGHT: float = 20.0
## Squares to a place where the player can be, for something that rests against a wall.
const NEAR: int = 2
## With the first glove, from below.
const HIGHEST_TAKEN: float = 9.0
## The camera of the game goes over the shoulder of the player, at 2.85 m. Obstacles that
## are taller than this keep the player this far, so that the shoulder is never inside.
const SHOULDER_HEIGHT: float = 2.5
const SHOULDER_ROOM: float = 1.2
## Side of the squares in which the floor is split to know what can be reached.
const CELL: float = 1.0
## Each level has its own folder there.
const MODELS: String = "res://assets/godot_tps_demo"
const PARTS: Array[String] = ["%s.glb", "surroundings.hdr", "floor_light.png", "floor_flow.png", "blocker.tres"]
## Of the levels with two lights: what the second one has. See Look.set_day().
const DAY_PARTS: Array[String] = ["surroundings_day.hdr", "floor_light_day.png", "floor_flow_day.png"]
const DAY_LEVELS: Array[String] = ["plaza"]

## The levels that load_ahead() was asked for, and nobody has used yet.
static var _asked: Array[String] = []

## Looking to where the player should look at the start.
var start: Marker3D
var enemy_spawns: Array[Marker3D] = []
var debris_spawns: Array[Marker3D] = []
## Everything that can be reached is within this box.
var bounds: AABB
var look: Look

## The views of the story and where the player is in them. The ones that depend on how the
## story ended have the ending behind: "vega_back/close".
var _shots: Dictionary[StringName, Transform3D] = {}
var _stands: Dictionary[StringName, Transform3D] = {}
var _shot_ending: StringName = &""
var _model: Node3D
## What is only there for some shots, and in which ones.
var _extras: Dictionary[Node3D, Array] = {}
var _solids: StaticBody3D
var _limits: StaticBody3D
## The solid boxes, to know what is free without asking the physics.
var _boxes: Array[Transform3D] = []
var _box_sizes: PackedVector3Array = []
## The squares of the floor that can be reached from the start.
var _reached: Dictionary[Vector2i, bool] = {}


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_solids = _add_body(LAYER_WORLD, "Solids")
	_limits = _add_body(LAYER_BARRIER, "Limits")


## Starts to load what a level is made of, in the background. Nothing keeps it: when the
## level goes, its memory is free again. Of the levels that were asked for and not used,
## only the last one stays, unless keeps_others.
static func load_ahead(title: String, keeps_others: bool = false) -> void:
	if not keeps_others:
		_forget_others(title)
	if title not in _asked:
		_asked.append(title)
	for path: String in _paths(title):
		if ResourceLoader.exists(path) and ResourceLoader.load_threaded_get_status(path) \
				== ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_request(path)


## What has been loaded and nobody took stays in the memory until it is taken.
static func _forget_others(title: String) -> void:
	for other: String in _asked.duplicate() as Array[String]:
		if other != title:
			_asked.erase(other)
			# Taking something can draw the interface, which may not be ready yet.
			_drop.call_deferred(other)


static func _drop(title: String) -> void:
	if title in _asked:
		return
	for path: String in _paths(title):
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_get(path)


static func _paths(title: String) -> Array[String]:
	var paths: Array[String] = []
	for part: String in PARTS + (DAY_PARTS if title in DAY_LEVELS else [] as Array[String]):
		paths.append("%s/%s/%s" % [MODELS, title, part % title if part.contains("%s") else part])
	return paths


## It waits, if it was being loaded, or loads it now.
static func _take(path: String) -> Resource:
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		return load(path)
	return ResourceLoader.load_threaded_get(path)


func player_start() -> Transform3D:
	return start.transform


func random_point(rng: RandomNumberGenerator, margin: float, clearance: float = OBSTACLE_CLEARANCE) -> Vector3:
	for attempt: int in POINT_ATTEMPTS:
		var spot: Vector3 = Vector3(rng.randf_range(bounds.position.x, bounds.end.x), 0.0,
				rng.randf_range(bounds.position.z, bounds.end.z))
		if _is_free(spot, margin, clearance):
			return spot
	# With so little luck, any place that is known to be good.
	return debris_spawns[rng.randi() % debris_spawns.size()].position


## If something can be there and the glove takes it: within the limits,
## neither too high nor inside an obstacle or the invisible walls over it.
func is_inside(spot: Vector3) -> bool:
	if spot.y < -0.1 or spot.y > HIGHEST_TAKEN or not bounds.has_point(spot) \
			or edge_distance(Vector2(spot.x, spot.z)) <= 0.0:
		return false
	for i: int in _boxes.size():
		if _is_in_box(spot, _boxes[i], _box_sizes[i]) \
				or (_is_tall(_boxes[i], _box_sizes[i]) and _is_in_box(spot, _wall_over(i), _wall_size(i))):
			return false
	return _is_near_the_way(Vector2(spot.x, spot.z))


## Not in a corner that is closed by the obstacles.
func _is_near_the_way(ground: Vector2) -> bool:
	for x: int in range(-NEAR, NEAR + 1):
		for z: int in range(-NEAR, NEAR + 1):
			if can_reach(ground + Vector2(x, z) * CELL):
				return true
	return false


static func _is_in_box(point: Vector3, box: Transform3D, size: Vector3) -> bool:
	var local: Vector3 = (box.affine_inverse() * point).abs()
	return local.x < size.x / 2.0 and local.y < size.y / 2.0 and local.z < size.z / 2.0


## The invisible wall around a tall box, up to the ceiling, so that nothing stays on top either.
func _wall_over(index: int) -> Transform3D:
	var at: Transform3D = _boxes[index]
	var bottom: float = at.origin.y - _box_sizes[index].y / 2.0
	return Transform3D(at.basis, Vector3(at.origin.x, (bottom + LIMIT_HEIGHT) / 2.0, at.origin.z))


func _wall_size(index: int) -> Vector3:
	var size: Vector3 = _box_sizes[index]
	return Vector3(size.x + SHOULDER_ROOM * 2.0, LIMIT_HEIGHT - _boxes[index].origin.y + size.y / 2.0,
			size.z + SHOULDER_ROOM * 2.0)


## From a point of the floor to the nearest limit. Negative outside.
func edge_distance(ground: Vector2) -> float:
	return minf(minf(ground.x - bounds.position.x, bounds.end.x - ground.x),
			minf(ground.y - bounds.position.z, bounds.end.z - ground.y))


## From a point of the floor to the nearest obstacle, or to the invisible wall around it: 0 on it.
func obstacle_distance(ground: Vector2) -> float:
	var least: float = INF
	for i: int in _boxes.size():
		if _boxes[i].origin.y - _box_sizes[i].y / 2.0 > HEADROOM:
			continue
		var local: Vector3 = (_boxes[i].affine_inverse() * Vector3(ground.x, _boxes[i].origin.y, ground.y)).abs()
		var out: Vector2 = Vector2(local.x - _box_sizes[i].x / 2.0, local.z - _box_sizes[i].z / 2.0)
		if _is_tall(_boxes[i], _box_sizes[i]):
			out -= Vector2.ONE * SHOULDER_ROOM
		least = minf(least, out.max(Vector2.ZERO).length())
	return least


func apply_quality(quality: SettingsData.Quality) -> void:
	look.apply_quality(quality)


func begin_shot(id: StringName, ending: StringName) -> void:
	_shot_ending = ending
	for extra: Node3D in _extras:
		extra.visible = id in _extras[extra]


func end_shots() -> void:
	begin_shot(&"", &"")


func shot(id: StringName) -> Transform3D:
	return _of_shot(_shots, id)


func stand(id: StringName) -> Transform3D:
	return _of_shot(_stands, id)


## Where something of the story is, on the floor. Vector3.INF if there is none with that name here.
func point(_id: StringName) -> Vector3:
	return Vector3.INF


## Leaves the place as those acts left it, at once. The same one may come more than once.
func restore_acts(_ids: Array[StringName]) -> void:
	pass


## If a step of the story happens here, or the endless game does.
func set_story(_is_on: bool) -> void:
	pass


## What a step tows, or null: it is moved from outside, over the floor, and stays where it is left.
func tow_load(_id: StringName) -> Node3D:
	return null


## The outline (x and z) of a part of the place. Empty: all of it.
func area(_id: StringName) -> PackedVector2Array:
	return []


func _of_shot(values: Dictionary[StringName, Transform3D], id: StringName) -> Transform3D:
	return values.get(StringName("%s/%s" % [id, _shot_ending]), values.get(id, Transform3D.IDENTITY))


func _is_free(point: Vector3, margin: float, clearance: float) -> bool:
	var ground: Vector2 = Vector2(point.x, point.z)
	return edge_distance(ground) >= margin and obstacle_distance(ground) >= clearance and can_reach(ground)


## If the player can walk from the start to about there.
func can_reach(ground: Vector2) -> bool:
	if _reached.is_empty():
		_reach_from(Vector2(start.position.x, start.position.z))
	return _reached.has(Vector2i((ground / CELL).round()))


func _reach_from(ground: Vector2) -> void:
	var pending: Array[Vector2i] = [Vector2i((ground / CELL).round())]
	_reached[pending[0]] = true
	while not pending.is_empty():
		var cell: Vector2i = pending.pop_back()
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN] as Array[Vector2i]:
			var next: Vector2i = cell + way
			var middle: Vector2 = Vector2(next) * CELL
			if not _reached.has(next) and edge_distance(middle) >= BODY_RADIUS \
					and obstacle_distance(middle) >= BODY_RADIUS:
				_reached[next] = true
				pending.append(next)


## Of the camera, for a shot of the story.
func _add_shot(id: StringName, from: Vector3, towards: Vector3) -> void:
	_shots[id] = Transform3D(Basis.looking_at(towards - from), from)


## Of the player, for some shots.
func _add_stand(ids: Array[StringName], at: Vector3, towards: Vector3) -> void:
	var flat: Vector3 = Vector3(towards.x - at.x, 0.0, towards.z - at.z)
	for id: StringName in ids:
		_stands[id] = Transform3D(Basis.looking_at(flat), at)


## Something that is only seen in those shots, each one as in begin_shot().
func _add_extra(extra: Node3D, ids: Array[StringName]) -> void:
	add_child(extra)
	extra.visible = false
	_extras[extra] = ids


## A sentinel that has been beaten, on its side and with its lights out. Returns the robot.
func _add_broken_sentinel(to: Node3D, at: Vector3, turn: float) -> Node3D:
	return _add_sentinel(to, Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.BACK, Walker.FALLEN_ANGLE),
			at + Vector3.UP * Walker.FALLEN_HEIGHT), 0.0)


## One that means no harm: on its feet, with its cannon down and its cyan light. With no turn
## it looks to the north.
func _add_calm_sentinel(to: Node3D, at: Vector3, turn: float) -> void:
	var robot: Node3D = _add_sentinel(to, Transform3D(Basis(Vector3.UP, PI + turn), at), 1.0)
	var turret: TurretAim = TurretAim.new()
	turret.pitch = Walker.CALM_PITCH
	robot.get_node(^"Armature/Skeleton3D").add_child(turret)
	var light: CalmLight = CalmLight.new(Walker.CALM_LIGHT_RADIUS)
	light.position = Walker.CALM_LIGHT
	robot.add_child(light)
	var animator: AnimationPlayer = robot.get_node(^"AnimationPlayer")
	animator.root_motion_track = ^"Armature/Skeleton3D:MASTER"
	animator.play(&"Idle-cycle")


## Only what is seen of it. power: of its eyes.
func _add_sentinel(to: Node3D, stands: Transform3D, power: float) -> Node3D:
	var robot: Node3D = Walker.ROBOT.instantiate()
	robot.transform = stands
	var skeleton: Skeleton3D = robot.get_node(^"Armature/Skeleton3D")
	for part: Node in skeleton.get_children():
		if part is MeshInstance3D:
			part.free()
	# As the ones that fight, which can go dark.
	var body: MeshInstance3D = MeshInstance3D.new()
	body.mesh = Walker.MESH
	body.lod_bias = Enemy.LOD_BIAS
	skeleton.add_child(body)
	body.skeleton = ^".."
	body.set_instance_shader_parameter(&"power", power)
	to.add_child(robot)
	var shadow: MeshInstance3D = Look.contact_shadow(Vector2.ONE * FALLEN_SIZE)
	shadow.position += stands.origin * Vector3(1.0, 0.0, 1.0)
	to.add_child(shadow)
	return robot


## What is seen, already lit, and what stops the camera. room: the radius and the height of a round room like this one,
## for the reflections. eye: where the panorama was seen from.
func _add_model(title: String, floor_half: float, eye: Vector3, room: Vector2,
		more: Dictionary[StringName, Variant] = {}) -> void:
	_forget_others(title)
	var paths: Array[String] = _paths(title)
	var surroundings: Texture2D = _take(paths[1])
	look = Look.new(surroundings)
	add_child(look)
	environment = look.environment
	_model = (_take(paths[0]) as PackedScene).instantiate()
	add_child(_model)
	var values: Dictionary[StringName, Variant] = {
		&"surroundings": surroundings,
		&"surroundings_eye": eye,
		&"room_size": room,
		&"floor_light": _take(paths[2]),
		&"floor_flow": _take(paths[3]),
		&"floor_half": floor_half,
	}
	if title in DAY_LEVELS:
		values[&"surroundings_day"] = _take(paths[5])
		values[&"floor_light_day"] = _take(paths[6])
		values[&"floor_flow_day"] = _take(paths[7])
		look.set_day_panorama(surroundings, values[&"surroundings_day"] as Texture2D)
	values.merge(more, true)
	look.dress(_model, values)
	if ResourceLoader.exists(paths[4]):
		var blocker: CollisionShape3D = CollisionShape3D.new()
		blocker.shape = _take(paths[4])
		_add_body(LAYER_CAMERA, "CameraSolids").add_child(blocker)


func _add_marker(at: Vector3, towards: Vector3, title: String) -> Marker3D:
	var marker: Marker3D = Marker3D.new()
	marker.name = title
	add_child(marker, true)
	marker.position = at
	var flat: Vector3 = Vector3(towards.x - at.x, 0.0, towards.z - at.z)
	if not flat.is_zero_approx():
		marker.basis = Basis.looking_at(flat)
	return marker


## Points of the floor (x and z): where enemies appear, looking at the start, and where
## there is always something to lift.
func _add_spawns(enemies: Array[Vector2], debris: Array[Vector2]) -> void:
	for at: Vector2 in enemies:
		enemy_spawns.append(_add_marker(Vector3(at.x, 0.0, at.y), start.position, "EnemySpawn"))
	for at: Vector2 in debris:
		debris_spawns.append(_add_marker(Vector3(at.x, 0.0, at.y), Vector3.ZERO, "DebrisSpawn"))


## The floor, and four invisible walls around the bounds.
func _add_floor_and_limits() -> void:
	var middle: Vector3 = bounds.get_center()
	_add_box(_solids, Transform3D(Basis.IDENTITY, Vector3(middle.x, -1.0, middle.z)),
			Vector3(bounds.size.x + 20.0, 2.0, bounds.size.z + 20.0))
	for side: float in [-1.0, 1.0] as Array[float]:
		_add_limit(Transform3D(Basis.IDENTITY, Vector3(middle.x + side * (bounds.size.x / 2.0 + 1.0),
				LIMIT_HEIGHT / 2.0, middle.z)), Vector3(2.0, LIMIT_HEIGHT, bounds.size.z + 4.0))
		_add_limit(Transform3D(Basis.IDENTITY, Vector3(middle.x, LIMIT_HEIGHT / 2.0,
				middle.z + side * (bounds.size.z / 2.0 + 1.0))), Vector3(bounds.size.x + 4.0, LIMIT_HEIGHT, 2.0))


## A solid box, given by its center.
func _add_solid(at: Transform3D, size: Vector3) -> void:
	_add_box(_solids, at, size)
	_boxes.append(at)
	_box_sizes.append(size)
	if _is_tall(at, size):
		_add_limit(_wall_over(_boxes.size() - 1), _wall_size(_boxes.size() - 1))


func _is_tall(at: Transform3D, size: Vector3) -> bool:
	return absf(at.origin.y - SHOULDER_HEIGHT) < size.y / 2.0


## The boxes that the model of the level brings: nodes whose scale is their size.
func _add_solids_of_model() -> void:
	for node: Node in _model.find_children("%s*" % SOLID_MARK, "Node3D", true, false):
		var place: Transform3D = (node as Node3D).transform
		_add_solid(place.orthonormalized(), place.basis.get_scale())


## An invisible wall.
func _add_limit(at: Transform3D, size: Vector3) -> void:
	_add_box(_limits, at, size)


func _add_box(body: StaticBody3D, at: Transform3D, size: Vector3) -> void:
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = box
	collider.transform = at
	body.add_child(collider)


func _add_body(layer: int, title: String) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = title
	body.collision_layer = layer
	body.collision_mask = 0
	add_child(body)
	return body

extends TestCase
## What the story needs from the hangar, and that the endless mode does not see any of it. What every level has to be is
## in test_levels.gd.

## All the names that the script uses there: pasos-nuevos.md, section 8. The last ones are south of the line.
const NORTH_OF_THE_LINE: Array[StringName] = [&"line", &"lever", &"limit"]
const STANDING: Array[StringName] = [&"hangar_start", &"empty_pad", &"board", &"gate_02", &"container_to", &"engine_half", &"engine_to", &"lane",
		&"line_home", &"gate_00", &"ship", &"speaker"]
const SHOTS: Array[StringName] = [&"hangar_mouth", &"hangar_ships", &"hangar_vega", &"hangar_board", &"ship_seats"]
## Where the story puts sentinels in a row, by their places and not by a name.
const ROW: Array[Vector3] = [Vector3(-7.0, 0.0, -12.2), Vector3(-3.5, 0.0, -12.2), Vector3(0.0, 0.0, -12.2), Vector3(3.5, 0.0, -12.2)]
## Of a sentinel.
const ROW_ROOM: float = 1.0
## Half of the width of what is towed. The invisible walls around the tall things already leave more.
const TOW_ROOM: float = 1.1

var _hangar: Hangar


func test_it_has_every_name_of_the_script() -> void:
	await _setup(true)
	# The loads are where their marks are, only when they get there.
	_hangar.tow_load(&"container").position.y = -50.0
	_hangar.tow_load(&"engine").position.y = -50.0
	await tree.process_frame
	await tree.physics_frame
	for id: StringName in STANDING + NORTH_OF_THE_LINE:
		var at: Vector3 = _hangar.point(id)
		check(at.is_finite() and at.y == 0.0, "%s is a point of the floor: %s" % [id, at])
		check(not _hits(at), "%s: the player fits" % id)
	var ground: WalkGrid = WalkGrid.new(_hangar.get_world_3d().direct_space_state, _hangar.point(&"hangar_start"), 0.5)
	for id: StringName in STANDING + NORTH_OF_THE_LINE:
		check(ground.is_near(_hangar.point(id), 2), "%s: there is a way to it" % id)
	check(_hangar.point(&"still_star").is_finite(), "the star can be looked at")
	check_eq(_hangar.point(&"nothing"), Vector3.INF, "what is not known is nowhere")
	for id: StringName in SHOTS:
		check(_hangar.shot(id) != Transform3D.IDENTITY, "%s has a framing" % id)
	_hangar.free()


## Nothing of what the story does before the line is beyond it.
func test_all_is_on_this_side_of_the_line() -> void:
	await _setup(true)
	var south: PackedVector2Array = _hangar.area(&"hangar_south")
	for id: StringName in STANDING:
		check(Geometry2D.is_point_in_polygon(_flat(_hangar.point(id)), south), "%s is at %s" % [id, _hangar.point(id)])
	for id: StringName in NORTH_OF_THE_LINE:
		check(not Geometry2D.is_point_in_polygon(_flat(_hangar.point(id)), south), "%s is at %s" % [id, _hangar.point(id)])
	check(_hangar.point(&"limit").distance_to(_hangar.point(&"lever")) >= 4.0, "nobody gets to the lever")
	_hangar.gather_in(&"hangar_south")
	await tree.physics_frame
	await tree.physics_frame
	var ground: WalkGrid = WalkGrid.new(_hangar.get_world_3d().direct_space_state, _hangar.point(&"hangar_start"), 0.5)
	for place: Vector3 in ground.free_places:
		check(place.z > _hangar.point(&"line").z, "nobody of the fight walks to %s" % place)
	check(ground.free_places.size() > 700, "there is room: %d" % ground.free_places.size())
	_hangar.free()


func test_there_is_room_for_a_row_of_sentinels() -> void:
	await _setup(true)
	_hangar.gather_in(&"hangar_south")
	await tree.physics_frame
	await tree.physics_frame
	var ground: WalkGrid = WalkGrid.new(_hangar.get_world_3d().direct_space_state, _hangar.point(&"hangar_start"), ROW_ROOM)
	for at: Vector3 in ROW:
		check(Geometry2D.is_point_in_polygon(_flat(at), _hangar.area(&"hangar_south")), "%s is south of the line" % at)
		check(not _hits(at) and _hangar.obstacle_distance(_flat(at)) >= ROW_ROOM, "%s: nothing at %.2f m" % [at, _hangar.obstacle_distance(_flat(at))])
		check(ground.is_near(at, 1), "%s: there is a way to it" % at)
	_hangar.free()


## The container out of the way, and then the engine to its ship: with nothing in between.
func test_what_is_towed_has_its_way_free() -> void:
	await _setup(true)
	var container: Node3D = _hangar.tow_load(&"container")
	var engine: Node3D = _hangar.tow_load(&"engine")
	check(container != null and engine != null and _hangar.tow_load(&"nothing") == null, "the two of them")
	check(engine.position.x > 15.0, "the engine is across the street: %s" % engine.position)
	for load_node: Node3D in [container, engine] as Array[Node3D]:
		check(load_node.position.y == 0.0, "%s has its origin on the floor" % load_node.name)
		check(load_node.find_children("*", "CollisionObject3D", true, false).is_empty(), "and no body of its own")
		# The engine is on a stand, that is apart.
		var box: AABB = AABB()
		for seen: MeshInstance3D in load_node.find_children("*", "MeshInstance3D", false, false) as Array[Node]:
			if seen.name != &"ContactShadow":
				box = box.merge(seen.transform * seen.get_aabb()) if box.has_volume() else seen.transform * seen.get_aabb()
		var room: Vector3 = Hangar.LOADS[&"engine" if load_node == engine else &"container"][2]
		check(box.size.x < room.x + 0.06 and box.size.y < room.y + 0.06 and box.size.z < room.z + 0.06, "%s fits its body: %s" % [load_node.name, box.size])
		check(Vector2(box.get_center().x, box.get_center().z).length() < 0.3 and absf(box.position.y) < 0.05, "%s is over it: %s" % [load_node.name, box])
	check(_hits(engine.position), "what is still is solid")
	engine.position += Vector3(-3.0, 0.0, 0.0)
	await tree.process_frame
	await tree.physics_frame
	check(not _hits(engine.position), "what is towed is not")
	_hangar.begin_act(&"container_placed")
	check(container.position.is_equal_approx(_hangar.point(&"container_to")), "the act leaves it in its place")
	await tree.physics_frame
	await tree.physics_frame
	var ground: WalkGrid = WalkGrid.new(_hangar.get_world_3d().direct_space_state, _hangar.point(&"hangar_start"), TOW_ROOM)
	for id: StringName in [&"engine_half", &"engine_to"] as Array[StringName]:
		check(ground.is_near(_hangar.point(id), 1), "%s: the engine can get there" % id)
	# Where it waits, it is between the crates: it touches none, and the way starts right there.
	check(ground.is_near(Hangar.ENGINE_START, 3), "from where it is")
	_hangar.tow_load(&"engine").position.x -= 20.0
	await tree.process_frame
	await tree.physics_frame
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Hangar.LOADS[&"engine"][2] as Vector3
	query.shape = box
	query.transform.origin = Hangar.ENGINE_START + Vector3.UP * (box.size.y / 2.0 + 0.1)
	query.collision_mask = Level.LAYER_WORLD
	var hits: Array[Dictionary] = _hangar.get_world_3d().direct_space_state.intersect_shape(query)
	check(hits.is_empty(), "it is not into anything")
	for at: Vector3 in Hangar.TOW_LITTER:
		check(not _hits(at), "there is room for something loose at %s" % at)
	_hangar.free()


## The columns that the engine goes through by the air are where its circles are, apart from each other, and with room for it
## to hang there whichever way they look, out of the ships.
func test_the_engine_fits_in_its_columns() -> void:
	const RING: float = 3.0
	await _setup(true)
	var ways: Array[Vector3] = [_hangar.point(&"hover_1"), _hangar.point(&"hover_2"), _hangar.point(&"engine_half")]
	var lifts: Array[Vector3] = []
	for zone: Dictionary in _hangar.gravity(&"tow_engine_1"):
		lifts.append(zone["at"])
	var size: Vector3 = Hangar.LOADS[&"engine"][2]
	var room: CylinderShape3D = CylinderShape3D.new()
	room.radius = Vector2(size.x, size.z).length() / 2.0
	room.height = size.y
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = room
	query.collision_mask = Level.LAYER_WORLD
	for i: int in ways.size():
		check(ways[i] in lifts, "there is a column at %s" % ways[i])
		query.transform.origin = ways[i] + Vector3.UP * (Hover.HIGH + size.y / 2.0)
		var hits: Array[Dictionary] = _hangar.get_world_3d().direct_space_state.intersect_shape(query)
		check(hits.is_empty(), "the engine fits at %s" % ways[i])
		for k: int in i:
			check(ways[i].distance_to(ways[k]) > RING * 2.0, "%s and %s are apart" % [ways[i], ways[k]])
	_hangar.free()


func test_the_endless_mode_has_nothing_of_the_story() -> void:
	await _setup(false)
	for id: String in ["board", "line", "lever", "cockpit", "engine_on", "engine_fire", "speaker_seat"] as Array[String]:
		check(not _is_seen(id), "%s is not there" % id)
	check(_is_seen("ship_1") and _is_seen("canopy") and _is_seen("engine"), "it has its three ships and the engine")
	check(_hangar.tow_load(&"engine").position.x < -20.0, "where it was")
	check(_hits(Hangar.FIRST_SHIP), "the first ship is solid")
	_hangar.set_story(true)
	await tree.physics_frame
	await tree.physics_frame
	check(_is_seen("board") and _is_seen("line") and not _is_seen("ship_1"), "the story has a board, a line, and one ship less")
	check(not _hits(Hangar.FIRST_SHIP), "its place is free")
	_hangar.set_story(false)
	check(not _is_seen("board") and _is_seen("ship_1"), "and back")
	_hangar.free()


func test_what_the_acts_do_stays() -> void:
	await _setup(true)
	_hangar.begin_act(&"engine_half")
	var waits: Vector3 = _hangar.tow_load(&"engine").position
	check(Vector2(waits.x, waits.z).is_equal_approx(Vector2(_hangar.point(&"engine_half").x, _hangar.point(&"engine_half").z)), "the engine waits half way")
	check(waits.y >= Level.HEADROOM, "up in the air: %.1f" % waits.y)
	_hangar.begin_act(&"engine_on")
	check(not _is_seen("engine") and _is_seen("engine_on") and _is_seen("engine_fire"), "it is in its ship, and lit")
	_hangar.begin_act(&"speaker_on_seat")
	check(not _is_seen("speaker") and _is_seen("speaker_seat"), "the loudspeaker goes from the wall to the seat")
	var canopy: Node3D = _thing("canopy")
	check(canopy.transform.basis.get_euler().length() > 0.5, "the cabin is open")
	_hangar.begin_act(&"ship_ready")
	for tick: int in 180:
		await tree.process_frame
	check(canopy.transform.is_equal_approx(Transform3D.IDENTITY), "and closed: %s" % canopy.transform)
	_hangar.begin_act(&"engine_torn")
	check(not _is_seen("engine_fire"), "it goes out")
	var engine: MeshInstance3D = _thing("engine_on") as MeshInstance3D
	var least: float = INF
	for tick: int in 420:
		await tree.process_frame
		least = minf(least, (engine.transform * engine.get_aabb().get_center()).y)
	var last: Vector3 = engine.transform * engine.get_aabb().get_center()
	check(least > 0.7, "it never goes under the floor: %.2f" % least)
	check(last.x > 8.0 and last.y < 0.95, "it has crossed the street: %s" % last)
	_hangar.restore_acts([&"engine_torn", &"engine_on", &"engine_half", &"container_placed", &"engine_on"] as Array[StringName])
	check((engine.transform * engine.get_aabb().get_center()).is_equal_approx(last), "a saved game has it there too")
	_hangar.forget()
	check(_is_seen("engine") and not _is_seen("engine_on") and _is_seen("speaker"), "a new game has it all as it was")
	_hangar.free()


## What is towed turns on its way, so that nothing jumps when the act leaves it there.
func test_what_is_towed_arrives_turned() -> void:
	await _setup(true)
	for stop: Array in [[&"container", &"container_to", &"container_placed"], [&"engine", &"engine_half", &"engine_half"]]:
		_hangar.begin_act(stop[2])
		var yaw: float = _hangar.tow_load(stop[0]).rotation.y
		check(absf(angle_difference(yaw, _hangar.tow_turn(stop[0], stop[1]))) < 0.001, "%s: %.2f" % [stop[1], yaw])
	# The one that is in the ship lies like the one that comes: their boxes, once turned back, are as long.
	var back: Basis = Basis(Vector3.UP, -_hangar.tow_turn(&"engine", &"engine_to"))
	var mounted: AABB = _box_in(_thing("engine_on") as MeshInstance3D, back)
	check(mounted.size.z > 5.0 and mounted.size.x < 2.4, "along the ship: %s" % mounted.size)
	var turn: float = _hangar.tow_load(&"engine").rotation.y
	var loose: AABB = _box_in(_thing("engine") as MeshInstance3D, Basis(Vector3.UP, -turn))
	check(loose.size.z > 5.0 and loose.size.x < 2.6, "and along itself: %s" % loose.size)
	check(is_nan(_hangar.tow_turn(&"engine", &"ship")), "nothing else is said")
	_hangar.free()


## Of all the corners of a mesh, seen with that turn.
func _box_in(part: MeshInstance3D, turn: Basis) -> AABB:
	var box: AABB = AABB()
	for corner: Vector3 in part.mesh.get_faces():
		var at: Vector3 = turn * (part.global_basis * corner)
		box = box.expand(at) if box.has_surface() or box.position != Vector3.ZERO else AABB(at, Vector3.ZERO)
	return box


## Whoever looks at the board has a phone in the hand: one of its hooks has nothing.
func test_the_board_can_be_read() -> void:
	const LEAST: float = 13.0
	await _setup(true)
	var view: Transform3D = _hangar.shot(&"hangar_board")
	var board: AABB = (_thing("board") as MeshInstance3D).get_aabb()
	var far: float = (view.affine_inverse() * board.get_center()).z
	var metre: float = 720.0 / (2.0 * -far * tan(deg_to_rad(Cutscene.FOV) / 2.0))
	check(metre * 0.066 >= LEAST, "its figures have %.0f pixels" % (metre * 0.066))
	check(metre * board.size.z < 1280.0, "it is seen from side to side")
	_hangar.free()


func _thing(id: String) -> Node3D:
	return _hangar.find_children(id, "MeshInstance3D", true, false)[0] as Node3D


func _is_seen(id: String) -> bool:
	return _thing(id).is_visible_in_tree()


func _hits(at: Vector3) -> bool:
	var cylinder: CylinderShape3D = CylinderShape3D.new()
	cylinder.radius = 0.4
	cylinder.height = 1.6
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = cylinder
	query.transform.origin = at + Vector3.UP * 0.95
	query.collision_mask = Level.LAYER_WORLD | Level.LAYER_BARRIER
	return not _hangar.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func _setup(is_story: bool) -> void:
	_hangar = Place.create(&"hangar") as Hangar
	tree.root.add_child(_hangar)
	_hangar.set_story(is_story)
	await tree.physics_frame
	await tree.physics_frame


## They are apart from the room, which was built without them: neither twice nor missing, in the endless mode and after each act.
func test_what_can_be_moved_is_there_once() -> void:
	await _setup(false)
	for id: StringName in [&"engine", &"engine_on", &"container", &"speaker", &"speaker_seat"] as Array[StringName]:
		check(_hangar._model.get_node_or_null(NodePath(id)) == null, "the model of the room has no %s" % id)
	_check_seen("endless", true, false, true)
	_hangar.set_story(true)
	_check_seen("story", true, false, true)
	_hangar.begin_act(&"engine_on")
	_check_seen("engine_on", false, true, true)
	_hangar.begin_act(&"speaker_on_seat")
	_check_seen("speaker_on_seat", false, true, false)
	_hangar.free()


func _check_seen(when: String, is_engine_loose: bool, is_engine_on: bool, is_speaker_on_wall: bool) -> void:
	check(_hangar.tow_load(&"container").is_visible_in_tree(), "%s: the container" % when)
	check_eq(_hangar.tow_load(&"engine").is_visible_in_tree(), is_engine_loose, "%s: the engine on its stand" % when)
	check_eq((_hangar.get_node(^"engine_on") as Node3D).is_visible_in_tree(), is_engine_on, "%s: the engine in the ship" % when)
	check_eq((_hangar.get_node(^"speaker") as Node3D).is_visible_in_tree(), is_speaker_on_wall, "%s: the loudspeaker on the wall" % when)
	check_eq((_hangar.get_node(^"speaker_seat") as Node3D).is_visible_in_tree(), not is_speaker_on_wall, "%s: the loudspeaker in its seat" % when)


## Their shadow is not in the light of the floor, in any mode: without one of their own they would seem to float.
func test_what_can_be_moved_throws_its_own_shadow() -> void:
	for is_story: bool in [false, true] as Array[bool]:
		await _setup(is_story)
		await tree.process_frame
		for id: StringName in Hangar.LOADS:
			var load_node: Node3D = _hangar.tow_load(id)
			check((load_node.get_node(^"ContactShadow") as Node3D).is_visible_in_tree(), "%s, story %s: the floor is dark under it" % [id, is_story])
			check((load_node.get_child(0) as MeshInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "%s, story %s: it throws one" % [id, is_story])
		_hangar.free()

## What is modelled once for both sides can be turned, but not mirrored, if it has something written: the same place of the
## textures would go around one way on a side and the other way on the other one.
func test_the_numbers_of_the_loads_can_be_read_on_both_sides() -> void:
	for written: Array in [[&"container", Vector3(0.95, 1.05, 0.0)], [&"engine", Vector3(0.75, 0.02, -1.36)]] as Array[Array]:
		var arrays: Array = (Hangar.LOAD_MODELS[written[0]] as Mesh).surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var ways: Dictionary[Vector2i, bool] = {}
		var seen: int = 0
		var mirrored: int = 0
		for i: int in range(0, order.size(), 3):
			var middle: Vector3 = (points[order[i]] + points[order[i + 1]] + points[order[i + 2]]) / 3.0
			var away: Vector3 = (Vector3(absf(middle.x), middle.y, middle.z) - (written[1] as Vector3)).abs()
			if away.x > 0.12 or away.y > 0.5 or away.z > 0.45:
				continue
			seen += 1
			var area: float = (uv[order[i + 1]] - uv[order[i]]).cross(uv[order[i + 2]] - uv[order[i]])
			var place: Vector2i = Vector2i(((uv[order[i]] + uv[order[i + 1]] + uv[order[i + 2]]) / 3.0 * 8192.0).round())
			if ways.get_or_add(place, area > 0.0) != (area > 0.0):
				mirrored += 1
		check(seen > 3, "%s: nothing is seen where its number is" % written[0])
		check(mirrored == 0, "%s: %d of the %d triangles of its numbers are mirrored" % [written[0], mirrored, seen])

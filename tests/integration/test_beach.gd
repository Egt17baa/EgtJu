extends TestCase
## The rock: what the story and the endless mode need from it. What every level has to be is in test_levels.gd.

## All the names that the script uses there: pasos-nuevos.md, section 8.
const STANDING: Array[StringName] = [&"lock_out", &"out_1", &"in_1", &"out_2", &"in_2", &"out_3", &"in_3", &"recorder", &"chairs_side", &"stones",
		&"field_start", &"guard_1", &"guard_2", &"guard_3", &"guard_4", &"back_1", &"land_1", &"back_2", &"land_2", &"back_3", &"land_3", &"back_4", &"land_4"]
const LEAPS: Array[Array] = [[&"out_1", &"in_1"], [&"out_2", &"in_2"], [&"out_3", &"in_3"], [&"back_1", &"land_1"], [&"back_2", &"land_2"], [&"back_3", &"land_3"],
		[&"back_4", &"land_4"]]
const SHOTS: Array[StringName] = [&"beach_airlock", &"beach_wide", &"beach_plate", &"beach_salute", &"beach_chairs_view"]
const FIELD: Vector2 = Vector2(40.0, 35.0)
const FROM_CHAIRS: float = 25.0
## Radius of the ring that a leap ends in.
const LANDING: float = 2.0

var _beach: Beach


func test_it_has_every_name_of_the_script() -> void:
	await _setup(true)
	var space: PhysicsDirectSpaceState3D = _beach.get_world_3d().direct_space_state
	for id: StringName in STANDING:
		var at: Vector3 = _beach.point(id)
		check(at.is_finite() and at.y == 0.0, "%s is a point of the floor: %s" % [id, at])
		check(_beach.edge_distance(_flat(at)) > 0.7, "%s: %.2f m from the edge" % [id, _beach.edge_distance(_flat(at))])
		check(not _hits(space, at), "%s: the player fits" % id)
	for id: StringName in [&"chairs", &"hole"] as Array[StringName]:
		check(_beach.point(id).is_finite(), "%s can be looked at" % id)
	check_eq(_beach.point(&"nothing"), Vector3.INF, "what is not known is nowhere")
	check(_beach.tow_load(&"engine") == null, "nothing is towed here")
	for id: StringName in SHOTS:
		check(_beach.shot(id) != Transform3D.IDENTITY, "%s has a framing" % id)
	_beach.free()


## Low leaves out the small pieces, but not the neck of a bolt: the grip of its cable would be left in the air.
func test_the_cables_hold_to_their_bolts_in_low() -> void:
	await _setup(true)
	_beach.apply_quality(SettingsData.Quality.LOW)
	var is_held: bool = false
	for part: MeshInstance3D in _beach.find_children("hull_steel*", "MeshInstance3D", true, false) as Array[Node]:
		is_held = is_held or part.is_visible_in_tree()
	check(is_held, "the steel of the bolts is seen")
	_beach.free()


## The chairs, 25 m, and a free field of 40 by 35 m.
func test_the_field_is_wide_and_far_from_the_chairs() -> void:
	await _setup(true)
	var field: PackedVector2Array = _beach.area(&"field")
	for x: float in [-0.5, 0.0, 0.5] as Array[float]:
		for z: float in [-0.5, 0.0, 0.5] as Array[float]:
			check(Geometry2D.is_point_in_polygon(Vector2(FIELD.x * x, FIELD.y * z), field), "the field has %.0f, %.0f" % [FIELD.x * x, FIELD.y * z])
	var chairs: Vector3 = _beach.point(&"chairs")
	for id: StringName in [&"guard_1", &"guard_2", &"guard_3", &"guard_4"] as Array[StringName]:
		var at: Vector3 = _beach.point(id)
		check(at.distance_to(Vector3(chairs.x, 0.0, chairs.z)) >= FROM_CHAIRS, "%s: %.1f m from the chairs" % [id, at.distance_to(chairs)])
		check(at.z > chairs.z and at.z < _beach.point(&"field_start").z, "%s is between them and the field" % id)
		check(Geometry2D.is_point_in_polygon(_flat(at), field), "%s can fight from there" % id)
	_beach.free()


## Eight pieces: from the airlock and back to it. On the two where one fights there is room for it.
func test_every_leap_goes_from_a_piece_of_ground_to_another() -> void:
	await _setup(true)
	for leap: Array in LEAPS:
		var from: Vector3 = _beach.point(leap[0])
		var to: Vector3 = _beach.point(leap[1])
		var gap: float = 0.0
		var steps: int = ceili(from.distance_to(to) / 0.25)
		for i: int in steps:
			gap += 0.25 if _beach.edge_distance(_flat(from.lerp(to, float(i) / steps))) < 0.0 else 0.0
		check(gap > 4.0, "%s: %.1f m of nothing" % [leap[0], gap])
		check(gap < 34.0, "%s: %.1f m can be crossed" % [leap[0], gap])
		for i: int in 8:
			var beside: Vector2 = _flat(to) + Vector2.from_angle(TAU * i / 8.0) * LANDING
			check(_beach.edge_distance(beside) > 0.0, "%s: there is ground around" % leap[1])
	for id: StringName in [&"ledge_1", &"ledge_2"] as Array[StringName]:
		var box: Rect2 = Rect2(_beach.area(id)[0], Vector2.ZERO)
		for corner: Vector2 in _beach.area(id):
			box = box.expand(corner)
		check(minf(box.size.x, box.size.y) >= 14.0, "%s: %s" % [id, box.size])
	check(_beach.area(&"").is_empty() and _beach.area(&"nothing").is_empty(), "with no name it is all of it")
	_beach.free()


## A fight in one of the pieces: all that appears is there, and it can be reached.
func test_a_fight_stays_in_its_area() -> void:
	await _setup(true)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 3
	for entry: Array in [[&"field", &"field_start", 900], [&"ledge_1", &"land_1", 90], [&"ledge_2", &"land_2", 90]]:
		_beach.gather_in(entry[0])
		await tree.physics_frame
		await tree.physics_frame
		var area: PackedVector2Array = _beach.area(entry[0])
		for i: int in 60:
			var at: Vector3 = _beach.random_point(random, 1.0)
			check(Geometry2D.is_point_in_polygon(_flat(at), area), "%s: %s" % [entry[0], at])
		check(_beach.is_inside(_beach.point(entry[1]) + Vector3.UP * 0.4), "%s: scrap can be there" % entry[0])
		var ground: WalkGrid = WalkGrid.new(_beach.get_world_3d().direct_space_state, _beach.point(entry[1]), 1.0)
		check(ground.free_places.size() >= (entry[2] as int), "%s: %d places" % [entry[0], ground.free_places.size()])
		for place: Vector3 in ground.free_places:
			check(Geometry2D.is_point_in_polygon(_flat(place), area), "%s: nobody walks to %s" % [entry[0], place])
	_beach.gather_in(&"")
	await tree.physics_frame
	check(_beach.is_inside(_beach.point(&"land_2") + Vector3.UP * 0.4) and _beach.is_inside(_beach.point(&"field_start") + Vector3.UP * 0.4), "all of it again")
	_beach.free()


## Where the game once took them for being out of the rock, in the middle of it: the ray of the engine went right through a corner.
func test_the_middle_of_the_rock_is_never_out_of_it() -> void:
	await _setup(true)
	_beach.gather_in(&"field")
	check(_beach.edge_distance(Vector2(-8.15387, 9.854844)) > 5.0, "%.3f m" % _beach.edge_distance(Vector2(-8.15387, 9.854844)))
	var outline: PackedVector2Array = Level._closed(_beach.area(&"field")).get_baked_points()
	var wrong: int = 0
	for corner: Vector2 in outline:
		var inwards: Vector2 = corner.lerp(Level._middle_of(_beach.area(&"field")), 0.01)
		wrong += int(Level._is_within(outline, inwards) != Geometry2D.is_point_in_polygon(inwards, outline))
	check(wrong <= 1, "%d of %d points are told apart" % [wrong, outline.size()])
	_beach.free()


func test_the_endless_mode_has_nothing_of_the_story() -> void:
	await _setup(false)
	check(_beach.edge_distance(_flat(_beach.point(&"field_start"))) > 0.0, "the rock is there")
	check(_beach.edge_distance(_flat(_beach.point(&"land_1"))) < 0.0, "nobody goes to the other pieces")
	check(_seen().is_empty(), "nothing is seen: %s" % [_seen()])
	check(not _hits(_beach.get_world_3d().direct_space_state, _beach.point(&"chairs") * Vector3(1.0, 0.0, 1.0)), "nor solid")
	_beach.set_story(true)
	check(_seen().size() >= 8, "all of it in the story: %s" % [_seen()])
	_beach.set_story(false)
	check(_seen().is_empty(), "and none again")
	_beach.free()


func test_what_the_acts_do_stays() -> void:
	await _setup(true)
	check(&"plate" in _seen() and &"tag" in _seen(), "the plate and its token")
	_beach.begin_act(&"take_tag")
	check(&"plate" in _seen() and &"tag" not in _seen(), "only the token goes")
	_beach.begin_act(&"take_plate")
	check(&"plate" not in _seen() and &"stones" in _seen(), "the stones stay")
	var guards: int = _guards_seen()
	check_eq(guards, 3, "the last one is there only if it was forgiven")
	_beach.begin_act(&"guard_4_stays")
	check_eq(_guards_seen(), 4, "then it is")
	_beach.begin_act(&"guards_fight")
	check_eq(_guards_seen(), 0, "the real ones take their place")
	_beach.forget()
	check(&"plate" in _seen() and &"tag" in _seen(), "a new game has it all")
	check_eq(_guards_seen(), 3, "and them")
	_beach.free()


func test_the_ground_of_the_way_there_falls() -> void:
	await _setup(true)
	var falls: Node3D = _beach.find_children("falls", "MeshInstance3D", true, false)[0] as Node3D
	var on_it: Vector2 = _flat(_beach.point(&"out_3"))
	check(_beach.edge_distance(on_it) > 0.0, "it is there")
	_beach.begin_act(&"out_falls")
	check(_beach.edge_distance(on_it) < 0.0, "nobody goes there any more")
	for tick: int in 60:
		await tree.process_frame
	check(falls.visible and falls.position.y < -0.5, "it is seen falling: %s" % falls.position)
	for tick: int in 420:
		await tree.process_frame
	check(not falls.visible, "it is gone")
	_beach.forget()
	check(falls.visible and falls.position.is_zero_approx() and _beach.edge_distance(on_it) > 0.0, "a new game has it")
	_beach.restore_acts([&"lock_opens", &"out_falls"] as Array[StringName])
	check(not falls.visible, "a saved one does not, and nothing moves")
	var leaf: Node3D = _beach.find_children("leaf_a", "MeshInstance3D", true, false)[0] as Node3D
	check(absf(leaf.position.z) > 3.0, "its airlock is open")
	_beach.free()


## The place says how much things weigh and how fast one walks: nobody else keeps those numbers.
func test_says_its_own_weight() -> void:
	var numbers: Dictionary = (Beach as GDScript).get_script_constant_map()
	check_eq(numbers.get("WALK_SPEED"), 8.0, "one goes a bit slower over the dust")
	var gravity: float = numbers.get("GRAVITY")
	check(gravity > 0.1 and gravity < 0.6, "little weight: %.2f" % gravity)


## Whoever reads it has a phone in the hand.
func test_the_plate_can_be_read() -> void:
	const SCREEN: Vector2 = Vector2(1280.0, 720.0)
	const LEAST: float = 22.0
	await _setup(true)
	var view: Transform3D = _beach.shot(&"beach_plate")
	var lines: Array[Node] = _beach.find_children("plate", "MeshInstance3D", true, false)[0].find_children("*", "Label3D", true, false)
	check_eq(lines.map(func(line: Node) -> String: return (line as Label3D).text), ["VEGA-7", "place.plate"], "two lines")
	var before: String = Texts.language()
	for language: String in Texts.LANGUAGES:
		TranslationServer.set_locale(language)
		await tree.process_frame
		for node: Node in lines:
			var line: Label3D = node as Label3D
			var box: AABB = line.get_aabb()
			var at: Vector3 = view.affine_inverse() * line.global_transform * box.get_center()
			var letters: float = line.font_size * line.pixel_size * 0.7
			var pixels: float = letters / (-at.z * tan(deg_to_rad(Cutscene.FOV) / 2.0) * 2.0) * SCREEN.y
			check(pixels >= LEAST, "%s, %s: letters of %.0f pixels" % [language, line.text, pixels])
			check(box.size.x < 1.3, "%s, %s: it is on the plate, %.2f m long" % [language, line.text, box.size.x])
	TranslationServer.set_locale(before)
	_beach.free()


func _guards_seen() -> int:
	return _beach.find_children("Guard*", "Node3D", false, false).filter(func(guard: Node3D) -> bool: return guard.visible).size()


## Of what is only in the story.
func _seen() -> Array[StringName]:
	var result: Array[StringName] = []
	for id: String in ["chairs", "stones", "plate", "tag", "recorder", "rope", "rope_falls", "prints", "prints_fall", "Guard*"] as Array[String]:
		for node: Node in _beach.find_children(id, "Node3D", true, false):
			if (node as Node3D).is_visible_in_tree():
				result.append(node.name)
	return result


func _hits(space: PhysicsDirectSpaceState3D, at: Vector3) -> bool:
	var cylinder: CylinderShape3D = CylinderShape3D.new()
	cylinder.radius = 0.4
	cylinder.height = 1.6
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = cylinder
	query.transform.origin = at + Vector3.UP * 0.95
	query.collision_mask = Level.LAYER_WORLD | Level.LAYER_BARRIER
	return not space.intersect_shape(query, 1).is_empty()


func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func _setup(is_story: bool) -> void:
	_beach = Place.create(&"beach") as Beach
	tree.root.add_child(_beach)
	_beach.set_story(is_story)
	await tree.physics_frame
	await tree.physics_frame

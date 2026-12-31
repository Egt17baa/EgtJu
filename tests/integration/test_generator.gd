extends TestCase
## The generator of a place: what is touched and what is seen of it, without any rule.

const AT: Vector3 = Vector3(4, 0, 3)
const MIDDLE: Vector3 = Vector3(0, 1.3, 0)

var _arena: Arena
var _generator: Generator
var _fed: Array[Debris] = []
var _fed_at: Array[Vector3] = []


# ---- What stops at it

func test_a_launched_piece_feeds_it_once_from_any_side() -> void:
	await _setup()
	for way: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT] as Array[Vector3]:
		_fed.clear()
		_fed_at.clear()
		var piece: Debris = _throw(AT + MIDDLE - way * 6.0, way)
		await _ticks(40)
		check_eq(_fed, [piece] as Array[Debris], "from %s" % way)
		check(not _fed_at.is_empty() and _fed_at[0].distance_to(AT + MIDDLE) < Generator.BODY_RADIUS + 0.6, "where it hit")
		check_eq(piece.state, Debris.State.LOOSE, "nobody has taken it: it bounces")
		piece.free()
	_teardown()


## It is thrown from the circle, at a step from it.
func test_a_piece_from_very_close_feeds_it_too() -> void:
	await _setup()
	var piece: Debris = _throw(AT + MIDDLE + Vector3(0, 0, Generator.BODY_RADIUS + 0.8), Vector3.FORWARD)
	await _ticks(10)
	check_eq(_fed, [piece] as Array[Debris])
	_teardown()


func test_what_misses_it_or_only_rolls_does_not_feed_it() -> void:
	await _setup()
	_throw(AT + MIDDLE + Vector3(3, 0, 6), Vector3.FORWARD)
	var loose: Debris = _add(AT + Vector3(0, 0.5, 2.4))
	loose.linear_velocity = Vector3(0, 0, -9)
	await _ticks(60)
	check(_fed.is_empty(), "nothing")
	_teardown()


func test_the_same_piece_feeds_it_again_when_it_is_thrown_again() -> void:
	await _setup()
	var piece: Debris = _throw(AT + MIDDLE + Vector3(0, 0, 6), Vector3.FORWARD)
	await _ticks(40)
	piece.capture(Vector3.UP)
	await _ticks(2)
	piece.launch(Transform3D(Basis.IDENTITY, AT + MIDDLE + Vector3(6, 0, 0)), Vector3.LEFT, 1.0)
	await _ticks(40)
	check_eq(_fed.size(), 2)
	_teardown()


func test_it_is_solid_but_not_for_the_camera() -> void:
	await _setup()
	var space: PhysicsDirectSpaceState3D = _arena.get_world_3d().direct_space_state
	var from: Vector3 = AT + Vector3(0, 1.2, 5)
	var to: Vector3 = AT + Vector3(0, 1.2, -5)
	for mask: int in [_shot_mask(), Level.LAYER_WORLD | Level.LAYER_BARRIER, Debris.LAUNCHED_MASK] as Array[int]:
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask))
		check(not hit.is_empty(), "it stops what looks for %d" % mask)
	var seen: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Level.LAYER_WORLD | Level.LAYER_CAMERA))
	check(seen.is_empty(), "the camera goes through: what covers the player is seen through")
	_teardown()


func test_the_player_walks_up_to_it_and_no_further() -> void:
	await _setup()
	var player: Player = Player.new()
	player.position = AT + Vector3(0, 0, 6)
	_arena.add_child(player)
	player.intent = PlayerIntent.new()
	player.intent.move = Vector2(0, 1)
	await _ticks(120)
	var away: float = Vector2(player.position.x - AT.x, player.position.z - AT.z).length()
	check(away > Generator.BODY_RADIUS, "out of it: %.2f" % away)
	check(away < Generator.RADIUS - 0.5, "well within its circle: %.2f" % away)
	check(_generator.covers(player.position), "so it is fed from where one bumps into it")
	_teardown()


## A rain of scrap must not leave a heap in the air.
func test_nothing_stays_on_top() -> void:
	await _setup()
	var pieces: Array[Debris] = []
	for i: int in 6:
		pieces.append(_add(AT + Vector3(-0.5 + 0.2 * i, 4.0 + i, 0.1 * i)))
	await _ticks(300)
	for piece: Debris in pieces:
		check(piece.position.y < 1.6, "it falls to the floor: %.2f" % piece.position.y)
	_teardown()


# ---- The circle

func test_its_circle() -> void:
	await _setup()
	check(_generator.covers(AT), "its middle")
	check(_generator.covers(AT + Vector3(Generator.RADIUS - 0.05, 1.0, 0)), "its edge, at any height")
	check(not _generator.covers(AT + Vector3(0, 0, Generator.RADIUS + 0.05)), "not beyond it")
	_teardown()


func test_it_looks_at_what_it_is_told() -> void:
	await _setup()
	_generator.present(Vector3(1, 0.5, 2), Vector3(9, 4, 2))
	check_eq(_generator.global_position, Vector3(1, 0.5, 2), "with its floor")
	check((-_generator.global_basis.z).is_equal_approx(Vector3.RIGHT), "upright, whatever the height: %s" % -_generator.global_basis.z)
	_generator.present(AT, AT)
	check(_generator.global_basis.is_finite(), "towards itself")
	_teardown()


# ---- What it swallows

func test_it_swallows_a_piece_at_once() -> void:
	await _setup()
	var piece: Debris = _add(AT + Vector3(0, 1.0, 2.2))
	_generator.swallow(piece)
	check(piece.state != Debris.State.LOOSE, "nobody else can take it")
	check_eq(piece.collision_layer, 0, "nor is it in the way")
	var ticks: int = 0
	var last: float = INF
	while is_instance_valid(piece) and ticks < 60:
		last = piece.visual_scale
		await _ticks(1)
		ticks += 1
	check(ticks / 60.0 <= 0.35, "gone in %.2f s" % (ticks / 60.0))
	check(last < 0.35, "small by then: %.2f" % last)
	check(_fed.is_empty(), "that is not to feed it: who hands it over already knows")
	_teardown()


func test_it_flies_into_the_mouth() -> void:
	await _setup()
	for from: Vector3 in [Vector3(0, 1.0, 2.2), Vector3(0, 1.0, -2.2), Vector3(2.3, 2.0, 0)] as Array[Vector3]:
		var piece: Debris = _add(AT + from)
		_generator.swallow(piece)
		var last: Vector3 = Vector3.ZERO
		while is_instance_valid(piece):
			last = piece.global_position
			await _ticks(1)
		check(last.distance_to(_generator.to_global(Generator.MOUTH)) < 0.6, "from %s it ends at %.2f m" % [from, last.distance_to(_generator.to_global(Generator.MOUTH))])
	_teardown()


func test_twelve_at_once_and_what_has_just_hit_it() -> void:
	await _setup()
	_generator.fed.connect(func(piece: Debris, _at: Vector3) -> void: _generator.swallow(piece))
	for i: int in 11:
		_generator.swallow(_add(AT + Vector3(2, 1, 0).rotated(Vector3.UP, i * TAU / 11)))
	_throw(AT + MIDDLE + Vector3(0, 0, 2), Vector3.FORWARD)
	await _ticks(4)
	check_eq(_fed.size(), 1)
	await _ticks(24)
	check_eq(Debris.active.size(), 0, "all gone")
	_teardown()


func test_a_piece_that_is_handed_twice_or_goes_away_meanwhile() -> void:
	await _setup()
	var piece: Debris = _add(AT + Vector3(0, 1, 2))
	_generator.swallow(piece)
	_generator.swallow(piece)
	var other: Debris = _add(AT + Vector3(0, 1, -2))
	_generator.swallow(other)
	await _ticks(3)
	other.free()
	await _ticks(30)
	check_eq(Debris.active.size(), 0)
	_teardown()


# ---- When it is put away

func test_until_it_is_presented_there_is_nothing() -> void:
	await _setup()
	_generator.stop()
	check(not _generator.visible, "nor is it seen")
	check(not _generator.covers(AT), "no circle either")
	var piece: Debris = _throw(AT + MIDDLE + Vector3(0, 0, 6), Vector3.FORWARD)
	await _ticks(20)
	check(_fed.is_empty() and piece.position.z < AT.z, "what is thrown goes through its place")
	_generator.present(AT, AT + Vector3.BACK)
	await _ticks(2)
	piece = _throw(AT + MIDDLE + Vector3(0, 0, 6), Vector3.FORWARD)
	await _ticks(20)
	check_eq(_fed.size(), 1, "and it comes back")
	_teardown()


func test_what_it_was_swallowing_goes_with_it() -> void:
	await _setup()
	_generator.swallow(_add(AT + Vector3(0, 1, 2)))
	await _ticks(3)
	_generator.stop()
	await _ticks(2)
	check_eq(Debris.active.size(), 0)
	_teardown()


# ---- What is seen

func test_the_gauge_goes_to_the_charge() -> void:
	await _setup()
	_generator.show_state(0.5, false, 0)
	check_near(_seen(&"charge"), 0.5, 0.001, "at once, when it has just been presented")
	_generator.show_state(0.75, false, 0)
	await _frames(2)
	check(_seen(&"charge") > 0.5 and _seen(&"charge") < 0.75, "little by little afterwards")
	await _frames(90)
	check_near(_seen(&"charge"), 0.75, 0.001)
	check_eq(_seen(&"running"), 0.0)
	_teardown()


func test_it_turns_only_while_it_runs() -> void:
	await _setup()
	_generator.show_state(0.0, false, 0)
	await _frames(10)
	check_eq(_seen(&"turn"), 0.0, "empty, it is still")
	_generator.show_state(1.0, true, 0)
	await _frames(120)
	check_near(_seen(&"running"), 1.0, 0.001)
	check(_seen(&"turn") > 0.5, "it turns: %.2f" % _seen(&"turn"))
	_teardown()


func test_what_is_restored_shows() -> void:
	await _setup()
	for times: int in 4:
		_generator.present(AT, AT + Vector3.BACK)
		_generator.show_state(0.0, false, times)
		check_near(_seen(&"restored"), times, 0.001)
	_generator.show_state(0.0, false, 9)
	await _frames(120)
	check_near(_seen(&"restored"), 3.0, 0.001, "no more than what there is")
	_teardown()


func test_no_real_light_but_in_high_and_only_while_it_shines() -> void:
	var before: SettingsData = Settings.data
	Settings.data = SettingsData.new()
	await _setup()
	var lights: Array[Node] = _generator.find_children("*", "Light3D", true, false)
	check_eq(lights.size(), 1)
	var light: Light3D = lights[0]
	check(not light.shadow_enabled, "without shadows")
	for quality: SettingsData.Quality in [SettingsData.Quality.LOW, SettingsData.Quality.MEDIUM, SettingsData.Quality.HIGH] as Array[SettingsData.Quality]:
		Settings.data.quality = quality
		Settings.changed.emit()
		_generator.show_state(1.0, true, 0)
		await _frames(60)
		check_eq(light.visible, quality == SettingsData.Quality.HIGH, "quality %d" % quality)
	_generator.present(AT, AT + Vector3.BACK)
	_generator.show_state(0.0, false, 0)
	await _frames(2)
	check(not light.visible, "empty, it lights nothing")
	Settings.data = before
	Settings.changed.emit()
	_teardown()


func test_fewer_flashes() -> void:
	var before: SettingsData = Settings.data
	Settings.data = SettingsData.new()
	await _setup()
	var most: Array[float] = []
	for reduced: bool in [false, true] as Array[bool]:
		Settings.data.reduce_flashes = reduced
		Settings.changed.emit()
		_generator.present(AT, AT + Vector3.BACK)
		_generator.show_state(0.5, false, 0)
		for i: int in 6:
			_generator.swallow(_add(AT + Vector3(0, 1, 2)))
		var peak: float = 0.0
		for i: int in 40:
			await _ticks(1)
			peak = maxf(peak, _seen(&"gulp"))
		most.append(peak)
	check(most[0] > 0.3, "what goes in is seen: %.2f" % most[0])
	check(most[1] < most[0] * 0.4, "and hardly, with fewer flashes: %.2f" % most[1])
	Settings.data = before
	Settings.changed.emit()
	_teardown()


## Triangles, height and number of things that are drawn.
func test_what_it_costs() -> void:
	await _setup()
	_generator.show_state(1.0, true, 3)
	var triangles: float = 0.0
	var draws: int = 0
	for part: MeshInstance3D in _generator.find_children("*", "MeshInstance3D", true, false) as Array[Node]:
		draws += part.mesh.get_surface_count()
		for surface: int in part.mesh.get_surface_count():
			var arrays: Array = part.mesh.surface_get_arrays(surface)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			triangles += (indices.size() if not indices.is_empty() else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3.0
		if part.name == &"Body":
			check(part.mesh.get_aabb().end.y < 2.6, "lower than the camera: %.2f" % part.mesh.get_aabb().end.y)
	check(triangles <= 12000, "%d triangles" % triangles)
	check(draws <= 6, "%d draws" % draws)
	_teardown()


# ----

func _setup() -> void:
	_arena = Arena.new()
	tree.root.add_child(_arena)
	_generator = Generator.new()
	_arena.add_child(_generator)
	_generator.present(AT, AT + Vector3.BACK)
	_fed.clear()
	_fed_at.clear()
	_generator.fed.connect(func(piece: Debris, at: Vector3) -> void:
		_fed.append(piece)
		_fed_at.append(at))
	await _ticks(2)


func _teardown() -> void:
	_arena.free()


func _add(at: Vector3) -> Debris:
	var piece: Debris = Debris.create(Debris.Kind.CRATE)
	piece.position = at
	_arena.add_child(piece)
	return piece


func _throw(from: Vector3, way: Vector3) -> Debris:
	var piece: Debris = _add(from)
	piece.capture(Vector3.UP)
	piece.launch(Transform3D(Basis.IDENTITY, from), way, 1.0)
	return piece


func _seen(what: StringName) -> float:
	return (_generator.get_node("Body") as MeshInstance3D).get_instance_shader_parameter(what)


func _ticks(count: int) -> void:
	for i: int in count:
		await tree.physics_frame


func _frames(count: int) -> void:
	for i: int in count:
		await tree.process_frame


## The shots of the enemies.
static func _shot_mask() -> int:
	return Level.LAYER_WORLD | Level.LAYER_BARRIER | Player.LAYER_PLAYER

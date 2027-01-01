extends TestCase
## What moves in the plaza: what it does, what a fight makes of it, and that it is never in the way.

const TICK: float = 1.0 / 60.0

var _plaza: Plaza


func test_the_gardeners_hide_in_their_pots_while_there_is_a_fight() -> void:
	await _setup()
	var life: PlazaLife = _plaza.creatures
	_run(life, 4.0)
	check(life.gardeners.all(func(one: PlazaLife.Gardener) -> bool: return one.hidden == 0.0), "nobody hides without a reason")
	_plaza.be_alarmed(true)
	_run(life, 1.0)
	check(life.gardeners.all(func(one: PlazaLife.Gardener) -> bool: return one.hidden == 1.0), "all of them are in their pots")
	var places: Array = life.gardeners.map(func(one: PlazaLife.Gardener) -> float: return one.z)
	_run(life, 3.0)
	check_eq(life.gardeners.map(func(one: PlazaLife.Gardener) -> float: return one.z), places, "and do not move")
	_plaza.be_alarmed(false)
	_run(life, PlazaLife.CALM_SECONDS + 2.0)
	check(life.gardeners.all(func(one: PlazaLife.Gardener) -> bool: return one.hidden == 0.0), "once it is over they come out")
	_plaza.free()


func test_they_water_and_are_never_where_one_walks() -> void:
	await _setup()
	var life: PlazaLife = _plaza.creatures
	var tipped: float = 0.0
	for i: int in 60 * 60:
		life._process(TICK)
		for one: PlazaLife.Gardener in life.gardeners:
			tipped = maxf(tipped, one.tip)
			if one.z < one.reach.x - 0.1 or one.z > one.reach.y + 0.1:
				check(false, "one is out of its way: %.1f" % one.z)
				_plaza.free()
				return
	check(tipped > PlazaLife.TIP * 0.9, "they water something: %.2f" % tipped)
	for one: PlazaLife.Gardener in life.gardeners:
		for z: float in [one.reach.x, one.reach.y] as Array[float]:
			check(not _plaza.can_reach(Vector2(one.side * PlazaLife.LANE, z)), "nobody walks where it works: %.1f" % z)
	_plaza.free()


## Of the model of the plaza, along the whole lane of each one: neither the plants nor what there is before the houses.
func test_their_lanes_are_clean() -> void:
	const HALF: float = 0.4
	const AHEAD: float = 0.85
	await _setup()
	var shapes: Array[TriangleMesh] = []
	for node: Node in _plaza.find_children("*", "MeshInstance3D", true, false):
		if node.owner != null and (node as MeshInstance3D).mesh != null:
			shapes.append((node as MeshInstance3D).mesh.generate_triangle_mesh())
	check(shapes.size() > 10, "the plaza is there: %d" % shapes.size())
	for i: int in PlazaLife.GARDENERS.size():
		var about: Vector3 = PlazaLife.GARDENERS[i]
		var hits: PackedStringArray = []
		for off: float in [-HALF, -HALF / 2.0, 0.0, HALF / 2.0, HALF] as Array[float]:
			for high: float in [0.1, 0.2, 0.35, 0.5, 0.65, 0.8, 1.0, 1.2] as Array[float]:
				var from: Vector3 = Vector3(about.x * PlazaLife.LANE + off, high, about.y - AHEAD)
				var to: Vector3 = Vector3(from.x, high, about.z + AHEAD)
				for shape: TriangleMesh in shapes:
					var hit: Dictionary = shape.intersect_segment(from, to)
					if not hit.is_empty():
						hits.append("%s" % (hit["position"] as Vector3).snappedf(0.01))
		check(hits.is_empty(), "%d: %s" % [i, hits.slice(0, 6)])
	_plaza.free()


## The bees are the first living beings of the game, and the sentinels lower their weapons before anything alive.
func test_nothing_but_machines_cloth_and_water_moves() -> void:
	await _setup()
	var found: Array = _plaza.creatures.find_children("*", "MultiMeshInstance3D", true, false).map(func(one: Node) -> String: return one.name)
	found.sort()
	check_eq(found, ["Body", "Clothes", "Gardeners", "Rain", "Water"], "whoever adds something alive breaks the story")
	_plaza.free()


func test_a_blow_moves_the_clothes_but_not_in_the_comfort_mode() -> void:
	await _setup()
	var life: PlazaLife = _plaza.creatures
	var clothes: ShaderMaterial = (life.get_node(^"Clothes") as MultiMeshInstance3D).material_override as ShaderMaterial
	var was: bool = Settings.data.comfort
	for is_calm: bool in [true, false] as Array[bool]:
		Settings.data.comfort = is_calm
		_plaza.feel(Level.Feeling.BLOW, Vector3.ZERO, 1.0)
		_run(life, 0.1)
		check_eq((clothes.get_shader_parameter(&"wind") as float) > 1.0, not is_calm, "comfort: %s" % is_calm)
	Settings.data.comfort = was
	_plaza.free()


func test_the_balloon_goes_slowly_over_everything() -> void:
	const HIGHEST_LAMP: float = 8.9
	const BOTTOM: float = 2.2
	await _setup()
	var life: PlazaLife = _plaza.creatures
	var last: Vector3 = life.balloon
	var fastest: float = 0.0
	for i: int in int(PlazaLife.BALLOON_SECONDS * 10.0):
		life._process(0.1)
		fastest = maxf(fastest, life.balloon.distance_to(last) / 0.1)
		last = life.balloon
		if life.balloon.y - BOTTOM < HIGHEST_LAMP:
			check(false, "it touches the lamps")
			break
	check(fastest > 0.2 and fastest < 1.2, "%.2f m/s" % fastest)
	_plaza.free()


func test_the_fountain_runs_low_in_a_fight_and_is_glad_after_it() -> void:
	await _setup()
	var life: PlazaLife = _plaza.creatures
	_plaza.be_alarmed(true)
	_run(life, 3.0)
	check(life.flow < 0.6, "low: %.2f" % life.flow)
	_plaza.be_alarmed(false)
	_plaza.feel(Level.Feeling.CALM, Vector3.ZERO, 1.0)
	var highest: float = 0.0
	for i: int in 60 * 12:
		life._process(TICK)
		highest = maxf(highest, life.flow)
	check(highest > 1.1, "glad: %.2f" % highest)
	check(absf(life.flow - 1.0) < 0.01, "and as always in the end: %.2f" % life.flow)
	_plaza.free()


func test_low_goes_without_them() -> void:
	await _setup()
	_plaza.apply_quality(SettingsData.Quality.LOW)
	check(not _plaza.creatures.visible and not _plaza.creatures.is_processing(), "nothing of it is there")
	_plaza.apply_quality(SettingsData.Quality.HIGH)
	check(_plaza.creatures.visible and _plaza.creatures.is_processing(), "and it comes back")
	var robots: MultiMesh = (_plaza.creatures.get_node(^"Gardeners") as MultiMeshInstance3D).multimesh
	_plaza.apply_quality(SettingsData.Quality.MEDIUM)
	check_eq(robots.visible_instance_count, PlazaLife.FEW_GARDENERS, "medium has less of them")
	var waits: float = _plaza.creatures.gardeners[-1].z
	_run(_plaza.creatures, 2.0)
	check_eq(_plaza.creatures.gardeners[-1].z, waits, "and does not work out the others")
	check(_plaza.creatures.gardeners[0].side != _plaza.creatures.gardeners[1].side, "one on each side")
	_plaza.apply_quality(SettingsData.Quality.HIGH)
	check_eq(robots.visible_instance_count, PlazaLife.GARDENERS.size(), "high has them all")
	_plaza.free()


func _run(life: PlazaLife, seconds: float) -> void:
	for i: int in int(seconds / TICK):
		life._process(TICK)


func _setup() -> void:
	_plaza = Place.create(&"plaza") as Plaza
	tree.root.add_child(_plaza)
	_plaza.creatures.set_process(false)
	# With all that there is.
	_plaza.apply_quality(SettingsData.Quality.HIGH)
	_plaza.creatures.set_process(false)
	await tree.physics_frame


## Each corner of the street says which paint it has, and the first one is white: see pack() in tools/assetlib/bake.py.
func test_every_paint_is_there() -> void:
	const MOST: int = 16
	await _setup()
	var used: Dictionary[int, bool] = {}
	for node: Node in _plaza.find_children("street_*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		var paints: PackedVector3Array = (mesh.surface_get_material(0) as ShaderMaterial).get_shader_parameter(&"paints")
		check(paints.size() > 1 and paints.size() <= MOST, "%s: %d paints" % [node.name, paints.size()])
		check_eq(paints[0], Vector3.ONE, "the first one is white")
		var packed: PackedFloat32Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0]
		for i: int in range(1, packed.size(), 2):
			used[(int(packed[i] + 0.5) >> 16) & (MOST - 1)] = true
		check(used.keys().max() < paints.size(), "%s: none is missing" % node.name)
	check(used.size() > 5, "%d paints in the street" % used.size())
	_plaza.free()

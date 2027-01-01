extends TestCase
## What is alive on the rock of the station: that it is out of the way, what a fight makes of it, and that it contradicts nothing of the story.

const TICK: float = 1.0 / 60.0

var _beach: Beach


func test_the_lamps_are_where_nobody_walks() -> void:
	await _setup()
	var life: BeachLife = _beach.creatures
	check(life.lamps.size() > 16, "there are some: %d" % life.lamps.size())
	check(_beach.can_reach(Vector2(_beach.start.position.x, _beach.start.position.z)), "one walks from the start")
	for at: Vector3 in life.lamps:
		if _beach.can_reach(Vector2(at.x, at.z)):
			check(false, "one is in the way: %s" % at)
			break
	_beach.free()


## The forty chairs and the stones are the ones of a funeral: nothing of a Sunday is near them.
func test_the_lamps_are_not_in_the_clearing() -> void:
	await _setup()
	for at: Vector3 in _beach.creatures.lamps:
		if at.z < Beach.FIELD_NORTH:
			check(false, "one is beyond the field: %s" % at)
	check(true, "all of them")
	_beach.free()


func test_the_lamps_go_out_while_there_is_a_fight() -> void:
	await _setup()
	var life: BeachLife = _beach.creatures
	_run(life, 2.0)
	check_eq(life.dark, 0.0, "lit")
	_beach.be_alarmed(true)
	_run(life, 2.0)
	check_eq(life.dark, 1.0, "out")
	check(life.pulse < 0.5, "and the pods are dim: %.2f" % life.pulse)
	_beach.be_alarmed(false)
	_beach.feel(Level.Feeling.CALM, Vector3.ZERO, 1.0)
	_run(life, BeachLife.CALM_SECONDS + 4.0)
	check(life.dark < 0.1, "they light up again: %.2f" % life.dark)
	_run(life, 8.0)
	check(absf(life.pulse - 1.0) < 0.05, "and all is as always: %.2f" % life.pulse)
	_beach.free()


func test_the_pods_keep_away_from_a_fight_and_come_back() -> void:
	await _setup()
	var life: BeachLife = _beach.creatures
	_run(life, 1.0)
	var before: float = life.pods[0].distance_to(BeachLife.MIDDLE)
	_beach.be_alarmed(true)
	_run(life, 12.0)
	check(life.pods[0].distance_to(BeachLife.MIDDLE) > before * 1.25, "further")
	_beach.be_alarmed(false)
	_run(life, 25.0)
	check(absf(life.pods[0].distance_to(BeachLife.MIDDLE) - before) < 4.0, "and back")
	_beach.free()


func test_a_blow_is_felt_and_goes_away() -> void:
	await _setup()
	var life: BeachLife = _beach.creatures
	_beach.feel(Level.Feeling.BLOW, Vector3(4.0, 0.0, 2.0), 0.9)
	check_eq(life.shock, 0.9, "the lamps feel it")
	_run(life, 1.5)
	check_eq(life.shock, 0.0, "not for long")
	Settings.data.comfort = true
	_beach.feel(Level.Feeling.BLOW, Vector3(4.0, 0.0, 2.0), 0.9)
	Settings.data.comfort = false
	check_eq(life.shock, 0.0, "not in the comfort mode")
	_beach.free()


func test_the_pods_are_far_and_slow() -> void:
	const NEAREST: float = 45.0
	const FASTEST: float = 1.6
	await _setup()
	var life: BeachLife = _beach.creatures
	var last: PackedVector3Array = life.pods.duplicate()
	for i: int in int(BeachLife.ARC_SECONDS):
		life._process(1.0)
		for k: int in last.size():
			var at: Vector3 = life.pods[k]
			if at.distance_to(last[k]) > FASTEST or Vector2(at.x, at.z).distance_to(Vector2(0.0, -16.0)) < NEAREST:
				check(false, "%d: %s, from %s" % [k, at, last[k]])
				_beach.free()
				return
		last = life.pods.duplicate()
	check(true, "all around")
	_beach.free()


## In any moment of their turn, and in a fight too: from the field, the slabs of the story, the top of its leaps and the views of its shots.
func test_the_pods_are_never_near_who_plays() -> void:
	const NEAREST: float = 30.0
	var behind: float = Vector2(CameraRig.DISTANCE, CameraRig.HEIGHT).length() + CameraRig.SHOULDER
	await _setup()
	var life: BeachLife = _beach.creatures
	for id: StringName in [&"beach_airlock", &"beach_wide", &"beach_plate", &"beach_salute"] as Array[StringName]:
		check(_beach.shot(id) != Transform3D.IDENTITY, "there is %s" % id)
	for away: float in [0.0, 1.0] as Array[float]:
		life.away = away
		for k: int in BeachLife.PODS.size():
			var least: float = INF
			var when: float = 0.0
			for second: int in range(0, int(BeachLife.ARC_SECONDS), 2):
				var far: float = _far_from_who_plays(BeachLife.pod_at(BeachLife.PODS[k], second, 1.0 + BeachLife.AWAY * away), behind)
				if far < least:
					least = far
					when = second
			check(least > NEAREST, "pod %d, away %.0f: %.1f m, at %.0f s" % [k, away, least, when])
	_beach.free()


## Nor do they go through the station, or through the rocks that hang around it.
func test_the_pods_go_through_nothing() -> void:
	const STEP: int = 6
	const ROUND: float = 3.0
	await _setup()
	var solids: Array[MeshInstance3D] = []
	var shapes: Array[TriangleMesh] = []
	for node: Node in _beach.find_children("*", "MeshInstance3D", true, false):
		var item: MeshInstance3D = node as MeshInstance3D
		# The dome of the sky is around everything.
		if item.mesh != null and item.get_aabb().size.length() > 1.0 and item.get_aabb().size.length() < Beach.DOME * 1.9:
			solids.append(item)
			shapes.append(item.mesh.generate_triangle_mesh())
	check(solids.size() > 5, "there is a station: %d" % solids.size())
	for k: int in BeachLife.PODS.size():
		var hits: PackedStringArray = []
		for far: float in [1.0, 1.0 + BeachLife.AWAY / 2.0, 1.0 + BeachLife.AWAY] as Array[float]:
			for second: int in range(0, int(BeachLife.ARC_SECONDS), STEP):
				var from: Vector3 = BeachLife.pod_at(BeachLife.PODS[k], second, far)
				var to: Vector3 = BeachLife.pod_at(BeachLife.PODS[k], second + STEP, far)
				for side: Vector3 in [Vector3.ZERO, Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK] as Array[Vector3]:
					for i: int in solids.size():
						var inside: Transform3D = solids[i].global_transform.affine_inverse()
						if shapes[i] != null and not shapes[i].intersect_segment(inside * (from + side * ROUND), inside * (to + side * ROUND)).is_empty():
							hits.append("%s at %s" % [solids[i].name, from.snappedf(1.0)])
		check(hits.is_empty(), "pod %d: %s" % [k, hits.slice(0, 4)])
	_beach.free()


## From a point to the nearest one where the player or the camera can be.
func _far_from_who_plays(at: Vector3, behind: float) -> float:
	var least: float = INF
	for id: StringName in _beach._areas:
		var outline: PackedVector2Array = _beach._areas[id]
		for i: int in outline.size():
			var edge: Vector2 = Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), outline[i], outline[(i + 1) % outline.size()])
			least = minf(least, _far_from_body(at, Vector3(edge.x, 0.0, edge.y), 0.0) - behind)
	for leap: PackedStringArray in [["out_1", "in_1"], ["out_2", "in_2"], ["out_3", "in_3"], ["back_1", "land_1"], ["back_2", "land_2"],
			["back_3", "land_3"], ["back_4", "land_4"]] as Array[PackedStringArray]:
		var from: Vector3 = _beach.point(leap[0])
		var to: Vector3 = _beach.point(leap[1])
		for part: int in 11:
			least = minf(least, _far_from_body(at, from.lerp(to, part / 10.0), Leap.HEIGHTS.y) - behind - Leap.SIDE)
	for id: StringName in [&"beach_airlock", &"beach_wide", &"beach_plate", &"beach_salute"] as Array[StringName]:
		least = minf(least, at.distance_to(_beach.shot(id).origin))
	return least


## Of someone who is there, as high as that at most.
func _far_from_body(at: Vector3, feet: Vector3, highest: float) -> float:
	return at.distance_to(Vector3(feet.x, clampf(at.y, 0.0, highest + 2.0), feet.z))


func test_low_goes_without_them() -> void:
	await _setup()
	_beach.apply_quality(SettingsData.Quality.LOW)
	check(not _beach.creatures.visible and not _beach.creatures.is_processing(), "nothing of it is there")
	check_eq(_antenna_turns(), 0.0, "nor does the antenna turn")
	_beach.apply_quality(SettingsData.Quality.HIGH)
	check(_beach.creatures.visible, "and it comes back")
	_beach.free()


## In the comfort mode everything that moves by itself goes as slowly as the pods.
func test_the_antenna_is_slower_in_the_comfort_mode() -> void:
	await _setup()
	var was: bool = Settings.data.comfort
	Settings.data.comfort = false
	var usual: float = _antenna_turns()
	_beach._antenna_time = 0.0
	_beach._turn_antenna()
	Settings.data.comfort = true
	var calm: float = _antenna_turns()
	Settings.data.comfort = was
	check(usual > 0.1, "it turns: %.2f" % usual)
	check(calm > 0.0 and calm < usual * 0.65, "and less: %.2f" % calm)
	_beach.free()


## There is no air on the rock (docs/historia-biblia.md): no wind takes the dust, and nothing but the lamps and the pods is there.
func test_no_wind_goes_over_the_rock() -> void:
	await _setup()
	var found: Array = _beach.creatures.find_children("*", "MultiMeshInstance3D", true, false).map(func(one: Node) -> String: return one.name)
	found.sort()
	check_eq(found, ["Lamps", "Pods"], "only these")
	_beach.free()


## How much in a second from where it was.
func _antenna_turns() -> float:
	var before: Quaternion = _beach._antenna[0].quaternion
	for i: int in 60:
		_beach._process(TICK)
	return before.angle_to(_beach._antenna[0].quaternion)


func _run(life: BeachLife, seconds: float) -> void:
	for i: int in int(seconds / TICK):
		life._process(TICK)


func _setup() -> void:
	_beach = Place.create(&"beach") as Beach
	tree.root.add_child(_beach)
	_beach.creatures.set_process(false)
	await tree.physics_frame

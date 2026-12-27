extends TestCase
## The plaza: that it is larger than the reactor, what the story finds in it, and its two lights.

const FLOWERS: int = 6
const NAMES: Array[StringName] = [&"plaza_start", &"blanket", &"odile_door", &"lito_door", &"nela_door", &"door_41", &"hive", &"lemon_tree",
		&"guard_a", &"guard_b", &"guard_c", &"airlock", &"airlock_guard", &"airlock_aside", &"flowers_1", &"flowers_2", &"flowers_3", &"flowers_4",
		&"flowers_5", &"flowers_6"]
const POINTED: Array[StringName] = [&"bed", &"socket", &"message"]
const SHOTS: Array[StringName] = [&"plaza_street_view", &"plaza_speaker", &"plaza_light", &"house_41"]

var _plaza: Plaza


func test_it_is_larger_than_the_reactor() -> void:
	const MORE: float = 1.6
	const SECTORS: int = 8
	var reactor: Level = Place.create(&"reactor") as Level
	await _add(reactor)
	var walkers: int = _free_places(reactor, Walker.CLEARANCE)
	var boss: int = _free_places(reactor, Miniboss.BOSS_CLEARANCE)
	reactor.free()
	await _setup()
	var wide: int = _free_places(_plaza, Walker.CLEARANCE)
	var widest: int = _free_places(_plaza, Miniboss.BOSS_CLEARANCE)
	print("free places, reactor and plaza: walkers %d and %d, the miniboss %d and %d" % [walkers, wide, boss, widest])
	check(wide >= walkers * MORE, "walkers: %d places, and %d in the reactor" % [wide, walkers])
	check(widest >= boss, "the miniboss: %d places, and %d in the reactor" % [widest, boss])
	var sectors: Dictionary[int, bool] = {}
	for marker: Marker3D in _plaza.enemy_spawns:
		sectors[posmod(floori(Vector2(marker.position.x, marker.position.z).angle() / TAU * SECTORS), SECTORS)] = true
	check(sectors.size() >= SECTORS - 1, "all around: in %d of %d sectors" % [sectors.size(), SECTORS])
	_plaza.free()


func test_every_point_of_the_story_can_be_reached() -> void:
	await _setup()
	for id: StringName in NAMES:
		var at: Vector3 = _plaza.point(id)
		check(at.is_finite(), "%s is known" % id)
		check(_plaza.can_reach(Vector2(at.x, at.z)), "%s can be reached" % id)
		check(_plaza.obstacle_distance(Vector2(at.x, at.z)) >= 0.4, "%s is free: %.2f" % [id, _plaza.obstacle_distance(Vector2(at.x, at.z))])
	check_eq(_plaza.point(&"plaza_start"), _plaza.player_start().origin, "it starts where the player does")
	for id: StringName in POINTED:
		check(_plaza.point(id).is_finite(), "%s is known" % id)
	check(not _plaza.point(&"nowhere").is_finite(), "and nothing else")
	_plaza.free()


## From the door to the hive, by all the flowers: it is a walk through the whole plaza, and no nearer than 3 m from two at once.
func test_the_flowers_are_all_over_the_plaza() -> void:
	const NEAR: float = 3.0
	await _setup()
	var spots: Array[Vector2] = []
	for i: int in FLOWERS:
		var at: Vector3 = _plaza.point(StringName("flowers_%d" % (i + 1)))
		spots.append(Vector2(at.x, at.z))
	for i: int in FLOWERS:
		for k: int in i:
			check(spots[i].distance_to(spots[k]) > NEAR * 3.0, "%d and %d are apart" % [i + 1, k + 1])
	var door: Vector3 = _plaza.point(&"door_41")
	var hive: Vector3 = _plaza.point(&"hive")
	var least: float = _shortest(Vector2(door.x, door.z), Vector2(hive.x, hive.z), spots)
	print("from the door to the hive by all the flowers: %.0f m" % least)
	# To the spots themselves: with an arm of 3 m, some 12 m less.
	check(least > 80.0 and least < 122.0, "%.0f m" % least)
	_plaza.free()


func test_its_shots_show_the_plaza() -> void:
	await _setup()
	for id: StringName in SHOTS:
		check(_plaza.shot(id) != Transform3D.IDENTITY, "%s has a view" % id)
	var camera: Camera3D = Camera3D.new()
	camera.fov = Cutscene.FOV
	_plaza.add_child(camera)
	camera.global_transform = _plaza.shot(&"house_41")
	for id: StringName in POINTED:
		check(camera.is_position_in_frustum(_plaza.point(id)), "%s is in the shot of the house" % id)
	camera.global_transform = _plaza.shot(&"plaza_speaker")
	check(camera.is_position_in_frustum(Plaza.SPEAKER + Vector3.UP * 0.5), "the loudspeaker is in its own")
	_plaza.free()


## Nothing in the endless game tells of the story.
func test_what_tells_of_the_story_is_only_there_in_it() -> void:
	await _setup()
	for title: String in Plaza.STORY_THINGS:
		check(not _thing(title).visible, "%s is not seen at first" % title)
	for is_on: bool in [true, false] as Array[bool]:
		_plaza.set_story(is_on)
		for title: String in Plaza.STORY_THINGS:
			check_eq(_thing(title).visible, is_on, "%s: %s" % [title, is_on])
	_plaza.free()


func test_the_acts_leave_the_place_the_same_seen_or_not() -> void:
	var acts: Array[StringName] = [&"uncover", &"open_41", &"dawn", &"bees_home"]
	await _setup()
	for act: StringName in acts:
		_plaza.begin_act(act)
	var frames: int = 0
	while _plaza.daylight < 1.0 and frames < 1500:
		frames += 1
		await tree.process_frame
	check(absf(frames / 60.0 - Plaza.DAWN_TIME) < 0.5, "the morning comes in %.1f s" % (frames / 60.0))
	var seen: Array[Transform3D] = [_thing(Plaza.DOOR).transform, _thing(Plaza.COVER).transform]
	check(_plaza.bees.is_inside(), "the bees are at home")
	_plaza.free()
	await _setup()
	# Some may come twice.
	acts.append(&"dawn")
	_plaza.restore_acts(acts)
	check_eq(_plaza.daylight, 1.0, "it is already the morning")
	check(_plaza.bees.is_inside(), "and the bees are at home")
	check(_thing(Plaza.DOOR).transform.is_equal_approx(seen[0]), "the door is as open")
	check(_thing(Plaza.COVER).transform.is_equal_approx(seen[1]), "the blanket is where it fell")
	check(_thing(Plaza.DOOR).position.length() > 1.0 and _thing(Plaza.COVER).position.length() > 0.5, "they have moved")
	_plaza.forget()
	check_eq(_plaza.daylight, 0.0, "a new game starts at sunset")
	check(_thing(Plaza.DOOR).transform.is_equal_approx(Transform3D.IDENTITY), "with the door closed")
	check(not _plaza.bees.is_inside(), "and the bees out")
	_plaza.free()


## Rings of old water from the lemon tree to house 41, for the story and in the morning; and fresh drops behind who carries it.
func test_the_water_leaves_its_marks() -> void:
	await _setup()
	var old: MultiMeshInstance3D = _plaza.get("_old_drops")
	_plaza.set_daylight(1.0)
	check(not old.visible, "not in the endless game")
	_plaza.set_story(true)
	check(old.visible, "in the morning of the story")
	_plaza.set_daylight(0.0)
	check(not old.visible, "not at sunset")
	var before: Vector2 = Plaza.OLD_DROPS[0]
	for at: Vector2 in Plaza.OLD_DROPS:
		check(_plaza.obstacle_distance(at) > 0.35, "%s is on the floor" % at)
		check(at.distance_to(before) < 5.6, "%s is seen from the one before" % at)
		before = at
	for by: Vector2 in [Vector2(0.6, 8.8), Vector2(7.0, -10.0), Vector2(15.0, -28.2)] as Array[Vector2]:
		check(Plaza.OLD_DROPS.any(func(at: Vector2) -> bool: return at.distance_to(by) < 1.2), "they go by %s" % by)
	# Whom the story puts there, and where it sends the player.
	for at: Vector2 in [Vector2(12.0, -26.5), Vector2(15.0, -25.8), Vector2(18.0, -26.5)] as Array[Vector2]:
		check(_plaza.obstacle_distance(at) > Walker.CLEARANCE, "a sentinel fits at %s: %.2f" % [at, _plaza.obstacle_distance(at)])
	check(_plaza.obstacle_distance(Vector2(-2.6, 2.2)) > 0.6 and _plaza.can_reach(Vector2(-2.6, 2.2)), "one gets to the fountain")
	var drops: MultiMeshInstance3D = _plaza.get("_drops")
	var who: Node3D = Node3D.new()
	_plaza.add_child(who)
	var told: Array[Vector3] = []
	_plaza.dripped.connect(func(at: Vector3) -> void: told.append(at))
	_plaza.set_dripping(who)
	await tree.process_frame
	check(not drops.visible, "who stands does not drip")
	for i: int in 60:
		who.position.x += 0.1
		await tree.process_frame
	var fallen: int = _plaza.get("_fallen")
	check(drops.visible and fallen >= 8 and fallen <= 12, "%d drops in 6 m" % fallen)
	check_eq(told.size(), fallen, "and it tells of each one")
	_plaza.set_dripping(null)
	who.position.x += 3.0
	await tree.process_frame
	check_eq(_plaza.get("_fallen") as int, fallen, "and no more when it ends")
	_plaza.free()


## No flash on the way: neither the key light nor the lamps jump, and none goes over its largest value.
func test_the_light_never_jumps() -> void:
	const STEPS: int = 1200
	await _setup()
	var before: float = _plaza.look.key.light_energy
	var most: float = maxf(Plaza.KEY_ENERGY.x, Plaza.KEY_ENERGY.y)
	var turned: float = 0.0
	var ways: Vector3 = _plaza.look.key.basis.z
	for i: int in STEPS + 1:
		_plaza.set_daylight(float(i) / STEPS)
		var energy: float = _plaza.look.key.light_energy
		check(absf(energy - before) < most * 0.02 and energy <= most, "step %d: from %.2f to %.2f" % [i, before, energy])
		if not _plaza.look.key.basis.z.is_equal_approx(ways):
			turned = maxf(turned, energy)
			ways = _plaza.look.key.basis.z
		before = energy
	check(turned < most * 0.03, "the sun changes when it is out: %.3f" % turned)
	_plaza.free()


## The one who plays in low quality sees the same light change.
func test_every_part_follows_the_hour_in_all_the_qualities() -> void:
	for quality: SettingsData.Quality in SettingsData.Quality.values() as Array[SettingsData.Quality]:
		await _setup()
		_plaza.apply_quality(quality)
		_plaza.set_daylight(1.0)
		var parts: int = 0
		for node: Node in _plaza.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = (node as MeshInstance3D).mesh
			for surface: int in mesh.get_surface_count():
				var material: ShaderMaterial = mesh.surface_get_material(surface) as ShaderMaterial
				if material == null or not material.resource_path.contains("/materials/"):
					continue
				parts += 1
				check_eq(material.get_shader_parameter(&"day"), 1.0, "%s knows the hour" % material.resource_path.get_file())
				check(material.shader.code.contains("uniform float day") or material.shader.code.contains("#define DAY"),
						"%s has two lights in quality %d" % [material.resource_path.get_file(), quality])
				check(mesh.surface_get_format(surface) & Mesh.ARRAY_FORMAT_CUSTOM0 != 0, "%s brings the second one" % node.name)
		check(parts > 10, "%d parts" % parts)
		_plaza.free()


func test_a_swarm_goes_where_it_is_told() -> void:
	var swarm: BeeCloud = BeeCloud.new()
	tree.root.add_child(swarm)
	var first: int = swarm.add_group(12, Vector3(0.0, 1.0, 0.0))
	var second: int = swarm.add_group(30, Vector3(8.0, 1.0, 0.0))
	check_eq(swarm.count(), 0, "nobody flies with it yet")
	check_eq(swarm.multimesh.instance_count, 42, "but all of them are seen")
	swarm.join(first)
	check_eq(swarm.count(), 12, "the first ones")
	swarm.target = Vector3(8.0, 1.5, 0.0)
	var fastest: float = 0.0
	var before: Vector3 = swarm.center()
	for i: int in 240:
		await tree.process_frame
		fastest = maxf(fastest, swarm.center().distance_to(before) * 60.0)
		before = swarm.center()
	check(swarm.center().distance_to(swarm.target) < 0.3, "it gets there: %s" % swarm.center())
	check(fastest > 3.5 and fastest < 4.2, "at %.1f m/s" % fastest)
	swarm.join(second)
	check(swarm.has_joined(second) and swarm.count() == 42, "it grows")
	swarm.enter(Vector3(8.0, 0.5, 1.0))
	check(not swarm.is_inside(), "they take their time to go in")
	for i: int in 125:
		await tree.process_frame
	check(swarm.is_inside(), "in two seconds they are in")
	swarm.free()


func _thing(title: String) -> Node3D:
	return _plaza.find_child(title, true, false) as Node3D


## In any order.
static func _shortest(from: Vector2, to: Vector2, spots: Array[Vector2]) -> float:
	if spots.is_empty():
		return from.distance_to(to)
	var least: float = INF
	for i: int in spots.size():
		var rest: Array[Vector2] = spots.duplicate()
		rest.remove_at(i)
		least = minf(least, from.distance_to(spots[i]) + _shortest(spots[i], to, rest))
	return least


static func _free_places(level: Level, clearance: float) -> int:
	return WalkGrid.new(level.get_world_3d().direct_space_state, level.player_start().origin, clearance).free_places.size()


func _setup() -> void:
	_plaza = Place.create(&"plaza") as Plaza
	await _add(_plaza)


func _add(level: Level) -> void:
	tree.root.add_child(level)
	await tree.physics_frame
	await tree.physics_frame

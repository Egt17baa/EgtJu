extends TestCase
## What the station does to the floor that everybody walks on: a generator stands there, and later
## it is exactly as it was.


func test_the_floor_comes_back_exactly_as_it_was() -> void:
	for id: StringName in [&"reactor", &"cargo_deck", &"beach"] as Array[StringName]:
		var place: Place = Place.create(id)
		tree.root.add_child(place)
		for i: int in 4:
			await tree.physics_frame
		var start: Vector3 = place.player_start().origin
		var ground: WalkGrid = WalkGrid.new(place.get_world_3d().direct_space_state, start, Walker.CLEARANCE, place.climb)
		var before: PackedVector3Array = ground.free_places.duplicate()
		var far: Vector3 = ground.farthest(start)
		var way: PackedVector3Array = ground.path(start, far)
		ground.unblock()
		check_eq(ground.free_places, before, "%s: nothing to give back" % id)
		var at: Vector3 = before[before.size() / 3]
		ground.block(at, Station.SOLID)
		check(not ground.is_free(at) and ground.free_places.size() < before.size(), "%s: taken" % id)
		# In the middle of the way, it cuts it or makes it go round.
		ground.block(way[way.size() / 2], Station.SOLID)
		for step: Vector3 in ground.path(ground.free_places[0], ground.free_places[-1]):
			check(ground.is_free(step), "%s: the way goes over what is free" % id)
		ground.unblock()
		check_eq(ground.free_places, before, "%s: the floor" % id)
		check_eq(ground.path(start, far), way, "%s: and the ways" % id)
		place.free()


func test_it_never_stands_where_it_would_cut_a_way() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for id: StringName in [&"reactor", &"cargo_deck", &"hangar", &"yard", &"plaza", &"beach"] as Array[StringName]:
		var place: Place = Place.create(id)
		tree.root.add_child(place)
		for i: int in 4:
			await tree.physics_frame
		var start: Vector3 = place.player_start().origin
		var space: PhysicsDirectSpaceState3D = place.get_world_3d().direct_space_state
		var ground: WalkGrid = WalkGrid.new(space, start, Walker.CLEARANCE, place.climb)
		var free: PackedVector3Array = ground.free_places.duplicate()
		for i: int in 12:
			var at: Vector3 = free[rng.randi() % free.size()]
			if not ground.can_stand(at, Station.SOLID, Station.SLOPE):
				continue
			ground.block(at, Station.SOLID)
			var taken: int = 0
			for one: Vector3 in free:
				taken += int(Vector2(one.x - at.x, one.z - at.z).length() < Station.SOLID + Walker.CLEARANCE)
			check_eq(free.size() - ground.free_places.size(), taken, "%s, %s: only what it stands on" % [id, at])
			ground.unblock()
		place.free()


## From a height, and never through a ceiling.
func test_a_supply_falls() -> void:
	check_eq(Enemy.pace, 1.0, "and nobody left them slower")
	var place: Place = Place.create(&"plaza")
	tree.root.add_child(place)
	await tree.physics_frame
	var spawner: DebrisSpawner = DebrisSpawner.new()
	spawner.arena = place
	spawner.max_count = 0
	tree.root.add_child(spawner)
	spawner.max_count = 5
	var at: Vector3 = place.player_start().origin
	var low: Debris = spawner.drop_at(Debris.Kind.CRATE, at)
	check(low.global_position.y < 1.5, "as always: %.2f" % low.global_position.y)
	var high: Debris = spawner.drop_at(Debris.Kind.CRATE, at, -1, Station.SUPPLY_HEIGHT)
	check(high.global_position.y > 2.5, "from above: %.2f" % high.global_position.y)
	spawner.free()
	place.free()

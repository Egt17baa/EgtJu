extends TestCase
## What the enemies are made of: each hit leaves its mark, and they come apart into matter
## that stays. None of it changes the rules.

const STEP: float = 1.0 / 60.0

var _record_path: String = "user://test_breaking_%d.cfg" % OS.get_process_id()
var _main: Node
var _session: GameSession
var _player: Player
var _vortex: Vortex
var _vfx: VfxDirector
var _audio: AudioDirector


func test_a_hit_leaves_its_mark_where_it_was() -> void:
	await _setup()
	for kind: StringName in [&"walker", &"drone"] as Array[StringName]:
		var enemy: Enemy = _spawn(kind, 0.0)
		var from: Vector3 = enemy.global_position + Vector3(0, 0.3, 8)
		var chips: int = _vfx.remains.splinters.count()
		enemy.hit(12.0, from, enemy.global_position + Vector3(0.2, 0.2, 1.0))
		check_eq(enemy.marks.size(), 1, kind)
		check(enemy.last_touch.distance_to(enemy.global_position + Vector3(0.2, 0.2, 1.0)) < 0.9,
				"%s: on its metal: %s" % [kind, enemy.last_touch - enemy.global_position])
		check(enemy.last_touch.z > enemy.global_position.z, "on the side of the blow")
		check(_vfx.remains.splinters.count() > chips, "chips fly off")
		var small: float = enemy.marks[0].w
		for i: int in 6:
			enemy.health = enemy.max_health
			enemy.hit(20.0, from)
		check_eq(enemy.marks.size(), Enemy.MARKS, "never more than it can show")
		check(enemy.marks[0].w > small, "and the harder, the larger")
		_session.clear_enemies()
		await _ticks(1)
	_teardown()


func test_it_looks_broken_before_it_breaks() -> void:
	await _setup()
	for kind: StringName in [&"walker", &"drone"] as Array[StringName]:
		var enemy: Enemy = _spawn(kind, 0.0)
		await _ticks(30)
		var skin: GeometryInstance3D = enemy.get("_skin")
		enemy.hit(1.0, enemy.global_position + Vector3(0, 0, 8))
		await _ticks(60)
		check_near(skin.get_instance_shader_parameter(&"wound") as float, 1.0 / enemy.max_health, 0.02)
		check(not (enemy.get("_is_faint") as bool), "%s: whole" % kind)
		enemy.health = enemy.max_health * 0.4
		enemy.hit(0.5, enemy.global_position + Vector3(0, 0, 8))
		check(skin.get_instance_shader_parameter(&"wound") as float > 0.55, "burnt")
		var changes: int = 0
		var was: bool = false
		for i: int in 120:
			await tree.physics_frame
			if enemy.get("_is_faint") as bool != was:
				was = not was
				changes += 1
		check(changes >= 3 and changes <= 12, "%s: its lights fail, not more than three times a second: %d" % [kind, changes])
		enemy.call("_start_charging", 1.0)
		await _ticks(2)
		check(not (enemy.get("_is_faint") as bool), "but never those of a warning")
		_session.clear_enemies()
		await _ticks(1)
	_teardown()


func test_time_holds_its_breath_when_one_breaks() -> void:
	await _setup()
	_spawn(&"walker", 6.0)
	_kill(_spawn(&"walker", 0.0))
	check_near(Engine.time_scale, VfxDirector.HOLD_SCALE)
	var frames: int = 0
	while Engine.time_scale < 1.0 and frames < 60:
		await tree.process_frame
		frames += 1
	check(frames <= 13, "%d frames" % frames)
	_session.set("_multi_kill_time", 0.0)
	_kill(_spawn(&"walker", 0.0))
	check_eq(Engine.time_scale, 1.0, "not again so soon")
	await _ticks(60)
	# One and one, and not two at once.
	_session.set("_multi_kill_time", 0.0)
	Settings.data.reduce_flashes = true
	Settings.apply()
	_kill(_spawn(&"walker", 0.0))
	check_eq(Engine.time_scale, 1.0, "not with reduced flashes")
	_teardown()


func test_the_matter_comes_before_the_light() -> void:
	await _setup()
	_spawn(&"walker", 6.0)
	_vfx.call("_clear")
	_kill(_spawn(&"walker", 0.0))
	check(_vfx.wreckage.count() >= 7, "its parts: %d" % _vfx.wreckage.count())
	check(_vfx.remains.splinters.count() > 0, "and its chips, at once")
	await _frames(2)
	for swarm: Swarm in [_vfx.remains.splinters, _vfx.remains.bolts, _vfx.remains.drops, _vfx.remains.cables,
			_vfx.remains.smoke, _vfx.remains.marks] as Array[Swarm]:
		check(swarm.count() > 0, "swarm %d" % swarm.get_index())
	check_eq(_vfx.bolts.playing(), 0, "no energy hides them")
	check(_light_power() < 2.5, "nor any light")
	var ticks: int = 0
	while _vfx.bolts.playing() == 0 and ticks < 90:
		await tree.physics_frame
		ticks += 1
	check(ticks >= 12 and ticks < 40, "it comes later: %d ticks" % ticks)
	_teardown()


func test_a_drone_falls_before_it_breaks() -> void:
	await _setup()
	_spawn(&"walker", 6.0)
	var drone: Enemy = _spawn(&"drone", 0.0)
	var high: float = drone.global_position.y
	_kill(drone)
	check_eq(_vfx.falling.falling(), 1)
	check_eq(_vfx.wreckage.count(), 1, "only what the blow has torn off")
	var place: Array[Vector3] = []
	_vfx.falling.crashed.connect(func(at: Transform3D, _speed: Vector3) -> void: place.append(at.origin))
	await _until(func() -> bool: return not place.is_empty(), 200)
	check(not place.is_empty() and place[0].y < 0.9 and high > 2.0, "down to the floor")
	check_eq(_vfx.falling.falling(), 0)
	check(_vfx.wreckage.count() >= 4, "and there it breaks")
	_teardown()


## Only what is seen can break it: what keeps the player inside turns it back.
func test_a_drone_does_not_break_against_nothing() -> void:
	await _setup()
	_spawn(&"walker", 6.0)
	var place: Array[Vector3] = []
	_vfx.falling.crashed.connect(func(at: Transform3D, _speed: Vector3) -> void: place.append(at.origin))
	for layer: int in [Level.LAYER_BARRIER, Level.LAYER_WORLD] as Array[int]:
		var wall: StaticBody3D = StaticBody3D.new()
		wall.collision_layer = layer
		var shape: CollisionShape3D = CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		(shape.shape as BoxShape3D).size = Vector3(20, 20, 1)
		wall.add_child(shape)
		_main.add_child(wall)
		wall.global_position = Vector3(0, 5, -10.6)
		await _ticks(2)
		place.clear()
		_kill(_spawn(&"drone", 0.0))
		await _until(func() -> bool: return not place.is_empty(), 200)
		check_eq(place.size(), 1)
		check(place[0].z > -10.1, "on this side of it")
		if layer == Level.LAYER_BARRIER:
			check(place[0].y < 0.9, "it goes on to the floor: %.2f" % place[0].y)
		else:
			check(place[0].y > 1.0, "but it does break against a wall: %.2f" % place[0].y)
		wall.free()
	_teardown()


func test_what_is_left_stays_and_costs_nothing() -> void:
	await _setup()
	_spawn(&"walker", 6.0)
	_kill(_spawn(&"walker", 0.0))
	var pieces: int = _vfx.wreckage.count()
	await _until(func() -> bool: return _vfx.wreckage.moving() == 0, roundi((Wreckage.SECONDS + 1.0) * 60.0))
	await _ticks(60 * 20)
	check_eq(_vfx.wreckage.moving(), 0, "nothing left for the physics")
	check_eq(_vfx.wreckage.count(), pieces, "all of them are there")
	check(_vfx.remains.splinters.count() >= 60, "and the chips: %d" % _vfx.remains.splinters.count())
	for pile: Wreckage.Pile in (_vfx.wreckage.get("_piles") as Dictionary).values():
		for i: int in pile.used:
			check(pile.places[i].origin.y > -0.2 and pile.places[i].origin.y < 2.5, "on the floor: %.2f" % pile.places[i].origin.y)
	_teardown()


## Nobody trips over it, and no shot stops there. Only the place stops it, and what is towed, which shoves it.
func test_nothing_of_it_is_in_the_way() -> void:
	await _setup()
	_kill(_spawn(&"walker", 0.0))
	await _ticks(2)
	for body: Node in _vfx.wreckage.find_children("*", "RigidBody3D", true, false):
		check_eq((body as RigidBody3D).collision_layer, 0)
		check_eq((body as RigidBody3D).collision_mask & (Level.LAYER_WORLD | Level.LAYER_BARRIER | MovingLoad.LAYER),
				(body as RigidBody3D).collision_mask, "and it meets only the place and what is towed")
	_teardown()


## An endless run: what there is never grows.
func test_a_long_run_does_not_grow() -> void:
	await _setup()
	_session.is_harmless = true
	for i: int in 8:
		_kill(_spawn(&"walker" if i % 2 == 0 else &"drone", (i % 5) * 2.0 - 4.0))
		await _ticks(8)
	await _ticks(60)
	var nodes: int = tree.get_node_count()
	var objects: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var resources: int = int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	for i: int in 120:
		_kill(_spawn(&"walker" if i % 2 == 0 else &"drone", (i % 5) * 2.0 - 4.0))
		await _ticks(8)
	await _ticks(180)
	check(tree.get_node_count() <= nodes + 4, "nodes: %d and %d" % [nodes, tree.get_node_count()])
	var more: int = int(Performance.get_monitor(Performance.OBJECT_COUNT)) - objects
	check(more < 60, "objects: %d more" % more)
	check(int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)) <= resources + 4, "resources")
	check(_vfx.remains.splinters.count() > 700, "and the room is full of it: %d" % _vfx.remains.splinters.count())
	check((_vfx.get("_late") as Array).size() < 4, "nothing piles up")
	check((_vfx.remains.get("_fumes") as Array).size() < 64, "nor does the smoke")
	_teardown()


## What was wounded smokes where it goes, and only for as long as it is there.
func test_the_smoke_of_a_wounded_one_ends_with_it() -> void:
	await _setup()
	_session.is_harmless = true
	for i: int in 30:
		var enemy: Enemy = _spawn(&"walker" if i % 2 == 0 else &"drone", (i % 5) * 2.0 - 4.0)
		enemy.health = enemy.max_health * 0.45
		enemy.hit(1.0, enemy.global_position + Vector3(0, 0, 8))
		check(_endless_fumes() >= 1, "it smokes")
		await _ticks(4)
		_kill(enemy)
		await _ticks(4)
	check_eq(_endless_fumes(), 0, "nobody is left to smoke")
	await _until(func() -> bool: return _vfx.remains.smoke.count() == 0, 60 * 14)
	check_eq(_vfx.remains.smoke.count(), 0, "and the air is clean in the end")
	_teardown()


## Eight that come apart in the same tick would stop the picture of a phone.
func test_a_crowd_comes_apart_over_a_few_frames() -> void:
	await _setup()
	_session.is_harmless = true
	var crowd: Array[Enemy] = []
	for i: int in 8:
		crowd.append(_spawn(&"walker", i * 2.0 - 7.0))
	await _ticks(5)
	_vfx.call("_clear")
	for enemy: Enemy in crowd:
		_kill(enemy)
	check(_vfx.wreckage.count() >= 60, "their parts at once: %d" % _vfx.wreckage.count())
	var first: int = _vfx.remains.splinters.count()
	check(first >= 71 and first < 71 * 2, "the chips of the first one: %d" % first)
	var most: int = 0
	var last: int = first
	for i: int in 5:
		await tree.process_frame
		most = maxi(most, _vfx.remains.splinters.count() - last)
		last = _vfx.remains.splinters.count()
	check(last >= 71 * 8, "and all of them very soon: %d" % last)
	check(most <= 71 * 2, "never many at once: %d" % most)
	# What each one of them is made of leaves with the place.
	for i: int in 3:
		_kill(_spawn(&"walker", i * 2.0))
	_session.place_changed.emit()
	await tree.process_frame
	check_eq(_vfx.remains.splinters.count(), 0, "nothing is still to come")
	_teardown()


## All that a death throws is around the same place: nothing of it goes through a wall.
func test_the_chips_stay_on_this_side_of_a_wall() -> void:
	await _setup()
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(40, 20, 1)
	wall.add_child(shape)
	_main.add_child(wall)
	wall.global_position = Vector3(0, 5, -13)
	await _ticks(2)
	_vfx.call("_clear")
	var at: Vector3 = Vector3(0, 1, -11.0)
	_vfx.remains.throw_metal(at, Vector3.ZERO, 0.1, 0, 0, 0.0)
	_vfx.remains.throw_metal(at + Vector3(0, 0, -1), Vector3.FORWARD, 9.0, 60, 0, 1.0)
	for i: int in 60:
		var chip: Transform3D = _vfx.remains.splinters.item(i)
		var ends: float = chip.origin.z + chip.basis.x.z * _flight(chip)
		check(ends > -12.7, "it ends at %.2f" % ends)
	_teardown()


## The ones just thrown are never taken for others, nor is one in the air before one at rest.
func test_too_many_pieces_at_once() -> void:
	await _setup()
	var at: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0, 0.5, -9))
	var wreckage: Wreckage = _vfx.wreckage
	wreckage.clear()
	for i: int in 4:
		wreckage.throw(&"sentinel_tank", at, Vector3.ZERO)
	await _ticks(3)
	for i: int in Wreckage.BODIES - 6:
		wreckage.throw(&"sentinel_body", at, Vector3.ZERO)
	var tanks: Array = (wreckage.get("_pieces") as Array).filter(func(one: Wreckage.Piece) -> bool:
			return one.age != INF and one.kind == &"sentinel_tank")
	check_eq(tanks.size(), 4)
	for tank: Wreckage.Piece in tanks:
		tank.speed = Vector3.ZERO
	# The oldest of all, which something has thrown up again.
	var flying: Wreckage.Piece = tanks[0]
	flying.speed = Vector3.UP * 5.0
	flying.age += 0.5
	var kept: int = wreckage.count()
	# Two are free, and three lie still.
	for i: int in 5:
		check(wreckage.throw(&"sentinel_cannon", at, Vector3.ZERO) != null, "there is one for it")
	check_eq(flying.kind, &"sentinel_tank", "not the one in the air")
	check_eq(wreckage.count(), kept + 5, "nothing has vanished: only what lay still gave its body")
	for i: int in Wreckage.BODIES:
		wreckage.throw(&"sentinel_body", at, Vector3.ZERO)
	check(wreckage.throw(&"sentinel_body", at, Vector3.ZERO) == null, "all of them are new")
	check_eq(wreckage.moving(), Wreckage.BODIES)
	_teardown()


## Counts how many pieces it is really compared with.
class Counted extends MovingLoad:
	var asked: int = 0

	func keep_out(at: Vector3, radius: float) -> Vector3:
		asked += 1
		return super(at, radius)


func test_only_what_is_near_a_load_is_looked_at() -> void:
	await _setup()
	var wreckage: Wreckage = _vfx.wreckage
	wreckage.clear()
	var load: Counted = Counted.new(AABB(Vector3(-1, 0, -2), Vector3(2, 2, 4)))
	_session.add_child(load)
	load.set_physics_process(false)
	for kind: StringName in [&"sentinel_body", &"sentinel_tank", &"drone_body"] as Array[StringName]:
		for i: int in 20:
			wreckage.lay(kind, Transform3D(Basis.IDENTITY, Vector3(8.0 + i, 0.2, 9.0)))
	wreckage._give_way(load)
	check_eq(load.asked, 0, "nothing is near")
	check_eq(wreckage.moving(), 0)
	# At its corner, where it is the furthest from its middle that it can be.
	var room: float = Wreckage.WAKE_ROOM + Wreckage.mesh_of(&"drone_body").get_aabb().size.length() / 2.0
	var corner: Vector3 = load.global_position + load.middle + load.half + Vector3.ONE * room
	wreckage.lay(&"drone_body", Transform3D(Basis.IDENTITY, corner - Vector3.ONE * 0.05))
	load.asked = 0
	wreckage._give_way(load)
	check_eq(load.asked, 1, "that one is")
	check_eq(wreckage.moving(), 1, "and wakes up")
	load.free()
	_teardown()


## Up there it touches nothing, and it is there all the time. Once it falls, it does.
func test_what_hangs_wakes_nothing_until_it_falls() -> void:
	await _setup()
	var wreckage: Wreckage = _vfx.wreckage
	wreckage.clear()
	_player.teleport(Vector3(20, 0, 20))
	var load: HangingLoad = HangingLoad.new()
	load.session = _session
	load.position = Vector3(0, 0, -9)
	_session.add_child(load)
	await _ticks(3)
	wreckage.lay(&"sentinel_body", Transform3D(Basis.IDENTITY, Vector3(0, 0.4, -9)))
	var high: Transform3D = Transform3D(Basis.IDENTITY, load.aim_node().global_position)
	wreckage.lay(&"sentinel_tank", high)
	await _ticks(Wreckage.WAKE_TICKS * 2)
	check_eq(wreckage.moving(), 0, "not even what is in the same place")
	wreckage.clear()
	wreckage.lay(&"sentinel_body", Transform3D(Basis.IDENTITY, Vector3(0, 0.4, -9)))
	load.drop()
	await _until(func() -> bool: return wreckage.moving() > 0, 60)
	check_eq(wreckage.moving(), 1, "what it falls on gets out of the way")
	load.free()
	_teardown()


## Those that fly have their origin in their middle, and those that stand, at their feet: all of them burst up and out. How fast, in
## the mean of their pieces, is what those that fly did with the bodies that they had before.
func test_what_flies_bursts_up_and_out() -> void:
	await _setup()
	var wreckage: Wreckage = _vfx.wreckage
	seed(5)
	for who: Array in [["drone_", 3.94, 4.11], ["hunter_", 4.83, 4.44], ["sniper_", 5.31, 2.73], ["sentinel_", 3.5, 2.0]] as Array[Array]:
		var up: float = 0.0
		var out: float = 0.0
		var thrown: int = 0
		for kind: StringName in Wreckage._shapes:
			if not kind.begins_with(who[0] as String):
				continue
			for i: int in 60:
				wreckage.clear()
				var speed: Vector3 = (wreckage.throw(kind, Transform3D(Basis.IDENTITY, Vector3(0, 3, 0)), Vector3.ZERO) as RigidBody3D).linear_velocity
				up += speed.y
				out += Vector2(speed.x, speed.z).length()
				thrown += 1
		check(up / thrown > (who[1] as float) * 0.93, "%s up, %.2f" % [who[0], up / thrown])
		check(out / thrown > (who[2] as float) * 0.93, "%s out, %.2f" % [who[0], out / thrown])
	_teardown()


## Each pile is one more thing to draw, and there are fifty.
func test_an_empty_pile_is_not_drawn() -> void:
	await _setup()
	var wreckage: Wreckage = _vfx.wreckage
	var piles: Dictionary = wreckage.get("_piles")
	var seen: Callable = func() -> Array:
		return piles.keys().filter(func(kind: StringName) -> bool: return (piles[kind] as Wreckage.Pile).node.visible)
	wreckage.clear()
	check_eq(seen.call(), [], "none at first")
	var kind: StringName = &"drone_body"
	wreckage.lay(kind, Transform3D(Basis.IDENTITY, Vector3(12.0, 0.2, 0.0)))
	wreckage.lay(kind, Transform3D(Basis.IDENTITY, Vector3(12.0, 0.2, 3.0)))
	check_eq(seen.call(), [kind], "only the one that has something")
	wreckage._wake(kind, piles[kind] as Wreckage.Pile, 0)
	check_eq(seen.call(), [kind], "one is left")
	wreckage._wake(kind, piles[kind] as Wreckage.Pile, 1)
	check_eq(seen.call(), [], "both are in the air")
	wreckage.lay(kind, Transform3D(Basis.IDENTITY, Vector3(12.0, 0.2, 0.0)))
	check_eq(seen.call(), [kind], "and again")
	check_eq(wreckage.count(), 3)
	wreckage.clear()
	check_eq(seen.call(), [], "nor after all is swept")
	_teardown()


## With every body busy, one of them is left in the pile to wake another up: maybe in the very place of that one.
func test_waking_one_up_loses_none() -> void:
	await _setup()
	var wreckage: Wreckage = _vfx.wreckage
	wreckage.clear()
	var kind: StringName = &"sentinel_body"
	var pile: Wreckage.Pile = (wreckage.get("_piles") as Dictionary)[kind]
	for i: int in 10:
		wreckage.lay(kind, Transform3D(Basis.IDENTITY, Vector3(12.0, 0.2, i)))
	var wanted: Vector3 = Vector3(12.0, 0.2, 4.0)
	pile.next = 4
	for i: int in Wreckage.BODIES:
		wreckage.throw(kind, Transform3D(Basis.IDENTITY, Vector3(-8, 3, -9)), Vector3.ZERO)
	await _ticks(1)
	check_eq(wreckage.moving(), Wreckage.BODIES, "all of them busy")
	wreckage._wake(kind, pile, 4)
	var there: Array = (wreckage.get("_pieces") as Array).filter(func(one: Wreckage.Piece) -> bool:
			return one.age != INF and one.body.global_position.distance_to(wanted) < 0.01)
	check_eq(there.size(), 1, "the one that was asked for, where it lay")
	check(pile.places[4].origin.distance_to(wanted) > 5.0 and pile.sunk[4] < 0.0, "and the other one lies in its place: %s" % pile.places[4].origin)
	_teardown()


## What stops on something that nobody sees falls to where it is seen to lie.
func test_no_piece_rests_in_the_air() -> void:
	await _setup()
	var shelf: StaticBody3D = StaticBody3D.new()
	shelf.collision_layer = Level.LAYER_BARRIER
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(20, 0.4, 20)
	shelf.add_child(shape)
	_main.add_child(shelf)
	shelf.global_position = Vector3(0, 3, -9)
	await _ticks(2)
	var at: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0, 3.6, -9))
	for i: int in 6:
		_vfx.wreckage.throw(&"sentinel_tank", at, Vector3.ZERO)
	await _until(func() -> bool: return _vfx.wreckage.moving() == 0, 60 * 12)
	check_eq(_vfx.wreckage.count(), 6)
	var pile: Wreckage.Pile = (_vfx.wreckage.get("_piles") as Dictionary)[&"sentinel_tank"]
	for i: int in 6:
		check(pile.places[i].origin.y < 1.0, "on the floor: %.2f" % pile.places[i].origin.y)
	_teardown()


## One that never stops takes a body only for some time.
func test_every_piece_gives_up_in_the_end() -> void:
	await _setup()
	var body: RigidBody3D = _vfx.wreckage.throw(&"sentinel_tank", Transform3D(Basis.IDENTITY, Vector3(0, 2, -9)), Vector3.ZERO)
	body.gravity_scale = 0.0
	for i: int in roundi((Wreckage.SECONDS + Wreckage.LET_GO_SECONDS + 1.0) * 60.0):
		body.angular_velocity = Vector3.UP * 3.0
		body.linear_velocity = Vector3.ZERO
		await tree.physics_frame
	body.gravity_scale = Wreckage.FALL
	check_eq(_vfx.wreckage.moving(), 0, "nothing for the physics")
	await _ticks(roundi(Wreckage.SINK_SECONDS * 60.0) + 5)
	check_eq(_vfx.wreckage.count(), 0, "nor is it left up there")
	_teardown()


## A slow motion that is ending has no stop in the middle.
func test_nothing_holds_a_slow_motion() -> void:
	await _setup()
	_spawn(&"walker", 6.0)
	var one: Enemy = _spawn(&"walker", 0.0)
	_vfx.warp.slow(0.4, 0.1)
	while _vfx.warp.get("_time_left") as float > 0.08:
		await tree.process_frame
	check(_vfx.warp.is_active(), "it has not ended")
	var scale: float = Engine.time_scale
	_session.set("_multi_kill_time", 0.0)
	_kill(one)
	check_near(Engine.time_scale, scale)
	_teardown()


func test_low_quality_has_fewer_pieces() -> void:
	await _setup()
	_session.is_harmless = true
	for i: int in 8:
		_kill(_spawn(&"walker", (i % 5) * 2.0 - 4.0))
		await _ticks(150)
	await _ticks(500)
	var much: int = _vfx.wreckage.count()
	check(much > 60, "with the medium one: %d" % much)
	Settings.data.quality = SettingsData.Quality.LOW
	Settings.apply()
	await _ticks(roundi(Wreckage.SINK_SECONDS * 60.0) + 5)
	_check_low()
	check(_vfx.wreckage.count() >= 9, "some are still there")
	for i: int in 3:
		for j: int in 4:
			_kill(_spawn(&"walker", j * 2.0 - 4.0))
		check(_vfx.wreckage.moving() <= Wreckage.BODIES_LOW, "moving: %d" % _vfx.wreckage.moving())
		await _ticks(660)
	_check_low()
	_teardown()


func _check_low() -> void:
	var piles: Dictionary = _vfx.wreckage.get("_piles")
	for kind: StringName in piles:
		var pile: Wreckage.Pile = piles[kind]
		check(pile.used <= Wreckage.RESTING_LOW, "%s: %d" % [kind, pile.used])
		check_eq(pile.node.multimesh.visible_instance_count, pile.used)


## Seconds that a chip is in the air, as its shader works them out.
func _flight(chip: Transform3D) -> float:
	var up: float = chip.basis.x.y
	return (up + sqrt(up * up + 2.0 * Remains.GRAVITY * maxf(chip.origin.y - chip.basis.z.x, 0.0))) / Remains.GRAVITY


func test_low_quality_leaves_less() -> void:
	await _setup()
	_kill(_spawn(&"walker", 0.0))
	var much: int = _vfx.remains.splinters.count()
	_vfx.call("_clear")
	Settings.data.quality = SettingsData.Quality.LOW
	Settings.apply()
	_kill(_spawn(&"walker", 0.0))
	var few: int = _vfx.remains.splinters.count()
	check(few > 5 and few < much / 2.0, "%d and %d" % [few, much])
	check(_vfx.remains.splinters.limit < 400, "at most")
	_teardown()


func test_each_phase_tears_something_from_the_guardian() -> void:
	await _setup()
	var guardian: Guardian = _session.spawn_enemy(&"guardian") as Guardian
	_session.is_harmless = true
	await _ticks(20)
	var torn: Array[StringName] = []
	guardian.torn.connect(func(piece: StringName, _from: Transform3D, _count: int) -> void: torn.append(piece))
	for phase: int in [2, 3]:
		var before: int = _vfx.wreckage.count()
		var had: int = torn.size()
		for i: int in 40:
			if guardian.phase == phase:
				break
			guardian.is_open = true
			guardian.hit(60.0, _player.vortex_center(), guardian.aim_node().global_position)
			await _ticks(1)
		check_eq(guardian.phase, phase)
		check(torn.size() > had, "phase %d" % phase)
		check(_vfx.wreckage.count() > before, "and it falls to the floor")
		await _ticks(200)
	_teardown()


## The scenes show it whole, down or burst, whatever happened in the fight.
func test_the_story_finds_the_guardian_as_it_wants_it() -> void:
	await _setup()
	_session.stage_guardian(&"standing")
	var guardian: Guardian = _session.guardian
	check_eq(_missing(guardian), 0, "before the fight")
	_session.stage_guardian(&"down")
	check_eq(_missing(guardian), 4, "after it")
	_session.stage_guardian(&"standing")
	check_eq(_missing(guardian), 0, "and again")
	_teardown()


func test_the_scenes_find_the_floor_clear() -> void:
	await _setup()
	_kill(_spawn(&"walker", 0.0))
	_kill(_spawn(&"drone", 3.0))
	await _ticks(20)
	var cutscene: Cutscene = _vfx.cutscene
	check(cutscene != null, "it is listened to")
	for told: Dictionary in cutscene.shot_started.get_connections():
		if (told["callable"] as Callable).get_object() != _vfx:
			cutscene.shot_started.disconnect(told["callable"] as Callable)
	cutscene.shot_started.emit(0)
	check_eq(_vfx.wreckage.count() + _vfx.falling.falling(), 0, "no large pieces")
	check(_vfx.remains.marks.count() > 0, "but the stains are there")
	_kill(_spawn(&"walker", 0.0))
	cutscene.shot_started.emit(1)
	check(_vfx.wreckage.count() > 0, "nothing goes while somebody looks")
	_teardown()


## A crowd of pieces is heard as a few.
func test_the_pieces_are_heard_to_fall() -> void:
	await _setup()
	var clink: AudioStreamWAV = SoundBank.sound(&"clink")
	var heard: Array[int] = [0, 0]
	_vfx.wreckage.touched.connect(func(_at: Vector3, _weight: float) -> void: heard[0] += 1)
	for i: int in 3:
		_kill(_spawn(&"walker", i * 3.0 - 3.0))
	var most: int = 0
	for i: int in 120:
		await tree.physics_frame
		most = maxi(most, _audio._voices.filter(func(one: AudioStreamPlayer3D) -> bool:
				return one.playing and one.stream == clink).size())
	check(heard[0] > 10, "they do touch the floor: %d" % heard[0])
	check(most >= 1 and most <= AudioDirector.CLINKS, "%d at once" % most)
	_teardown()


func _endless_fumes() -> int:
	return (_vfx.remains.get("_fumes") as Array).filter(func(one: Remains.Fume) -> bool: return one.left > 3600.0).size()


func _light_power() -> float:
	var power: float = 0.0
	for item: Effect in _vfx.lights.items:
		power = maxf(power, item.get("_energy") as float if item.is_playing() else 0.0)
	return power


func _missing(guardian: Guardian) -> int:
	var skeleton: Skeleton3D = (guardian.find_children("*", "Skeleton3D", true, false)[0]) as Skeleton3D
	var total: int = 0
	for titles: Array in Guardian.LOSSES:
		for title: StringName in titles:
			if skeleton.get_bone_pose_scale(skeleton.find_bone(title)).x < 0.5:
				total += 1
	return total


func _spawn(kind: StringName, x: float) -> Enemy:
	var enemy: Enemy = _session.spawn_enemy(kind, Vector3(x, 0.0 if kind == &"walker" else 3.0, -9))
	enemy.can_fire = false
	if kind == &"walker":
		enemy.global_position.y = Walker.CENTER
		enemy.set("state", Walker.State.WALKING)
	return enemy


func _kill(enemy: Enemy) -> void:
	enemy.hit(10000.0, enemy.global_position + Vector3(0, 0.4, 8), enemy.global_position + Vector3(0, 0.2, 1))


func _until(condition: Callable, most: int) -> void:
	for i: int in most:
		if condition.call():
			return
		await tree.physics_frame


func _ticks(count: int) -> void:
	for i: int in count:
		await tree.physics_frame
	await tree.process_frame


func _frames(count: int) -> void:
	for i: int in count:
		await tree.process_frame


func _setup() -> void:
	Settings.data = SettingsData.new()
	Settings.apply()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_session = _main.get_node("World/GameSession")
	_player = _main.get_node("World/Player")
	_vortex = _main.get_node("World/Vortex")
	_session.record_path = _record_path
	var spawner: DebrisSpawner = _main.get_node("World/DebrisSpawner")
	spawner.max_count = 0
	tree.root.add_child(_main)
	spawner.set_physics_process(false)
	_vfx = _main.get_node("World/Vfx")
	_audio = _main.get_node("World/Audio")
	for i: int in 60:
		if _main.get("is_loaded"):
			break
		await tree.process_frame
	_main.set_physics_process(false)
	_main.call("start_endless")
	_session.set_physics_process(false)
	Arena.enter(_session)
	_player.intent = PlayerIntent.new()
	await _ticks(3)


func _teardown() -> void:
	tree.paused = false
	Engine.time_scale = 1.0
	_main.free()
	Settings.data = SettingsData.new()
	Settings.apply()
	Settings.set_process(false)
	DirAccess.remove_absolute(_record_path)

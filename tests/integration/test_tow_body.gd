extends ErrandCase
## What is towed is really there: nothing goes through it, wherever it comes from, while it is towed and while it settles.

## In metres: how far into it something may be in a tick, and once nothing moves.
const MOST_INTO: float = 0.12
const MOST_LEFT: float = 0.05
## Faster than this, something has exploded. In m/s.
const MOST_SPEED: float = 16.0
const SIZE: Vector3 = Vector3(2.4, 2.4, 5.0)

var _load: Node3D
var _deepest: float = 0.0
var _fastest: float = 0.0


func _init() -> void:
	_is_plain = true


func _tied() -> void:
	await _setup(&"tow_container", Tow.new())
	for piece: Debris in Debris.active.duplicate() as Array[Debris]:
		piece.free()
	_errand.play(_step, true)
	_load = _level().tow_load(&"container")
	_player.teleport(_load.global_position + Vector3(0, 0, (_errand.call("_hook_reach") as float) - 0.1))
	await _ticks(3)
	_deepest = 0.0
	_fastest = 0.0


func _drop(at: Vector3, kind: Debris.Kind = Debris.Kind.CRATE) -> Debris:
	var piece: Debris = Debris.create(kind, 0 if kind == Debris.Kind.CRATE else 10)
	piece.position = at
	_main.get_node("World/DebrisSpawner").add_child(piece)
	return piece


## How far into it something of that size is.
func _into(size: Vector3, at: Transform3D) -> float:
	var its: Transform3D = Transform3D(_load.global_basis.orthonormalized(), _load.global_transform * (Vector3.UP * SIZE.y / 2.0))
	return BoxOverlap.depth(its, SIZE / 2.0, at.orthonormalized(), size / 2.0)


## Goes on for so many ticks, looking at each one of them.
func _watch(pieces: Array[Debris], ticks: int, does: Callable = Callable()) -> void:
	for i: int in ticks:
		if does.is_valid():
			does.call()
		await _ticks(1)
		for piece: Debris in pieces:
			_deepest = maxf(_deepest, _into(piece.size, piece.global_transform))
			if piece.state == Debris.State.LOOSE:
				_fastest = maxf(_fastest, piece.linear_velocity.length())


func _check_apart(what: String) -> void:
	check(_deepest < MOST_INTO, "%s: %.2f m into it" % [what, _deepest])
	check(_fastest < MOST_SPEED, "%s: at %.1f m/s" % [what, _fastest])


func test_a_piece_ahead_of_it() -> void:
	await _tied()
	var pieces: Array[Debris] = [_drop(_load.global_position + Vector3(0.0, 0.4, 3.6)), _drop(_load.global_position + Vector3(0.9, 0.5, 4.8), Debris.Kind.CAR)]
	var from: Vector3 = pieces[0].global_position
	_walk_to(_player.global_position + Vector3(0, 0, 20))
	await _watch(pieces, 260)
	_check_apart("ahead")
	check(pieces[0].global_position.distance_to(from) > 1.0, "it has been shoved")
	_teardown()


func test_a_piece_beside_it() -> void:
	await _tied()
	var pieces: Array[Debris] = [_drop(_load.global_position + Vector3(2.0, 0.4, 1.5)), _drop(_load.global_position + Vector3(-2.0, 0.4, -1.0))]
	# It turns, and its ends sweep to its sides.
	_walk_to(_player.global_position + Vector3(20, 0, 2))
	await _watch(pieces, 260)
	_check_apart("beside")
	_teardown()


func test_a_piece_that_falls_on_it() -> void:
	await _tied()
	var pieces: Array[Debris] = [_drop(_load.global_position + Vector3(0.2, 5.0, 0.8))]
	_walk_to(_player.global_position + Vector3(0, 0, 20))
	await _watch(pieces, 60)
	check(pieces[0].global_position.y > 2.0, "it lies on it: %.1f" % pieces[0].global_position.y)
	await _watch(pieces, 200)
	_check_apart("on it")
	_teardown()


func test_a_piece_launched_at_it() -> void:
	await _tied()
	_walk_to(_player.global_position + Vector3(0, 0, 20))
	await _ticks(90)
	for side: float in [-1.0, 1.0] as Array[float]:
		var from: Vector3 = _load.global_position + _load.global_basis.orthonormalized() * Vector3(side * 5.0, 1.2, 0.0)
		var piece: Debris = _drop(from)
		piece.capture(Vector3.UP)
		piece.launch(Transform3D(Basis.IDENTITY, from), from.direction_to(_load.global_position + Vector3.UP * 1.2), 10.0)
		var hits: Array[int] = [0]
		piece.impacted.connect(func(_piece: Debris, _to: Node3D, _at: Vector3) -> void: hits[0] += 1)
		for i: int in 60:
			await _ticks(1)
			var local: Vector3 = _load.global_basis.orthonormalized().inverse() * (piece.global_position - _load.global_position)
			check(local.x * side > SIZE.x / 2.0 - 0.1 or absf(local.z) > SIZE.z / 2.0 - 0.1 or local.y > SIZE.y - 0.1,
					"it stays on its side: %s" % local)
		check_eq(hits[0], 1, "it hits it, once")
		check_eq(piece.state, Debris.State.LOOSE, "and falls there")
		piece.free()
	_teardown()


## The last stretch is the fastest one.
func test_while_it_settles() -> void:
	await _tied()
	var to: Vector3 = _level().point(&"container_to")
	_load.global_position = to + Vector3(0.0, 0.0, -8.0)
	_errand.set("_trail", PackedVector3Array([_load.global_position, to + Vector3(0.5, 0.0, -2.0)]))
	var pieces: Array[Debris] = [_drop(to + Vector3(0.3, 0.4, 0.0)), _drop(to + Vector3(-0.6, 0.4, -2.2)), _drop(to + Vector3(1.9, 0.4, -4.4))]
	await _ticks(20)
	_player.teleport(to + Vector3(0.5, 0.0, -2.0))
	await _watch(pieces, 220)
	check(_acts.has(&"container_placed"), "it is in its place")
	_check_apart("settling")
	_deepest = 0.0
	await _watch(pieces, 60)
	check(_deepest < MOST_LEFT, "and nothing is left in it: %.2f" % _deepest)
	_teardown()


## What is in the vortex goes round it, and is not lost.
func test_the_vortex_beside_it() -> void:
	await _tied()
	var pieces: Array[Debris] = []
	for i: int in 5:
		pieces.append(_drop(_player.vortex_center() + Vector3.RIGHT.rotated(Vector3.UP, i) * 1.8))
	_vortex.carry(pieces)
	await _ticks(30)
	# As near as they get to it, along its side.
	for i: int in 180:
		var along: float = lerpf(3.0, -3.0, i / 180.0)
		var at: Vector3 = _load.global_transform.orthonormalized() * Vector3(SIZE.x / 2.0 + 0.7, 0.0, along)
		_player.teleport(Vector3(at.x, 0.0, at.z))
		await _ticks(1)
		if i > 20:
			for piece: Debris in pieces:
				_deepest = maxf(_deepest, _into(piece.size * piece.visual_scale, piece.global_transform))
	check(_deepest < MOST_INTO, "in orbit: %.2f m into it" % _deepest)
	check_eq(_vortex.model.item_ids().size(), 5, "it loses none")
	for piece: Debris in pieces:
		check_eq(piece.state, Debris.State.ORBITING, "still in orbit")
	_teardown()


## Between it and a wall there is no room: nothing trembles nor flies away.
func test_what_is_trapped_against_a_wall() -> void:
	await _tied()
	# The limit of the place, to the west.
	var wall: float = -24.0
	_load.global_position = Vector3(wall + 4.5, 0.0, 4.0)
	_load.global_rotation.y = 0.0
	_errand.set("_trail", PackedVector3Array([_load.global_position, Vector3(wall + 0.6, 0.0, 4.0)]))
	_player.teleport(Vector3(wall + 0.6, 0.0, 7.6))
	var pieces: Array[Debris] = [_drop(Vector3(wall + 0.7, 0.4, 4.0)), _drop(Vector3(wall + 0.8, 0.5, 2.4), Debris.Kind.CAR)]
	await _ticks(2)
	for i: int in 90:
		# Straight against them, whatever the thread says.
		_load.global_position.x = maxf(_load.global_position.x - 5.0 / 60.0, wall + SIZE.x / 2.0 + 0.05)
		_errand.set("_trail", PackedVector3Array([_load.global_position, _player.global_position]))
		await _watch(pieces, 1)
	check(_fastest < MOST_SPEED, "nothing explodes: %.1f m/s" % _fastest)
	_deepest = 0.0
	_fastest = 0.0
	await _watch(pieces, 90)
	check(_deepest < MOST_INTO, "nothing is left in it: %.2f" % _deepest)
	for piece: Debris in pieces:
		check(_level().is_inside(piece.global_position + Vector3.UP * 0.5), "in the place: %s" % piece.global_position)
	_teardown()


func test_the_wreckage() -> void:
	await _tied()
	var wreckage: Wreckage = _main.find_children("*", "Wreckage", true, false)[0]
	# One that lies there since long ago, and one that has just fallen.
	wreckage.lay(&"sentinel_body", Transform3D(Basis.IDENTITY, _load.global_position + Vector3(0.0, 0.4, 4.4)))
	var flying: RigidBody3D = wreckage.throw(&"sentinel_tank", Transform3D(Basis.IDENTITY, _load.global_position + Vector3(0.6, 0.2, 3.6)), Vector3.ZERO) as RigidBody3D
	check_eq(wreckage.moving(), 1)
	_walk_to(_player.global_position + Vector3(0, 0, 20))
	var most: int = 0
	var deepest: float = 0.0
	for i: int in 260:
		await _ticks(1)
		most = maxi(most, wreckage.moving())
		for piece: Wreckage.Piece in wreckage.get("_pieces") as Array:
			if piece.age != INF:
				deepest = maxf(deepest, _into(piece.box.size, piece.body.global_transform))
	check(most >= 2, "what lies still is shoved too: %d moving" % most)
	check(deepest < 0.2, "none is in it: %.2f" % deepest)
	check(is_instance_valid(flying), "")
	_teardown()


## Its body is of the step: whoever stops it leaves nothing, and nobody is stopped by it.
func test_it_leaves_no_body() -> void:
	await _tied()
	check_eq(MovingLoad.active.size(), 1, "while it is towed")
	_walk_to(_player.global_position + Vector3(0, 0, 20))
	await _ticks(60)
	check_eq(MovingLoad.active[0].collision_layer & (Level.LAYER_WORLD | Level.LAYER_BARRIER | Level.LAYER_CAMERA), 0, "neither the player nor the camera")
	_errand.stop()
	await _ticks(2)
	check_eq(MovingLoad.active.size(), 0, "and then none")
	_teardown()

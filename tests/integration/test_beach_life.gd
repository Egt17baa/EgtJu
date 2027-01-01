extends TestCase
## Who lives on the rock of the station: that it is out of the way, and what a fight makes of it.

const TICK: float = 1.0 / 60.0

var _beach: Beach


func test_the_plants_are_where_nobody_walks() -> void:
	await _setup()
	var life: BeachLife = _beach.creatures
	check_eq(life.plants.size(), BeachLife.PLANTS, "all of them")
	check(_beach.can_reach(Vector2(_beach.start.position.x, _beach.start.position.z)), "one walks from the start")
	for at: Vector3 in life.plants:
		if _beach.can_reach(Vector2(at.x, at.z)):
			check(false, "one is in the way: %s" % at)
			break
	_beach.free()


func test_the_flowers_close_while_there_is_a_fight() -> void:
	await _setup()
	var life: BeachLife = _beach.creatures
	_run(life, 2.0)
	check_eq(life.closed, 0.0, "open")
	_beach.be_alarmed(true)
	_run(life, 2.0)
	check_eq(life.closed, 1.0, "closed")
	check(life.pulse < 0.5, "and the medusas are dark: %.2f" % life.pulse)
	_beach.be_alarmed(false)
	_beach.feel(Level.Feeling.CALM, Vector3.ZERO, 1.0)
	_run(life, BeachLife.CALM_SECONDS + 3.0)
	check(life.closed < 0.1, "they open again: %.2f" % life.closed)
	_run(life, 8.0)
	check(absf(life.pulse - 1.0) < 0.05, "and all is as always: %.2f" % life.pulse)
	_beach.free()


func test_a_blow_is_felt_and_goes_away() -> void:
	await _setup()
	var life: BeachLife = _beach.creatures
	_beach.feel(Level.Feeling.BLOW, Vector3(4.0, 0.0, 2.0), 0.9)
	check_eq(life.shock, 0.9, "the plants feel it")
	_run(life, 1.5)
	check_eq(life.shock, 0.0, "not for long")
	_beach.free()


func test_the_medusas_are_far_and_slow() -> void:
	const NEAREST: float = 45.0
	const FASTEST: float = 1.6
	await _setup()
	var life: BeachLife = _beach.creatures
	var last: PackedVector3Array = life.medusas.duplicate()
	for i: int in int(BeachLife.ARC_SECONDS):
		life._process(1.0)
		for k: int in last.size():
			var at: Vector3 = life.medusas[k]
			if at.distance_to(last[k]) > FASTEST or Vector2(at.x, at.z).distance_to(Vector2(0.0, -16.0)) < NEAREST:
				check(false, "%d: %s, from %s" % [k, at, last[k]])
				_beach.free()
				return
		last = life.medusas.duplicate()
	check(true, "all around")
	_beach.free()


func test_low_goes_without_them() -> void:
	await _setup()
	_beach.apply_quality(SettingsData.Quality.LOW)
	check(not _beach.creatures.visible and not _beach.creatures.is_processing(), "nothing of it is there")
	_beach.apply_quality(SettingsData.Quality.HIGH)
	check(_beach.creatures.visible, "and it comes back")
	_beach.free()


func _run(life: BeachLife, seconds: float) -> void:
	for i: int in int(seconds / TICK):
		life._process(TICK)


func _setup() -> void:
	_beach = Place.create(&"beach") as Beach
	tree.root.add_child(_beach)
	_beach.creatures.set_process(false)
	await tree.physics_frame

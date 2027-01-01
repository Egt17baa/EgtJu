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

extends TestCase
## The machine of the reactor: always at work, harder in a fight, and never in the way.

const STEP: float = 1.0 / 30.0

var _level: Reactor
var _works: ReactorWorks


func test_it_works_harder_in_a_fight() -> void:
	await _setup()
	var calm: float = _turned(1.0)
	check(calm > 0.02, "the ring turns when nobody fights: %.3f" % calm)
	_level.be_alarmed(true)
	_run(5.0)
	var hard: float = _turned(1.0)
	check(hard > calm * 2.0, "faster in a fight: %.3f" % hard)
	check(hard < 0.35, "but never so much that the room seems to turn: %.3f" % hard)
	_level.be_alarmed(false)
	_run(5.0)
	check_near(_turned(1.0), calm, 0.005, "and calm again")
	_teardown()


## Two groups of pumps, that take turns and stay in their cylinders.
func test_the_pumps_take_turns() -> void:
	await _setup()
	var pumps: Array[Node3D] = _works._pumps
	var lowest: float = INF
	var highest: float = -INF
	for i: int in 300:
		_works._process(STEP)
		lowest = minf(lowest, pumps[0].position.y)
		highest = maxf(highest, pumps[0].position.y)
		check_near(pumps[0].position.y + pumps[1].position.y, ReactorWorks.PUMP_RISE, 0.001, "one goes up as the other goes down")
	check(lowest >= 0.0 and lowest < 0.05 and highest > 1.45 and highest <= ReactorWorks.PUMP_RISE, "from %.2f to %.2f" % [lowest, highest])
	_teardown()


func test_a_blow_shakes_the_coolant_and_the_tender_looks_at_it() -> void:
	await _setup()
	_run(2.0)
	var blow: Vector3 = Vector3(9.0, 0.0, 12.0)
	_level.feel(Level.Feeling.BLOW, blow, 1.0)
	_works._process(STEP)
	check(_works.slosh > 0.4, "it moves: %.2f" % _works.slosh)
	_run(1.2)
	var head: Transform3D = _works._head.global_transform
	var neck: Vector3 = head * Vector3(0.0, 2.0, Reactor.CORE_POSITION.z + ReactorWorks.RAIL_FAR)
	var ahead: Vector3 = head.basis * Vector3.FORWARD
	var to_blow: Vector3 = (blow - neck) * Vector3(1.0, 0.0, 1.0)
	check(ahead.normalized().dot(to_blow.normalized()) > 0.9, "its head looks there: %.2f" % ahead.normalized().dot(to_blow.normalized()))
	_level.feel(Level.Feeling.BLOW, blow, 1.0)
	_level.feel(Level.Feeling.BLOW, blow, 1.0)
	check(_works.slosh <= ReactorWorks.SLOSH, "many blows do not spill it")
	_run(8.0)
	check(_works.slosh < 0.01, "and it calms down")
	_teardown()


## Who is badly hurt sees it beat, slowly; who is not, does not.
func test_the_coolant_beats_with_who_is_hurt() -> void:
	await _setup()
	_level.feel(Level.Feeling.HURT, Vector3.ZERO, 0.3)
	check_eq(_most_beat(2.0), 0.0, "a scratch is nothing")
	_level.feel(Level.Feeling.HURT, Vector3.ZERO, 0.85)
	check(_most_beat(2.0) > 0.9, "badly")
	_run(8.0)
	check_eq(_most_beat(1.0), 0.0, "and it ends")
	_teardown()


func test_the_air_of_the_pit_is_let_out_after_a_fight() -> void:
	await _setup()
	_level.feel(Level.Feeling.CALM, Vector3.ZERO, 1.0)
	_works._process(STEP)
	check(_works.relief > 1.5, "more of it")
	_run(6.0)
	check_eq(_works.relief, 1.0, "for a while")
	_teardown()


## On its rail, over the pit: it is never where somebody can walk, and it gets to all the pumps.
func test_the_tender_stays_on_its_rail() -> void:
	await _setup()
	var visited: Dictionary[int, bool] = {}
	for i: int in 30 * 120:
		_works._process(STEP)
		var at: Vector3 = _works._tender.transform * Vector3(0.0, 1.0, Reactor.CORE_POSITION.z + ReactorWorks.RAIL_FAR)
		if _level._limit_distance(Vector2(at.x, at.z)) > 0.0:
			check(false, "it is among them at %s" % at)
			break
		if _works._work_left > 0.0:
			visited[roundi(rad_to_deg(_works._at))] = true
	check_eq(visited.size(), ReactorWorks.STOPS.size(), "it stops at all of them")
	check(_works.find_children("*", "CollisionObject3D", true, false).is_empty(), "nothing of it has a body")
	_teardown()


func test_low_goes_without_it() -> void:
	await _setup()
	for quality: SettingsData.Quality in [SettingsData.Quality.LOW, SettingsData.Quality.MEDIUM, SettingsData.Quality.HIGH] as Array[SettingsData.Quality]:
		_level.apply_quality(quality)
		check_eq(_works.is_processing(), quality != SettingsData.Quality.LOW, "quality %d works" % quality)
		check_eq(_works._tender.visible, quality != SettingsData.Quality.LOW, "quality %d, the tender" % quality)
	_teardown()


## The shots of the story are of others, and a reactor that sleeps is still.
func test_it_sleeps_with_the_core() -> void:
	await _setup()
	_level.begin_shot(&"reactor_dark", &"close")
	check(not _works._tender.visible, "nobody is there")
	_level._process(STEP)
	check_eq(_turned(1.0), 0.0, "it does not turn")
	_level.end_shots()
	check(_works._tender.visible, "back")
	_level._process(STEP)
	check(_turned(1.0) > 0.02, "and it turns")
	_teardown()


func _turned(seconds: float) -> float:
	var before: float = _works._ring_turn
	_run(seconds)
	return fposmod(_works._ring_turn - before, TAU)


func _most_beat(seconds: float) -> float:
	var most: float = 0.0
	for i: int in roundi(seconds / STEP):
		_works._process(STEP)
		most = maxf(most, _works.coolant.get_shader_parameter(&"beat"))
	return most


func _run(seconds: float) -> void:
	for i: int in roundi(seconds / STEP):
		_works._process(STEP)


func _setup() -> void:
	_level = Reactor.new()
	tree.root.add_child(_level)
	_level.apply_quality(SettingsData.Quality.HIGH)
	_works = _level.works
	await tree.physics_frame


func _teardown() -> void:
	_level.free()

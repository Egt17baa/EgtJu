extends TestCase
## The workshop of the dock: it wakes up with the robot, mends its rover and looks at who plays, and is never in the way.

const STEP: float = 1.0 / 30.0
## Of the rover, that is under the arm, and how high the camera gets.
const ROVER: Rect2 = Rect2(-8.65, -4.8, 2.7, 5.8)
const OVER_ALL: float = 2.9

var _level: Dock
var _works: DockWorks


## Its bones stay together and under the ceiling, its hand gets to all its tasks, and it goes from one to another over the rover.
func test_the_arm_mends_the_rover() -> void:
	await _setup()
	var done: Dictionary[int, bool] = {}
	for i: int in 30 * 70:
		_works._process(STEP)
		var elbow: Vector3 = _works._fore.transform * (DockWorks.SHOULDER + Vector3.DOWN * DockWorks.UPPER)
		check_near(elbow.distance_to(_works._upper.transform * (DockWorks.SHOULDER + Vector3.DOWN * DockWorks.UPPER)), 0.0, 0.01, "its elbow")
		var wrist: Vector3 = DockWorks.SHOULDER + Vector3.DOWN * (DockWorks.UPPER + DockWorks.FORE)
		check_near((_works._hand.transform * wrist).distance_to(_works._fore.transform * wrist), 0.0, 0.01, "its wrist")
		check(absf(elbow.x) < 9.2, "nor does it go through the wall: %.2f" % elbow.x)
		check(elbow.y < 5.7, "its elbow fits under the rail: %.2f" % elbow.y)
		var tip: Vector3 = _works._hand.transform * (wrist + Vector3.DOWN * DockWorks.HAND)
		check(tip.y > OVER_ALL or ROVER.has_point(Vector2(tip.x, tip.z)), "its hand, %s, is over the rover" % tip)
		# Over its roof.
		check(tip.y > 2.4 or tip.z > -0.75 or tip.z < -3.4, "it does not go through it: %s" % tip)
		if tip.y < 2.35:
			done[_works._task] = true
		if not failures.is_empty():
			break
	check_eq(done.size(), DockWorks.TASKS.size(), "all its tasks")
	check(_works.find_children("*", "CollisionObject3D", true, false).is_empty(), "nothing of it has a body")
	_teardown()


func test_the_arm_goes_up_in_a_fight() -> void:
	await _setup()
	_run(12.0)
	_level.be_alarmed(true)
	_run(6.0)
	var least: float = INF
	var places: Vector2 = Vector2(INF, -INF)
	for i: int in 30 * 26:
		_works._process(STEP)
		least = minf(least, _works._pose.w)
		places = Vector2(minf(places.x, _works._pose.x), maxf(places.y, _works._pose.x))
	check(least > 3.9, "out of the way: %.2f" % least)
	check(places.y - places.x > 2.0, "and it keeps watch: %s" % places)
	_level.be_alarmed(false)
	_run(6.0)
	check(_works._pose.w < 3.5, "then it goes on with its work: %.2f" % _works._pose.w)
	_teardown()


func test_a_blow_makes_it_sway_and_the_patient_look() -> void:
	await _setup()
	_run(1.0)
	var blow: Vector3 = Vector3(2.0, 0.0, 4.0)
	_level.feel(Level.Feeling.BLOW, blow, 1.0)
	_level.feel(Level.Feeling.BLOW, blow, 1.0)
	check_eq(_works.sway, DockWorks.SWAY, "no more than that")
	_run(1.2)
	check(_gaze().dot(((blow - DockWorks.NECK) * Vector3(1.0, 0.0, 1.0)).normalized()) > 0.95, "they look at it: %s" % _gaze())
	_run(6.0)
	check(_works.sway < 0.01, "and it stops")
	_teardown()


func test_the_patient_follows_who_plays() -> void:
	await _setup()
	var camera: Camera3D = Camera3D.new()
	_level.add_child(camera)
	camera.make_current()
	for at: Vector3 in [Vector3(5.0, 1.8, 3.0), Vector3(-4.0, 1.8, 2.0)] as Array[Vector3]:
		camera.global_position = at
		_run(2.0)
		check(_gaze().dot(((at - DockWorks.NECK) * Vector3(1.0, 0.0, 1.0)).normalized()) > 0.95, "at %s: %s" % [at, _gaze()])
	camera.global_position = Vector3(8.0, 1.8, -5.5)
	_run(2.0)
	check(absf(_works._look.x) <= DockWorks.HEAD_MOST.x + 0.001, "but their neck has a limit")
	_teardown()


func test_the_displays_follow_the_pulse() -> void:
	await _setup()
	check_near(_pulse(2.0), DockWorks.PULSE.x, 0.05, "calm")
	_level.be_alarmed(true)
	check_near(_pulse(2.0), DockWorks.PULSE.y, 0.05, "in a fight")
	_level.feel(Level.Feeling.HURT, Vector3.ZERO, 0.9)
	var hurt: float = _pulse(1.0)
	check(hurt > DockWorks.PULSE.y + 0.5 and hurt < 3.0, "hurt: %.2f" % hurt)
	_teardown()


## All is still until the robot opens its eyes, and then it takes a while.
func test_it_wakes_up_with_the_robot() -> void:
	await _setup()
	_level.begin_shot(&"dock_window", &"")
	var limp: Vector4 = _works._pose
	_run(3.0)
	check_eq(_works.awake, 0.0, "asleep")
	check(_works._pose.is_equal_approx(limp), "the arm hangs")
	check(_works._look.y > 0.4, "the patient sleeps")
	_level.begin_shot(&"vega_wakes", &"")
	_works._process(STEP)
	check(_works.awake > 0.0 and _works.awake < 0.1, "little by little")
	_run(DockWorks.WAKE_SECONDS)
	check_eq(_works.awake, 1.0, "awake")
	_level.end_shots()
	_run(1.0)
	check_eq(_works.awake, 1.0, "and it goes on")
	_teardown()


## Where nothing moves by itself, they sleep and wake up at once.
func test_in_low_it_wakes_up_too() -> void:
	await _setup()
	_level.apply_quality(SettingsData.Quality.LOW)
	var up: Basis = _works._head.transform.basis
	_level.begin_shot(&"dock_window", &"")
	check_eq(_works.pulse.get_shader_parameter(&"awake"), 0.0, "the displays sleep")
	check(not _works._head.transform.basis.is_equal_approx(up), "the head is bowed")
	_level.end_shots()
	check_eq(_works.awake, 1.0, "awake")
	check_eq(_works.pulse.get_shader_parameter(&"awake"), 1.0, "and so are the displays")
	check(_works._head.transform.basis.is_equal_approx(up), "the head is up again")
	# The quality may change while they sleep, or as they wake up.
	_level.apply_quality(SettingsData.Quality.HIGH)
	_level.begin_shot(&"dock_window", &"")
	_run(1.0)
	_level.begin_shot(&"vega_wakes", &"")
	_run(0.5)
	_level.apply_quality(SettingsData.Quality.LOW)
	check_eq(_works.awake, 1.0, "nor does it stay half asleep")
	check(_works._head.transform.basis.is_equal_approx(up), "with the head up")
	_teardown()


func test_low_is_still() -> void:
	await _setup()
	for quality: SettingsData.Quality in [SettingsData.Quality.LOW, SettingsData.Quality.MEDIUM, SettingsData.Quality.HIGH] as Array[SettingsData.Quality]:
		_level.apply_quality(quality)
		check_eq(_works.is_processing(), quality != SettingsData.Quality.LOW, "quality %d works" % quality)
		check_eq(_works._hand.visible, quality != SettingsData.Quality.LOW, "quality %d, the arm" % quality)
	_teardown()


func test_the_comfort_mode_is_calmer() -> void:
	await _setup()
	var usual: float = _pulse(4.0)
	var settings: SettingsData = Settings.data
	Settings.data = SettingsData.new()
	Settings.data.comfort = true
	check_near(_pulse(4.0), usual * 0.5, 0.02, "at half the pace")
	_level.feel(Level.Feeling.BLOW, Vector3.ZERO, 1.0)
	check_eq(_works.sway, 0.0, "a blow does not make the arm sway")
	Settings.data = settings
	_teardown()


func _gaze() -> Vector3:
	return (_works._head.transform.basis * Basis(Vector3.UP, DockWorks.FACING) * Vector3.BACK * Vector3(1.0, 0.0, 1.0)).normalized()


func _pulse(seconds: float) -> float:
	var before: float = _works._beats
	_run(seconds)
	return (_works._beats - before) / seconds


func _run(seconds: float) -> void:
	for i: int in roundi(seconds / STEP):
		_works._process(STEP)


func _setup() -> void:
	_level = Dock.new()
	tree.root.add_child(_level)
	_level.apply_quality(SettingsData.Quality.HIGH)
	_works = _level.works
	await tree.physics_frame


func _teardown() -> void:
	_level.free()

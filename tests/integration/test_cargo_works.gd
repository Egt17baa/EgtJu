extends TestCase
## The cargo deck at work: the containers that go around it on their line, the machine of the shelves and the straps around the
## columns of no weight.

const STEP: float = 1.0 / 30.0

var _works: CargoWorks
var _model: Node3D


func _begin() -> void:
	_model = Node3D.new()
	for title: StringName in CargoWorks.PARTS:
		var part: MeshInstance3D = MeshInstance3D.new()
		part.name = title
		part.mesh = BoxMesh.new()
		_model.add_child(part)
	tree.root.add_child(_model)
	_works = CargoWorks.new(_model)
	tree.root.add_child(_works)
	_works.set_process(false)


func _end() -> void:
	_works.free()
	_model.free()


func _pass(seconds: float) -> void:
	for i: int in roundi(seconds / STEP):
		_works._process(STEP)


func test_the_containers_go_around() -> void:
	_begin()
	_pass(4.0)
	var before: Array[Vector3] = []
	for i: int in CargoWorks.CARRIERS:
		before.append(_works.carrier(i).origin)
	_pass(2.0)
	for i: int in CargoWorks.CARRIERS:
		var at: Vector3 = _works.carrier(i).origin
		if absf(before[i].x - at.x) > 1.0:
			# It went out by a mouth, and has come in by the other one.
			continue
		var gone: float = at.distance_to(before[i]) / 2.0
		check(gone > 0.4 and gone < 1.5, "slowly: %.2f m/s" % gone)
		check(signf(at.z - before[i].z) == (-1.0 if at.x < 0.0 else 1.0), "to the north by the west, and back by the east")
		check_eq(_works.is_loaded(i), at.x < 0.0, "empty over the lanes")
	for i: int in 240:
		_pass(1.0)
		for k: int in CargoWorks.CARRIERS:
			check(absf(_works.carrier(k).origin.z) <= CargoWorks.LINE_END + 0.01, "within the hall")
	_end()


func test_they_stop_and_swing() -> void:
	_begin()
	_pass(3.0)
	_works.is_alarmed = true
	_pass(6.0)
	var before: Vector3 = _works.carrier(0).origin
	_pass(1.0)
	check(_works.carrier(0).origin.distance_to(before) < 0.01, "in a fight the line is still")
	var least: float = 1.0
	_works.feel(Level.Feeling.BLOW, Vector3.ZERO, 1.0)
	for i: int in 60:
		_works._process(STEP)
		for k: int in CargoWorks.CARRIERS:
			least = minf(least, _works.carrier(k).basis.y.normalized().dot(Vector3.UP))
	check(least < 0.998 and least > 0.97, "a blow makes them swing: %.4f" % least)
	_works.is_alarmed = false
	_pass(6.0)
	check(_works.carrier(0).origin.distance_to(before) > 1.0, "and it starts again")
	_end()


## Blow after blow, each one before the last has ended: what hangs goes on from where it is, and is moved more.
func test_a_blow_goes_on_from_the_last_one() -> void:
	const FRAME: float = 1.0 / 60.0
	_begin()
	# With the line still: none goes out by a mouth to come in by the other one.
	_works.is_alarmed = true
	for gap: float in [0.25, 0.8, 1.7, 3.0] as Array[float]:
		_pass(12.0)
		var fastest: float = 0.0
		var widest: float = 0.0
		for blow: int in 8:
			_works.feel(Level.Feeling.BLOW, Vector3(3.0, 0.0, 20.0 if blow % 2 == 0 else -20.0), 1.0)
			for i: int in roundi(gap / FRAME):
				var before: Array[float] = _leans()
				_works._process(FRAME)
				var now: Array[float] = _leans()
				for k: int in now.size():
					fastest = maxf(fastest, absf(now[k] - before[k]))
					widest = maxf(widest, absf(now[k]))
		check(fastest < 0.008, "blows each %.2f s: no jumps: %.4f rad in a frame" % [gap, fastest])
		check(widest > 0.05 and widest <= CargoWorks.SWING_MOST, "blows each %.2f s: they swing: %.3f" % [gap, widest])
	_end()


func _leans() -> Array[float]:
	var all: Array[float] = []
	for i: int in CargoWorks.CARRIERS:
		all.append(_works.carrier(i).basis.get_euler().z)
	return all


func test_the_machine_takes_boxes_to_the_shelves() -> void:
	_begin()
	var carried: int = 0
	var bare: int = 0
	for i: int in 3600:
		_works._process(STEP)
		if _works.has_box():
			carried += 1
		else:
			bare += 1
		check(absf(_works.machine.z) < 24.5 and _works.machine.y > CargoWorks.SHELVES.x - 0.01 and _works.machine.y < CargoWorks.SHELVES.y + 0.01, "on its rail")
	check(carried > 900 and bare > 300, "it comes and goes: %d and %d" % [carried, bare])
	_works.is_alarmed = true
	_pass(14.0)
	var before: Vector3 = _works.machine
	_pass(2.0)
	check(_works.machine.distance_to(before) < 0.01 and _works.machine.y < CargoWorks.SHELVES.x + 0.01, "in a fight it waits, low")
	_end()


func test_the_straps_stand_where_nothing_weighs() -> void:
	_begin()
	_works._process(STEP)
	check(not (_works.get_node(^"Straps") as Node3D).visible, "without columns, none")
	var zone: GravityZone = GravityZone.new(GravityField.Kind.LIFT, 2.2, 6.0)
	zone.position = Vector3(3.6, 0.0, 6.0)
	tree.root.add_child(zone)
	zone.set_physics_process(false)
	zone.strength = 1.0
	_pass(0.5)
	check((_works.get_node(^"Straps") as Node3D).visible and _works.held(0) > 0.1 and _works.held(0) < 0.9, "they rise little by little")
	_pass(3.0)
	check_eq(_works.held(0), 1.0, "up to standing")
	zone.strength = 0.0
	_pass(3.0)
	check_eq(_works.held(0), 0.0, "and lie down as it goes off")
	zone.free()
	_end()


func test_low_does_without() -> void:
	_begin()
	_works.apply_quality(SettingsData.Quality.LOW)
	check(not _works.is_processing() and not (_works.get_node(^"Straps") as Node3D).visible, "all is still")
	var shown: Array[bool] = []
	for title: NodePath in [^"HungTeal", ^"HungWhite", ^"HungHoney"] as Array[NodePath]:
		shown.append((_works.get_node(title) as Node3D).visible)
	check_eq(shown, [false, false, true] as Array[bool], "with fewer boxes on the line")
	_works.apply_quality(SettingsData.Quality.HIGH)
	check((_works.get_node(^"HungTeal") as Node3D).visible, "that come back")
	_end()


func test_the_comfort_mode_is_calmer() -> void:
	var usual: float = _gone()
	var settings: SettingsData = Settings.data
	Settings.data = SettingsData.new()
	Settings.data.comfort = true
	check_near(_gone(), usual * 0.5, 0.05, "at half the pace")
	_begin()
	_works.feel(Level.Feeling.BLOW, Vector3.ZERO, 1.0)
	_pass(0.5)
	for i: int in CargoWorks.CARRIERS:
		check_near(_works.carrier(i).basis.y.dot(Vector3.UP), 1.0, 0.0001, "nothing swings")
	_end()
	Settings.data = settings


## How far the line goes in two seconds.
func _gone() -> float:
	_begin()
	var before: Vector3 = _works.carrier(0).origin
	_pass(2.0)
	var far: float = _works.carrier(0).origin.distance_to(before)
	_end()
	return far

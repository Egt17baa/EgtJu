extends TestCase
## Who works in the hangar: they go about their work, run from a fight and come back.

var _crew: HangarCrew


func _begin() -> void:
	_crew = HangarCrew.new()
	_crew.set_process(false)
	tree.root.add_child(_crew)
	_crew.set_process(false)


func _pass(seconds: float) -> void:
	for i: int in roundi(seconds * 30.0):
		_crew._process(1.0 / 30.0)


func _robots() -> Array:
	return _crew.get("_robots")


func test_they_work() -> void:
	_begin()
	var before: Array = _robots().map(func(one: HangarCrew.Robot) -> float: return one.z)
	var crane: Vector3 = (_crew.get("_trolley") as Node3D).position
	_pass(4.0)
	for i: int in _robots().size():
		check(absf(_robots()[i].z - before[i]) > 3.0, "robot %d goes on its way" % i)
	check((_crew.get("_trolley") as Node3D).position.distance_to(crane) > 1.0, "so does the crane")
	for i: int in 40:
		_pass(5.0)
		for one: HangarCrew.Robot in _robots():
			check(one.z > HangarCrew.GALLERY_Z.x - 0.3 and one.z < HangarCrew.GALLERY_Z.y + 0.3, "on the gallery: %.1f" % one.z)
	_crew.free()


func test_they_hide_from_a_fight() -> void:
	_begin()
	_pass(2.0)
	_crew.is_alarmed = true
	_pass(4.0)
	var places: Array = _robots().map(func(one: HangarCrew.Robot) -> float: return one.z)
	var crane: Vector3 = (_crew.get("_trolley") as Node3D).position
	_pass(2.0)
	for i: int in _robots().size():
		var one: HangarCrew.Robot = _robots()[i]
		check(one.fear >= 1.0 and one.z == places[i], "robot %d is still" % i)
		for other: HangarCrew.Robot in _robots():
			check(other == one or other.side != one.side or absf(other.z - one.z) > 1.2, "each in its place")
	check((_crew.get("_trolley") as Node3D).position.distance_to(crane) < 0.01, "and the crane stops")
	_crew.is_alarmed = false
	_pass(8.0)
	for i: int in _robots().size():
		check(_robots()[i].fear == 0.0 and absf(_robots()[i].z - places[i]) > 2.0, "robot %d works again" % i)
	_crew.free()

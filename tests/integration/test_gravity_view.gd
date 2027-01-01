extends TestCase
## The light of what gravity holds: it never covers what is behind it.

var _view: GravityView
var _camera: Camera3D
var _beams: Array[GravityView.Beam] = []


func _begin(places: Array[Vector3]) -> void:
	_camera = Camera3D.new()
	tree.root.add_child(_camera)
	_camera.position = Vector3(0, 3, 0)
	_camera.make_current()
	_view = GravityView.new()
	tree.root.add_child(_view)
	_beams.clear()
	for at: Vector3 in places:
		_beams.append(GravityView.add(GravityField.Kind.LIFT, at, 2.0, 6.0))
	for i: int in 60:
		_view._process(1.0 / 30.0)


func _end() -> void:
	for beam: GravityView.Beam in _beams:
		GravityView.remove(beam)
	_view.free()
	_camera.free()


func test_one_in_the_way_steps_aside() -> void:
	_begin([Vector3(0, 0, -1), Vector3(0.3, 0, -8), Vector3(9, 0, -8), Vector3(0, 0, -40), Vector3(0, 0, 9)])
	check(_beams[0].in_way > 0.95, "the one that has the camera inside: %.2f" % _beams[0].in_way)
	check(_beams[1].in_way > 0.95, "the one before what is looked at: %.2f" % _beams[1].in_way)
	check(_beams[2].in_way < 0.05, "not the one at a side: %.2f" % _beams[2].in_way)
	check(_beams[3].in_way < 0.05, "nor one that is far: %.2f" % _beams[3].in_way)
	check(_beams[4].in_way < 0.05, "nor one behind")
	_end()


func test_four_in_line_are_as_one() -> void:
	_begin([Vector3(5, 0, -10), Vector3(7.5, 0, -15), Vector3(10, 0, -20), Vector3(12.5, 0, -25), Vector3(-15, 0, -10)])
	var all: float = 0.0
	for i: int in 4:
		all += _beams[i].share
	check(all < 1.35, "together: %.2f" % all)
	check(_beams[4].share > 0.98, "the one that is alone, whole")
	_end()


## Where there is no light there are no triangles: its ribbons are a small part of what a full column would cover.
func test_it_has_no_fill() -> void:
	_begin([Vector3(0, 0, -10)])
	var columns: MultiMesh = _view.get("_columns")
	var ribbons: int = columns.mesh.surface_get_array_len(0) / 6
	check_eq(ribbons, GravityView.RAYS + 2)
	_end()

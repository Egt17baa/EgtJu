extends TestCase


func _at(x: float, turn: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), Vector3(x, 0.0, 0.0))


func test_how_deep() -> void:
	var one: Vector3 = Vector3.ONE
	check_eq(BoxOverlap.depth(_at(0.0), one, _at(2.5), one), 0.0, "apart")
	check_near(BoxOverlap.depth(_at(0.0), one, _at(1.9), one), 0.1, 0.0001, "a little into it")
	check_near(BoxOverlap.depth(_at(0.0), one, _at(2.3, PI / 4.0), one), 1.0 + sqrt(2.0) - 2.3, 0.0001, "by its corner")
	check_near(BoxOverlap.depth(_at(0.0), Vector3(1.0, 0.1, 1.0), _at(0.3), one), 1.1, 0.0001, "the shortest way out")


## Two bars in a cross: only what is between their edges tells them apart.
func test_edges() -> void:
	var a: Transform3D = Transform3D(Basis(Vector3.RIGHT, PI / 4.0), Vector3.ZERO)
	var b: Transform3D = Transform3D(Basis(Vector3.UP, PI / 2.0) * Basis(Vector3.RIGHT, PI / 4.0), Vector3(0.0, 1.5, 0.0))
	check_eq(BoxOverlap.depth(a, Vector3(4.0, 0.5, 0.5), b, Vector3(4.0, 0.5, 0.5)), 0.0)
	b.origin.y = 1.3
	check_near(BoxOverlap.depth(a, Vector3(4.0, 0.5, 0.5), b, Vector3(4.0, 0.5, 0.5)), sqrt(2.0) - 1.3, 0.0001)

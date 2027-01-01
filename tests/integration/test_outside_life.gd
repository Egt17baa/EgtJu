extends TestCase
## What moves around the station when it is seen from space.

const HOUR: int = 360

var _outside: Outside
var _life: OutsideLife


func test_the_antennas_turn_on_their_feet() -> void:
	await _setup()
	for i: int in OutsideLife.ANTENNAS.size():
		var fork: Node3D = _outside.find_child("fork_%d" % i, true, false) as Node3D
		var foot: Vector3 = OutsideLife.foot_of(i)
		var furthest: float = 0.0
		for step: int in HOUR:
			_life._process(0.25)
			furthest = maxf(furthest, (fork.transform * foot).distance_to(foot))
		check(furthest < 0.01, "%d stays on its foot: %.3f" % [i, furthest])
		check(not fork.transform.is_equal_approx(Transform3D.IDENTITY), "%d turns" % i)
	_outside.free()


func test_the_pods_never_go_through_the_hull() -> void:
	const HULL: float = 27.0 * Outside.STATION_SCALE
	await _setup()
	var nearest: float = INF
	for step: int in HOUR:
		for i: int in OutsideLife.PODS:
			var at: Vector3 = _life._pod_at(i, step * 0.5)
			nearest = minf(nearest, Vector2(at.x, at.z).length())
	check(nearest > HULL, "%.2f m from its axis, which has %.2f of hull" % [nearest, HULL])
	_outside.free()


func test_low_goes_without_the_pods() -> void:
	await _setup()
	_outside.apply_quality(SettingsData.Quality.LOW)
	check(not (_life.get_child(0) as Node3D).visible, "no pods")
	var pods: MultiMesh = (_life.get_child(0) as MultiMeshInstance3D).multimesh
	var last: Transform3D = pods.get_instance_transform(0)
	_life._process(1.0)
	check_eq(pods.get_instance_transform(0), last, "nor are they worked out")
	_outside.apply_quality(SettingsData.Quality.HIGH)
	check((_life.get_child(0) as Node3D).visible, "and they come back")
	_outside.free()


func _setup() -> void:
	_outside = Place.create(&"outside") as Outside
	tree.root.add_child(_outside)
	_life = _outside.get_node(^"OutsideLife") as OutsideLife
	_life.set_process(false)
	await tree.physics_frame

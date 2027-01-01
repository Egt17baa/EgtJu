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


## The small pieces of the station are its wall where it is narrow: without them its lit windows would hang in the void.
func test_the_station_is_closed_in_low() -> void:
	const FAR: float = 40.0
	const BODY: float = 9.0
	const DEEPER: float = 1.5
	await _setup()
	var shapes: Array[TriangleMesh] = []
	var is_low: Array[bool] = []
	_outside.apply_quality(SettingsData.Quality.LOW)
	for node: Node in _outside.find_children("hull_*", "MeshInstance3D", true, false):
		shapes.append((node as MeshInstance3D).mesh.generate_triangle_mesh())
		is_low.append((node as MeshInstance3D).is_visible_in_tree())
	var open: PackedStringArray = []
	var looked: int = 0
	for height: float in range(-30, 28, 1) as Array[int]:
		for i: int in 48:
			var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 48.0)
			var middle: Vector3 = Outside.STATION + Vector3.UP * (height + 0.37)
			var nearest: Vector2 = Vector2(INF, INF)
			for k: int in shapes.size():
				var hit: Dictionary = shapes[k].intersect_segment(middle + way * FAR, middle - way * FAR)
				if not hit.is_empty():
					var deep: float = FAR - ((hit["position"] as Vector3) - middle).dot(way)
					nearest.x = minf(nearest.x, deep)
					if is_low[k]:
						nearest.y = minf(nearest.y, deep)
			# What is out of its body is the ring and its arms.
			if nearest.x < FAR - BODY or nearest.x > FAR:
				continue
			looked += 1
			if nearest.y > nearest.x + DEEPER:
				open.append("%.0f m, %d" % [height, i])
	check(looked > 1000, "its wall is there: %d" % looked)
	check(open.is_empty(), "%d holes of %d: %s" % [open.size(), looked, open.slice(0, 8)])
	_outside.free()


func _setup() -> void:
	_outside = Place.create(&"outside") as Outside
	tree.root.add_child(_outside)
	_life = _outside.get_node(^"OutsideLife") as OutsideLife
	_life.set_process(false)
	await tree.physics_frame

extends TestCase
## The machines of the hangar: the crane and its load, the arms that mend a ship, the great door and who goes by outside. What is
## asked of them is that they work in calm, that they stop in a fight and that a blow is seen on them.

const STEP: float = 1.0 / 30.0

var _works: HangarWorks
var _model: Node3D


func _begin() -> void:
	_model = Node3D.new()
	for title: StringName in HangarWorks.PARTS:
		var part: MeshInstance3D = MeshInstance3D.new()
		part.name = title
		part.mesh = BoxMesh.new()
		_model.add_child(part)
	tree.root.add_child(_model)
	_works = HangarWorks.new(_model)
	tree.root.add_child(_works)
	_works.set_process(false)


func _end() -> void:
	_works.free()
	_model.free()


func _pass(seconds: float) -> void:
	for i: int in roundi(seconds / STEP):
		_works._process(STEP)


func _part(title: String) -> Node3D:
	return _model.get_node(title) as Node3D


func test_the_crane_works_and_its_load_hangs() -> void:
	_begin()
	_pass(1.0)
	var before: Vector3 = _works.trolley
	_pass(6.0)
	check(_works.trolley.distance_to(before) > 1.5, "it goes on its way")
	var fastest: float = 0.0
	var widest: float = 0.0
	for i: int in 2400:
		var at: Vector3 = _works.trolley
		_works._process(STEP)
		fastest = maxf(fastest, _works.trolley.distance_to(at) / STEP)
		widest = maxf(widest, _works.swing.length())
		check(_works.trolley.z >= HangarWorks.CRANE_Z.x - 0.01 and _works.trolley.z <= HangarWorks.CRANE_Z.y + 0.01, "within its way")
	check(fastest < 3.6, "it is heavy: %.1f m/s" % fastest)
	check(widest > 0.002 and widest < 0.08, "what hangs follows a little later: %.3f" % widest)
	_end()


func test_a_fight_stops_them() -> void:
	_begin()
	_pass(3.0)
	_works.is_alarmed = true
	_works.feel(Level.Feeling.WAVE, Vector3.ZERO, 1.0)
	_pass(8.0)
	var before: Vector3 = _works.trolley
	_pass(1.0)
	check(_works.trolley.distance_to(before) < 0.01, "the crane is still")
	check(_works.door <= -HangarWorks.DOOR_DOWN + 0.01, "the great door has come down a bit: %.2f" % _works.door)
	for i: int in HangarWorks.ARMS.size():
		check(_works.tool_of(i).y > HangarWorks.SHIP_TOP + 1.5, "the arm %d is out of the way: %.1f" % [i, _works.tool_of(i).y])
	check(not _works.is_welding(), "nobody welds")
	_works.is_alarmed = false
	_works.feel(Level.Feeling.CALM, Vector3.ZERO, 1.0)
	_pass(12.0)
	check(_works.door >= -0.01, "it is open again")
	check(_works.trolley.distance_to(before) > 0.5, "and the crane works")
	_end()


func test_the_arms_touch_the_ship() -> void:
	_begin()
	var least: float = 99.0
	var welded: float = 0.0
	for i: int in 1800:
		_works._process(STEP)
		if _works.is_welding():
			welded += STEP
			least = minf(least, _works.tool_of(_works.welder()).distance_to(_works.spot()))
	check(welded > 10.0 and welded < 50.0, "they weld for a while, and rest: %.0f s" % welded)
	check(least < 0.05, "where they look at: %.2f" % least)
	_end()


## On the back of the ship, each one at all of its spots, and within the reach of its two pieces.
func test_the_arms_go_round_their_spots() -> void:
	_begin()
	var ship: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(HangarWorks.SHIP_TURN)), HangarWorks.SHIP)
	var seen: Array[Dictionary] = [{}, {}]
	for i: int in 3000:
		_works._process(STEP)
		for index: int in 2:
			var arm: HangarWorks.Arm = _works.get("_arms")[index]
			if arm.way >= 1.0:
				var at: Vector3 = ship.affine_inverse() * arm.tool
				seen[index][at.snappedf(0.05)] = true
				check(at.y > 7.0 and at.y < 8.2, "arm %d is at the back of the ship: %s" % [index, at])
				check(arm.tool.distance_to(arm.shoulder) < HangarWorks.UPPER + HangarWorks.FORE, "arm %d gets there: %s" % [index, at])
	for index: int in 2:
		check_eq(seen[index].size(), 4, "the spots of arm %d" % index)
	_end()


func test_a_blow_shakes_what_hangs() -> void:
	_begin()
	_works.is_alarmed = true
	_pass(25.0)
	var before: float = _works.swing.length()
	_works.feel(Level.Feeling.BLOW, _works.trolley + Vector3(5.0, -12.0, 0.0), 1.0)
	_pass(0.5)
	check(_works.swing.length() > before + 0.02, "it swings: %.3f" % _works.swing.length())
	check(_works.swing.length() < 0.2, "not too much")
	_pass(20.0)
	check(_works.swing.length() < 0.02, "and it ends")
	_end()


## Folded and still, so that only the blows move them.
func test_a_blow_does_not_make_the_arms_jump() -> void:
	const FRAME: float = 1.0 / 60.0
	_begin()
	_works.is_alarmed = true
	_pass(12.0)
	var rest: Vector3 = _works.tool_of(0)
	var fastest: float = 0.0
	var widest: float = 0.0
	for blow: int in 12:
		_works.feel(Level.Feeling.BLOW, HangarWorks.SHIP, 1.0)
		for i: int in 25:
			var before: Vector3 = _works.tool_of(0)
			_works._process(FRAME)
			fastest = maxf(fastest, _works.tool_of(0).distance_to(before))
			widest = maxf(widest, _works.tool_of(0).distance_to(rest))
	check(fastest < 0.08, "no jumps: %.3f m in a frame" % fastest)
	check(widest > 0.12, "but they shake: %.2f m" % widest)
	_pass(6.0)
	check(_works.tool_of(0).distance_to(rest) < 0.01, "and it ends")
	_end()


## Whatever a blow brings, what hangs, the arms and the sparks are somewhere.
func test_nothing_goes_nowhere() -> void:
	_begin()
	_pass(1.0)
	for at: Vector3 in [Vector3(NAN, 0.0, 1.0), Vector3(1.0, NAN, 1.0), Vector3.ONE * NAN, Vector3.INF, -Vector3.INF] as Array[Vector3]:
		_works.feel(Level.Feeling.BLOW, at, 1.0)
		_pass(0.1)
	_works.feel(Level.Feeling.BLOW, _works.trolley, 1.0)
	_works.feel(Level.Feeling.BLOW, HangarWorks.SHIP, NAN)
	_works._process(0.0)
	_pass(0.5)
	check(_works.swing.is_finite() and _part("crane_load").transform.is_finite(), "the load: %s" % _works.swing)
	# An arm that has lost its place, as it was seen in a play: the sparks wait where they were.
	var sparks: Node3D = _works.get_node(^"Sparks")
	var before: Vector3 = sparks.position
	_works.get("_arms")[_works.welder()].from = Vector3.ONE * NAN
	_works._process(STEP)
	check(before.is_finite() and sparks.position == before, "the sparks: %s" % sparks.position)
	_pass(40.0)
	check(sparks.position.is_finite() and sparks.position != before, "and they go on when it is back")
	_end()


func test_a_ship_goes_by_when_it_is_over() -> void:
	_begin()
	# Until the first one is gone.
	_pass(HangarWorks.TUG_SECONDS + 2.0)
	check(not _part("tug").visible, "nobody is there")
	_works.feel(Level.Feeling.CALM, Vector3.ZERO, 1.0)
	_pass(0.5)
	check(_part("tug").visible, "one leaves")
	_end()


func test_low_does_without() -> void:
	_begin()
	_works.apply_quality(SettingsData.Quality.LOW)
	check(not _works.is_processing() and not _part("tug").visible, "all is still")
	_works.apply_quality(SettingsData.Quality.HIGH)
	check(_works.is_processing(), "and it works again")
	_end()


func test_the_comfort_mode_is_calmer() -> void:
	var settings: SettingsData = Settings.data
	Settings.data = SettingsData.new()
	Settings.data.comfort = true
	_begin()
	_works.feel(Level.Feeling.BLOW, _works.trolley + Vector3(3.0, -10.0, 0.0), 1.0)
	_works._process(STEP)
	check(_works.swing.length() < 0.005, "a blow shakes nothing: %.3f" % _works.swing.length())
	var fastest: float = 0.0
	var has_welded: bool = false
	for i: int in roundi(40.0 / STEP):
		var before: Vector3 = _works.trolley
		_works._process(STEP)
		fastest = maxf(fastest, _works.trolley.distance_to(before) / STEP)
		has_welded = has_welded or _works.is_welding()
		check(not (_works.get_node(^"Sparks") as GPUParticles3D).emitting, "without sparks")
	check(has_welded, "they work all the same")
	check(fastest < 1.8, "at half the pace: %.1f m/s" % fastest)
	_end()
	Settings.data = settings

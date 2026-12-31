extends TestCase
## The runner itself: one test that is aborted, that never ends or that leaves things behind does not touch the next.

const TICKS: int = 60
const MSEC: int = 50


## Not found by the runner: only what is at the top of a file is a test.
class Careless extends TestCase:
	var ended: bool = false


	func leave_everything() -> void:
		check(true, "one check")
		var node: Node = Node.new()
		node.name = "Forgotten"
		tree.root.add_child(node)
		tree.paused = true
		tree.root.size = Vector2i(640, 360)
		Engine.time_scale = 0.25
		Engine.max_fps = 17
		Engine.physics_ticks_per_second = 20
		PhysicsServer3D.area_set_param(tree.root.world_3d.space, PhysicsServer3D.AREA_PARAM_GRAVITY, 1.0)
		Input.action_press(&"ui_up")
		var key: InputEventKey = InputEventKey.new()
		key.keycode = KEY_W
		key.physical_keycode = KEY_W
		key.pressed = true
		Input.parse_input_event(key)
		Settings.path = "user://test_runner_none.cfg"
		Settings.is_paced = true
		Settings.data = SettingsData.new()
		Settings.data.hands = SettingsData.Hands.LEFT
		Settings.apply()


	func leave_nothing() -> void:
		check(true, "one check")
		var node: Node = Node.new()
		tree.root.add_child(node)
		node.queue_free()


	func break_halfway() -> void:
		tree.root.add_child(Node3D.new())
		check(true, "one check")
		await tree.process_frame
		Engine.print_error_messages = false
		(tree.root.get_node_or_null(^"Nobody") as Node).free()


	func never_end() -> void:
		Engine.print_error_messages = false
		while true:
			await tree.process_frame
			Settings.data.volume = 0.123


	func draw_lots() -> void:
		check(true, "one check")
		failures.append(str(randi()))


func test_what_a_test_leaves_is_put_back() -> void:
	var data: Dictionary = Settings.data.to_dict()
	var path: String = Settings.path
	var gravity: float = _gravity()
	var children: int = tree.root.get_child_count()
	var size: Vector2i = tree.root.size
	var result: Dictionary = await _try("leave_everything")
	check_eq(result["problems"].size(), 0, "it is said, not failed")
	var left: String = "\n".join(result["left"])
	for what: String in ["node Forgotten (Node)", "a pause", "a window of (640, 360)", "time_scale = 0.25", "max_fps", "physics_ticks_per_second = 20",
			"gravity = [1.0", "action ui_up", "key W", "Settings.path", "Settings.is_paced", "Settings.data.hands = 1"] as Array[String]:
		check(left.contains(what), "%s in: %s" % [what, left])
	check_eq(tree.root.get_child_count(), children)
	check(not tree.paused, "no pause")
	check_eq(tree.root.size, size)
	check_eq([Engine.time_scale, Engine.max_fps, Engine.physics_ticks_per_second], [1.0, 0, 60])
	check_near(_gravity(), gravity)
	check(not Input.is_action_pressed(&"ui_up") and not Input.is_physical_key_pressed(KEY_W), "nothing held down")
	check_eq(Settings.path, path)
	check(not Settings.is_paced, "as fast as it can")
	check_eq(Settings.data.to_dict(), data)
	result = await _try("leave_nothing")
	check_eq(result["left"].size(), 0, "nothing to say: %s" % [result["left"]])


func test_one_that_breaks_or_never_ends() -> void:
	var children: int = tree.root.get_child_count()
	var result: Dictionary = await _try("break_halfway")
	check_eq(tree.root.get_child_count(), children)
	check(Engine.print_error_messages, "errors are seen again")
	check(result["left"].size() > 0, "it says it")
	result = await _try("never_end")
	check(result["problems"].size() == 1 and (result["problems"][0] as String).begins_with("did not finish"), str(result))
	var volume: float = Settings.data.volume
	for i: int in 3:
		await tree.process_frame
	check_eq(Settings.data.volume, volume, "it does not go on behind the next ones")


func test_the_luck_is_the_same_in_each_test() -> void:
	var first: Dictionary = await _try("draw_lots")
	randi()
	var second: Dictionary = await _try("draw_lots")
	check_eq(second["problems"], first["problems"], "whatever ran before")


func test_the_arguments() -> void:
	var runner: GDScript = tree.get_script()
	check_eq(runner.call("read_args", PackedStringArray([])), {"filter": "", "part": 0, "parts": 1, "seed": 1})
	check_eq(runner.call("read_args", PackedStringArray(["--part=1/3", "--seed=77"])), {"filter": "", "part": 1, "parts": 3, "seed": 77})
	check_eq(runner.call("read_args", PackedStringArray(["--seed=5", "unit/test_x"])), {"filter": "unit/test_x", "part": 0, "parts": 1, "seed": 5})
	var taken: Dictionary[int, bool] = {}
	for i: int in 4:
		taken[runner.call("read_args", PackedStringArray(["--seed=random"]))["seed"]] = true
	check(taken.size() > 1, "another one each time")


func _try(method: String) -> Dictionary:
	var test: Careless = Careless.new()
	return await tree.call("try_test", test, method, TICKS, MSEC)


func _gravity() -> float:
	return PhysicsServer3D.area_get_param(tree.root.world_3d.space, PhysicsServer3D.AREA_PARAM_GRAVITY)

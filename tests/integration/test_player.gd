extends TestCase

const TICK: float = 1.0 / 60.0

var _arena: Arena
var _player: Player


func test_runs_nine_metres_per_second() -> void:
	await _setup()
	_player.intent.move = Vector2(0, 1)
	await _ticks(60)
	check_near(-_player.position.z, 9.0, 0.6, "forward is -Z at yaw 0")
	check_near(_player.position.x, 0.0, 0.01)
	check_near(_player.position.y, 0.0, 0.05, "stays on the floor")
	_teardown()


func test_speed_multiplier_slows_down() -> void:
	await _setup()
	_player.speed_multiplier = 0.55
	_player.intent.move = Vector2(0, 1)
	await _ticks(60)
	check_near(-_player.position.z, 4.95, 0.35)
	_teardown()


func test_oversized_move_is_not_faster() -> void:
	await _setup()
	_player.intent.move = Vector2(0, 5)
	await _ticks(30)
	check_near(_player.velocity.length(), Player.BASE_SPEED, 0.05)
	_teardown()


func test_cannot_leave_the_roof() -> void:
	await _setup()
	for move: Vector2 in [Vector2(0, 1), Vector2(1, 0), Vector2(-1, -1)] as Array[Vector2]:
		_player.teleport(Vector3.ZERO)
		_player.intent.move = move
		await _ticks(600)
		var reach: float = maxf(absf(_player.position.x), absf(_player.position.z))
		check(reach <= Arena.HALF_SIZE, "%s stays inside, got %s" % [move, _player.position])
		check(reach >= Arena.HALF_SIZE - 1.5, "%s reaches the edge, got %s" % [move, _player.position])
		check_near(_player.position.y, 0.0, 0.1, "still on the floor")
	_teardown()


func test_look_turns_the_aim_and_the_movement() -> void:
	await _setup()
	_player.intent.look = Vector2(PI / 2.0, 0)
	_player.intent.move = Vector2(0, 1)
	await _ticks(1)
	_player.intent.look = Vector2.ZERO
	var aim: Vector3 = _player.aim_direction()
	check_near(Vector2(aim.x, aim.z).angle_to(Vector2.RIGHT), 0.0, 0.001, "positive look.x turns right")
	await _ticks(30)
	check(_player.position.x > 3.0, "forward follows the aim")
	_player.intent.look = Vector2(0, 10)
	await _ticks(1)
	check_near(rad_to_deg(asin(_player.aim_direction().y)), 25.0, 0.01, "highest pitch")
	_player.intent.look = Vector2(0, -10)
	await _ticks(1)
	check_near(rad_to_deg(asin(_player.aim_direction().y)), -50.0, 0.01, "lowest pitch")
	_teardown()


func test_vortex_center() -> void:
	await _setup()
	check(_player.vortex_center().is_equal_approx(_player.global_position + Vector3(0, 1.4, 0)),
			"1.4 m above the feet")
	_teardown()


func test_random_points_are_on_free_floor() -> void:
	await _setup()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var space: PhysicsDirectSpaceState3D = _arena.get_world_3d().direct_space_state
	var query: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
	query.collision_mask = Arena.LAYER_WORLD
	var outside: int = 0
	var blocked: int = 0
	for i: int in 500:
		var point: Vector3 = _arena.random_point(rng, 4.0)
		if maxf(absf(point.x), absf(point.z)) > Arena.HALF_SIZE - 4.0 or point.y != 0.0:
			outside += 1
		query.position = point + Vector3.UP * 0.5
		if not space.intersect_point(query).is_empty():
			blocked += 1
	check_eq(outside, 0, "margin respected")
	check_eq(blocked, 0, "never inside an obstacle")
	_teardown()


func test_desktop_controls() -> void:
	var desktop: DesktopInput = DesktopInput.new()
	tree.root.add_child(desktop)
	_key(KEY_W, true)
	_mouse_button(MOUSE_BUTTON_RIGHT, true)
	for i: int in 3:
		var motion: InputEventMouseMotion = InputEventMouseMotion.new()
		motion.screen_relative = Vector2(10, 0)
		tree.root.push_input(motion)
	var intent: PlayerIntent = desktop.poll(TICK)
	check_eq(intent.move, Vector2(0, 1), "W is forward")
	check(intent.absorb and not intent.launch, "the right button absorbs")
	check_near(intent.look.x, 30.0 * DesktopInput.RADIANS_PER_PIXEL, 0.0001, "mouse adds up")
	check_eq(desktop.poll(TICK).look, Vector2.ZERO, "and is consumed once")
	desktop.reset()
	intent = desktop.poll(TICK)
	check_eq(intent.move, Vector2.ZERO, "reset releases the keys")
	check(not intent.absorb, "reset releases the buttons")
	_key(KEY_W, false)
	_mouse_button(MOUSE_BUTTON_RIGHT, false)
	desktop.free()


func test_losing_focus_pauses_and_releases_everything() -> void:
	for what: int in [Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_PAUSED,
			Node.NOTIFICATION_WM_GO_BACK_REQUEST] as Array[int]:
		var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		tree.root.add_child(main)
		var player: Player = main.get_node("World/Player")
		_key(KEY_W, true)
		await _ticks(10)
		check(player.velocity.length() > 1.0, "running before the interruption")
		main.notification(what)
		check(tree.paused, "paused by notification %d" % what)
		var stopped_at: Vector3 = player.position
		await _ticks(10)
		check_eq(player.position, stopped_at, "nothing moves while paused")
		_key(KEY_ESCAPE, true)
		check(not tree.paused, "Esc resumes")
		await _ticks(30)
		check_near(player.velocity.length(), 0.0, 0.01, "W did not stay pressed")
		_key(KEY_ESCAPE, false)
		_key(KEY_W, false)
		tree.paused = false
		main.free()


func test_the_click_that_resumes_does_not_launch() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	check(tree.paused, "Esc pauses")
	_mouse_button(MOUSE_BUTTON_LEFT, true)
	check(not tree.paused, "a click resumes")
	await _ticks(2)
	var player: Player = main.get_node("World/Player")
	check(not player.intent.launch, "without launching")
	_mouse_button(MOUSE_BUTTON_LEFT, false)
	tree.paused = false
	main.free()


## Godot sends an emulated mouse click before each touch, and it must not resume first.
func test_the_tap_that_resumes_does_not_launch() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	var touch: TouchInput = TouchInput.new()
	main.get_node("World").add_child(touch)
	touch.set_area(Vector2(1280, 720), Rect2(0, 0, 1280, 720))
	main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var tap: InputEventScreenTouch = InputEventScreenTouch.new()
	tap.position = tree.root.get_final_transform() * touch.launch_center
	tap.pressed = true
	_send(tap)
	check(not tree.paused, "a tap resumes")
	check(not touch.poll(TICK).launch, "without launching")
	var release: InputEventScreenTouch = tap.duplicate()
	release.pressed = false
	_send(release)
	_send(tap)
	check(touch.poll(TICK).launch, "the next tap does launch")
	_send(release)
	tree.paused = false
	main.free()


func _setup() -> void:
	_arena = Arena.new()
	_player = Player.new()
	tree.root.add_child(_arena)
	tree.root.add_child(_player)
	await _ticks(5)
	_player.teleport(Vector3.ZERO)


func _teardown() -> void:
	_player.free()
	_arena.free()


## Waits for whole ticks, so that every node has already processed them.
func _ticks(count: int) -> void:
	for i: int in count:
		await tree.physics_frame
	await tree.process_frame


func _key(keycode: Key, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = keycode
	event.keycode = keycode
	event.pressed = pressed
	_send(event)


func _mouse_button(button: MouseButton, pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	_send(event)


func _send(event: InputEvent) -> void:
	# Each parsed event must be a new object.
	Input.parse_input_event(event.duplicate())
	Input.flush_buffered_events()

extends TestCase

const TICK: float = 1.0 / 60.0
## Most that the camera may move in one tick relative to a player who is not
## turning. It is three times what the player runs in a tick: a quick zoom, that
## takes a quarter of a second over the whole arm, instead of a cut.
const CAMERA_STEP: float = 0.45
## Whoever sets off another way beside a corner, at once: to be ready for that, the camera would have to come closer beside
## everything that there is, all the time.
const SURPRISE_STEP: float = 2.0
const SURPRISE_TICKS: int = 12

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
	query.collision_mask = Level.LAYER_WORLD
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
		var main: Node = await _add_main()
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


func test_the_click_that_resumes_does_nothing_else() -> void:
	var main: Node = await _add_main()
	var player: Player = main.get_node("World/Player")
	var menu: Menu = main.get_node("UI/PauseMenu")
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	check(tree.paused, "Esc pauses")
	await _ticks(30)
	var resume: Vector2 = tree.root.get_final_transform() * menu.buttons[0].get_global_rect().get_center()
	_mouse_button(MOUSE_BUTTON_LEFT, true, resume)
	_mouse_button(MOUSE_BUTTON_LEFT, false, resume)
	check(not tree.paused, "clicking Continuar resumes")
	for tick: int in 5:
		await _ticks(1)
		check(not player.intent.launch, "launches on tick %d" % tick)
		check(not player.intent.absorb, "absorbs on tick %d" % tick)
	_mouse_button(MOUSE_BUTTON_LEFT, true, resume)
	await _ticks(1)
	check(player.intent.launch, "the next click does work")
	_mouse_button(MOUSE_BUTTON_LEFT, false, resume)
	tree.paused = false
	main.free()


func test_a_stick_held_still_keeps_moving_after_a_pause() -> void:
	var main: Node = await _add_main()
	var player: Player = main.get_node("World/Player")
	_stick(JOY_AXIS_LEFT_Y, -1.0)
	await _ticks(2)
	check_near(player.intent.move.y, 1.0, 0.001, "the stick moves")
	main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _ticks(2)
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	await _ticks(1)
	check_near(player.intent.move.y, 1.0, 0.001, "and still does after resuming")
	_stick(JOY_AXIS_LEFT_Y, 0.0)
	await _ticks(1)
	check_eq(player.intent.move, Vector2.ZERO, "centered")
	tree.paused = false
	main.free()


## In one frame, the stick can go back to the center right after the pause or the
## resume, with its event still waiting in the queue.
func test_a_stick_released_along_with_the_pause_key_stays_centered() -> void:
	for released_on_pause: bool in [true, false] as Array[bool]:
		var note: String = "released when %s" % ("pausing" if released_on_pause else "resuming")
		var main: Node = await _add_main()
		var player: Player = main.get_node("World/Player")
		_stick(JOY_AXIS_LEFT_Y, -1.0)
		await _ticks(2)
		check_near(player.intent.move.y, 1.0, 0.001, "the stick moves")
		for pausing: bool in [true, false] as Array[bool]:
			Input.parse_input_event(_key_event(KEY_ESCAPE, true))
			Input.parse_input_event(_key_event(KEY_ESCAPE, false))
			if pausing == released_on_pause:
				Input.parse_input_event(_stick_event(JOY_AXIS_LEFT_Y, 0.0))
			Input.flush_buffered_events()
			check_eq(tree.paused, pausing, "Esc toggles the pause")
			await _ticks(2)
		check_eq(Input.get_joy_axis(0, JOY_AXIS_LEFT_Y), 0.0, "the real position, " + note)
		check_eq(player.intent.move, Vector2.ZERO, "does not walk alone, " + note)
		_stick(JOY_AXIS_LEFT_Y, 0.0)
		tree.paused = false
		main.free()


func test_held_fingers_are_forgotten_after_losing_focus() -> void:
	var main: Node = await _add_main()
	var player: Player = main.get_node("World/Player")
	var touch: TouchInput = _use_touch(main)
	_finger(0, Vector2(200, 500), true)
	_finger(1, touch.absorb_center, true)
	_finger_drag(0, Vector2(200, 300), Vector2(0, -200))
	await _ticks(2)
	check(player.intent.move.y > 0.9 and player.intent.absorb, "running and absorbing")
	main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _ticks(2)
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	check(not tree.paused, "resumed")
	for tick: int in 3:
		# The fingers never left the screen.
		_finger_drag(0, Vector2(200, 300), Vector2(0, -5))
		_finger_drag(1, touch.absorb_center, Vector2(5, 0))
		await _ticks(1)
		check_eq(player.intent.move, Vector2.ZERO, "move")
		check_eq(player.intent.look, Vector2.ZERO, "look")
		check(not player.intent.absorb and not player.intent.launch, "buttons")
	for role: TouchInput.Role in TouchInput.Role.values() as Array[TouchInput.Role]:
		check(not touch.is_held(role), "role %d is free" % role)
	_finger(0, Vector2(200, 300), false)
	_finger(1, touch.absorb_center, false)
	tree.paused = false
	main.free()


## With three rendered frames per tick, the camera must turn on every one of them.
func test_the_view_turns_every_frame_without_counting_twice() -> void:
	var main: Node = await _add_main()
	var player: Player = main.get_node("World/Player")
	var rig: CameraRig = main.get_node("World/CameraRig")
	await _ticks(2)
	var ticks_per_second: int = Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = 20
	var turned: float = 0.0
	var frames_ahead: int = 0
	for frame: int in 30:
		_mouse_motion(Vector2(10, 0))
		turned += 10.0 * DesktopInput.RADIANS_PER_PIXEL
		await tree.process_frame
		await tree.process_frame
		check_near(_shown_angles(rig).y, -turned, 0.0001, "shown yaw on frame %d" % frame)
		if absf(player.look_yaw + turned) > 0.001:
			frames_ahead += 1
	check(frames_ahead >= 5, "the view runs ahead of the ticks, on %d frames" % frames_ahead)
	await _ticks(2)
	check_near(player.look_yaw, -turned, 0.0001, "the ticks add up to the same turn")
	check_near(_shown_angles(rig).y, -turned, 0.0001, "and the view does not move back")

	# Far beyond the limit.
	for frame: int in 8:
		_mouse_motion(Vector2(0, 2000))
		await tree.process_frame
		await tree.process_frame
		check_near(_shown_angles(rig).x, Player.MIN_PITCH, 0.0001, "the shown pitch is clamped")
	await _ticks(1)
	Engine.physics_ticks_per_second = ticks_per_second
	main.free()


func test_pending_look_is_shown_and_reset_clears_it() -> void:
	var main: Node = await _add_main()
	var rig: CameraRig = main.get_node("World/CameraRig")
	var player: Player = main.get_node("World/Player")
	await _ticks(2)
	_mouse_motion(Vector2(100, 0))
	var expected: float = 100.0 * DesktopInput.RADIANS_PER_PIXEL
	check_near(player.intent.pending_look.x, expected, 0.0001, "pending")
	rig.propagate_notification(Node.NOTIFICATION_PROCESS)
	check_near(rig.camera.global_rotation.y, -expected, 0.0001, "shown before any tick")
	check_near(player.look_yaw, 0.0, 0.0001, "the aim waits for the tick")
	tree.paused = true
	tree.paused = false
	check_eq(player.intent.pending_look, Vector2.ZERO, "reset clears it")
	await _ticks(2)
	check_near(player.look_yaw, 0.0, 0.0001, "and it is never applied")
	check_near(_shown_angles(rig).y, 0.0, 0.0001, "nor shown")
	main.free()


## On a 16:9 screen, whatever size other tests leave: the narrower the screen, the further
## to the left the character is. The box is as wide as the robot running. The arm with the
## glove goes further, up to 0.74 m, and still does not reach the center.
func test_the_character_leaves_the_crosshair_clear() -> void:
	var window: Vector2i = tree.root.size
	tree.root.size = Vector2i(1280, 720)
	var main: Node = await _add_main()
	var player: Player = main.get_node("World/Player")
	var camera: Camera3D = (main.get_node("World/CameraRig") as CameraRig).camera
	var screen: Vector2 = tree.root.get_visible_rect().size
	for pitch: float in [0.0, Player.MIN_PITCH, Player.MAX_PITCH] as Array[float]:
		var note: String = "at pitch %d: " % roundi(rad_to_deg(pitch))
		player.look_pitch = pitch
		await _ticks(3)
		var body: Rect2 = Rect2(_on_screen(camera, player.position) / screen, Vector2.ZERO)
		for x: float in [-0.45, 0.45] as Array[float]:
			for y: float in [0.0, 1.85] as Array[float]:
				body = body.expand(_on_screen(camera, player.position + Vector3(x, y, 0)) / screen)
		check(body.end.x < 0.47, "%sclear of the center, got %s" % [note, body])
		check(body.get_center().x > 0.3, "%snot too far to the left, got %s" % [note, body])
		check(body.end.y < 0.98, "%sthe feet are in view, got %s" % [note, body])
		check(body.get_center().y > 0.55, "%sbelow the center, got %s" % [note, body])
		if pitch == 0.0:
			check(body.get_center().y > 0.66, "in the lower third, got %s" % body)
	main.free()
	tree.root.size = window


## It is only for that that it is nearer: nothing jumps while the view goes up or down.
func test_the_camera_comes_nearer_as_the_player_looks_down() -> void:
	check_near(CameraRig.farthest(0.0), CameraRig.DISTANCE, 0.001, "level")
	check_near(CameraRig.farthest(Player.MAX_PITCH), CameraRig.DISTANCE, 0.001, "up")
	check_near(CameraRig.farthest(Player.MIN_PITCH), CameraRig.HIGH_DISTANCE, 0.001, "down")
	for degree: int in range(-50, 25):
		var step: float = CameraRig.farthest(deg_to_rad(degree + 1)) - CameraRig.farthest(deg_to_rad(degree))
		check(step >= 0.0 and step < 0.1, "at %d degrees: %.2f m" % [degree, step])


func test_aim_origin_is_on_the_line_of_the_crosshair() -> void:
	var main: Node = await _add_main()
	var player: Player = main.get_node("World/Player")
	var camera: Camera3D = (main.get_node("World/CameraRig") as CameraRig).camera
	# In the open, and with a wall right next to the shoulder.
	for place: Vector3 in [Vector3.ZERO, Vector3(-19, 0, -15.0)] as Array[Vector3]:
		player.teleport(place)
		for yaw: float in [0.0, PI / 2.0, 2.0] as Array[float]:
			player.look_yaw = yaw
			player.look_pitch = -0.3
			await _ticks(3)
			var forward: Vector3 = -camera.global_basis.z
			check(forward.is_equal_approx(player.aim_direction()), "the camera looks along the aim")
			var offset: Vector3 = CameraRig.aim_origin(player) - camera.global_position
			check(offset.cross(forward).length() < 0.02, "on the line at %s, yaw %s" % [place, yaw])
			check(offset.dot(forward) >= -0.01, "in front of the camera")
	main.free()


func test_aim_point_is_what_the_crosshair_covers() -> void:
	await _setup()
	_player.look_pitch = deg_to_rad(-20.0)
	var floor_point: Vector3 = CameraRig.aim_point(_player, 40.0, Level.LAYER_WORLD)
	check_near(floor_point.y, 0.0, 0.01, "the floor")
	var ray: Vector3 = floor_point - CameraRig.aim_origin(_player)
	check(ray.normalized().is_equal_approx(_player.aim_direction()), "along the aim")
	_player.look_pitch = deg_to_rad(20.0)
	check_near(CameraRig.aim_point(_player, 40.0, Level.LAYER_WORLD).distance_to(
			CameraRig.aim_origin(_player)), 40.0, 0.01, "nothing there: the full distance")
	_player.teleport(Vector3(-19, 0, -15.0))
	_player.look_pitch = -0.6
	check_near(CameraRig.aim_point(_player, 40.0, Level.LAYER_WORLD).distance_to(
			CameraRig.aim_origin(_player)), CameraRig.MIN_AIM_DISTANCE, 0.01, "never too close")
	_teardown()


func test_the_camera_never_enters_the_obstacles() -> void:
	var main: Node = await _add_main()
	var player: Player = main.get_node("World/Player")
	var rig: CameraRig = main.get_node("World/CameraRig")
	await _ticks(2)
	# Touching the stairwell on each side, a generator, and two corners of the roof.
	var places: Array[Vector3] = [
		Vector3(-19, 0, -15.08), Vector3(-15.08, 0, -18), Vector3(-19, 0, -20.92),
		Vector3(-22.92, 0, -18), Vector3(16, 0, 16.58), Vector3(27, 0, 27), Vector3(29.5, 0, -29.5),
	]
	for place: Vector3 in places:
		for turn: int in 12:
			for pitch: float in [Player.MIN_PITCH, 0.0, 0.1, Player.MAX_PITCH] as Array[float]:
				player.look_yaw = turn * TAU / 12.0
				player.look_pitch = pitch
				player.teleport(place)
				var note: String = "at %s, turn %d, pitch %.1f" % [place, turn, pitch]
				check(not _is_clipping(rig), "right after the teleport " + note)
				await _ticks(1)
				check(not _is_clipping(rig), note)
	main.free()


func test_running_past_obstacles_does_not_jerk_the_camera() -> void:
	await _check_running_past_obstacles(0.0)


func test_running_past_obstacles_looking_a_little_up() -> void:
	await _check_running_past_obstacles(0.1)


func test_running_past_obstacles_looking_up() -> void:
	await _check_running_past_obstacles(0.35)


## Runs along the right and the left of every obstacle, and past the corners of the
## roof. The bound is CAMERA_STEP: see there.
func _check_running_past_obstacles(pitch: float) -> void:
	var main: Node = await _add_main()
	var player: Player = main.get_node("World/Player")
	var rig: CameraRig = main.get_node("World/CameraRig")
	var arena: Arena = main.get_node("World/GameSession").get("arena")
	main.set_physics_process(false)
	_silence(main)
	var worst: float = 0.0
	var clipped: int = 0
	var lanes: Array[Transform3D] = []
	for footprint: Rect2 in arena.get("_footprints") as Array[Rect2]:
		for yaw: float in [0.0, PI / 2.0, PI, -PI / 2.0] as Array[float]:
			var turned: Basis = Basis(Vector3.UP, yaw)
			var center: Vector3 = Vector3(footprint.get_center().x, 0, footprint.get_center().y)
			var half: Vector3 = (turned.inverse() * Vector3(footprint.size.x, 0, footprint.size.y)).abs() / 2.0
			for side: float in [-1.0, 1.0] as Array[float]:
				lanes.append(Transform3D(turned, center + turned * Vector3(side * (half.x + 0.6), 0, half.z + 2.5)))
	# Where the floodlight posts used to stand, on the right.
	lanes.append(Transform3D(Basis.IDENTITY, Vector3(26.5, 0, 29.3)))
	lanes.append(Transform3D(Basis(Vector3.UP, PI), Vector3(-26.5, 0, -29.3)))
	for lane: Transform3D in lanes:
		player.look_yaw = lane.basis.get_euler().y
		player.look_pitch = pitch
		player.intent.move = Vector2.ZERO
		player.teleport(lane.origin.clamp(Vector3(-29.5, 0, -29.5), Vector3(29.5, 0, 29.5)))
		await _ticks(1)
		player.intent.move = Vector2(0, 1)
		var last: Vector3 = _camera_offset(rig, player)
		for tick: int in 90:
			await _ticks(1)
			var now: Vector3 = _camera_offset(rig, player)
			if now.distance_to(last) > CAMERA_STEP:
				check(false, "%.2f m in one tick from %s, yaw %.1f, pitch %.2f, tick %d" % [
						now.distance_to(last), lane.origin, player.look_yaw, pitch, tick])
			worst = maxf(worst, now.distance_to(last))
			last = now
			clipped += int(_is_clipping(rig))
	check(worst <= CAMERA_STEP, "worst step: %.2f m" % worst)
	check_eq(clipped, 0, "never inside anything")
	main.free()


## What an enemy hides from the camera is seen through it: what is ahead of the player, never.
func test_an_enemy_on_top_of_the_camera_does_not_hide_the_player() -> void:
	var room: Node3D = await _add_walls([Rect2(-20, 0, 40, 1)] as Array[Rect2], false)
	var player: Player = room.get_node("Player")
	var rig: CameraRig = room.get_node("CameraRig")
	player.look_pitch = 0.0
	for away: float in [12.0, 2.0] as Array[float]:
		# With the wall behind, the camera comes closer.
		player.teleport(Vector3(0, 0, -away))
		player.look_yaw = 0.0
		await _ticks(2)
		var forward: Vector3 = -rig.camera.global_basis.z
		var depth: float = (player.global_position - rig.camera.global_position).dot(forward)
		check(rig.veil_depth() > depth - 1.5, "%.1f m: seen through until the player, %.2f of %.2f" % [away, rig.veil_depth(), depth])
		check(rig.veil_depth() < depth - 0.5, "%.1f m: whole beside them" % away)
	var other: Camera3D = Camera3D.new()
	room.add_child(other)
	other.make_current()
	check_eq(rig.veil_depth(), 0.0, "whole in the scenes")
	room.free()


## In a room, 1.6 m is as close as the player gets to a wall. The shoulder fits there, and
## what is on the other side of the wall must not bring the camera to it.
func test_a_wall_only_brings_the_camera_closer_from_behind() -> void:
	for hollow: bool in [false, true] as Array[bool]:
		await _check_beside_a_wall(hollow)


func _check_beside_a_wall(hollow: bool) -> void:
	var room: Node3D = await _add_walls([Rect2(-20, 0, 40, 1)] as Array[Rect2], hollow)
	var player: Player = room.get_node("Player")
	var rig: CameraRig = room.get_node("CameraRig")
	for away: float in [1.6, 2.0, 3.0] as Array[float]:
		for pitch: float in [0.0, 0.2] as Array[float]:
			for yaw: float in [PI, PI / 2.0, -PI / 2.0, 0.0] as Array[float]:
				player.look_yaw = yaw
				player.look_pitch = pitch
				player.teleport(Vector3(0, 0, -away))
				await _ticks(2)
				var length: float = rig.camera.position.z
				var note: String = "%.1f m from the wall, hollow %s, yaw %.1f, pitch %.1f: %.2f m" % [
						away, hollow, yaw, pitch, length]
				if yaw == 0.0:
					# The camera is between the player and the wall.
					check(length > 0.5 and length < away, "close, but not on the shoulder, " + note)
				else:
					check_near(length, CameraRig.farthest(player.look_pitch), 0.01, "nothing behind, " + note)
				check(not _is_clipping(rig), "outside the wall, " + note)
	room.free()


## Along a wall on each side, and around the corners of a block, outwards and inwards,
## looking ahead or always the same way. Next to a wall, the turn itself may put the wall
## between the player and the camera, which then has to come at once: those ticks only
## have to stay out of the wall and off the shoulder.
func test_running_along_walls_does_not_jerk_the_camera() -> void:
	await _check_along_walls(false)


func test_running_along_hollow_walls_does_not_jerk_the_camera() -> void:
	await _check_along_walls(true)


func _check_along_walls(hollow: bool) -> void:
	var room: Node3D = await _add_walls([Rect2(-6, -6, 12, 12), Rect2(-20, 14, 40, 1),
			Rect2(14, -20, 1, 35)] as Array[Rect2], hollow)
	var player: Player = room.get_node("Player")
	var rig: CameraRig = room.get_node("CameraRig")
	var worst: float = 0.0
	var clipped: int = 0
	var surprise: float = 0.0
	var closest: float = CameraRig.DISTANCE
	# Around the block, then along the outer walls and into their corner.
	var around: Array[Vector3] = [Vector3(-7.6, 0, 0), Vector3(-7.6, 0, 7.6), Vector3(7.6, 0, 7.6), Vector3(7.6, 0, -7.6),
			Vector3(-7.6, 0, -7.6), Vector3(-7.6, 0, 0)]
	var inside: Array[Vector3] = [Vector3(-8, 0, 12.4), Vector3(12.4, 0, 12.4), Vector3(12.4, 0, -8)]
	var paths: Array[Array] = [around, inside]
	for path: Array[Vector3] in [around, inside] as Array[Array]:
		var back: Array[Vector3] = path.duplicate()
		back.reverse()
		paths.append(back)
	for stops: Array[Vector3] in paths:
		for gaze: float in [INF, 0.0, PI / 2.0] as Array[float]:
			for pitch: float in [0.0, 0.35] as Array[float]:
				player.intent.move = Vector2.ZERO
				player.look_pitch = pitch
				player.look_yaw = _yaw_to(stops[1] - stops[0]) if gaze == INF else gaze
				player.teleport(stops[0])
				await _ticks(1)
				var last: Vector3 = _camera_in_view(rig, player)
				for next: Vector3 in stops.slice(1) as Array[Vector3]:
					var wanted: float = _yaw_to(next - player.position) if gaze == INF else gaze
					for tick: int in 300:
						if player.position.distance_to(next) < 0.2:
							break
						# Runs to the corner whatever it looks at, turning at 6 rad/s.
						var turns: bool = absf(angle_difference(player.look_yaw, wanted)) > 0.01
						player.look_yaw = rotate_toward(player.look_yaw, wanted, 0.1)
						var way: Vector3 = (next - player.position).normalized().rotated(Vector3.UP, -player.look_yaw)
						player.intent.move = Vector2(way.x, -way.z)
						await _ticks(1)
						var now: Vector3 = _camera_in_view(rig, player)
						if not turns and tick < SURPRISE_TICKS:
							surprise = maxf(surprise, now.distance_to(last))
						elif not turns:
							worst = maxf(worst, now.distance_to(last))
						closest = minf(closest, rig.camera.position.z)
						last = now
						clipped += int(_is_clipping(rig))
					check(player.position.distance_to(next) < 0.4, "gets to %s, is at %s" % [next, player.position])
	check(worst <= CAMERA_STEP, "worst step: %.2f m, hollow %s" % [worst, hollow])
	check(surprise <= SURPRISE_STEP, "the worst, just after setting off another way: %.2f m, hollow %s" % [surprise, hollow])
	check(closest > 0.5, "never on the shoulder: %.2f m, hollow %s" % [closest, hollow])
	check_eq(clipped, 0, "never inside anything")
	room.free()


func test_turning_slowly_beside_obstacles_does_not_jerk_the_camera() -> void:
	var main: Node = await _add_main()
	var player: Player = main.get_node("World/Player")
	var rig: CameraRig = main.get_node("World/CameraRig")
	main.set_physics_process(false)
	_silence(main)
	var worst: float = 0.0
	var clipped: int = 0
	# The corners of the stairwell, a generator, and beside the old floodlight post.
	for place: Vector3 in [Vector3(-15.0, 0, -15.0), Vector3(-23.0, 0, -21.0), Vector3(13.5, 0, 19),
			Vector3(26.5, 0, 27.5)] as Array[Vector3]:
		for pitch: float in [0.0, 0.1, 0.35] as Array[float]:
			player.look_yaw = 0.0
			player.look_pitch = pitch
			player.teleport(place)
			await _ticks(1)
			var last: Vector3 = _camera_in_view(rig, player)
			var last_origin: Vector3 = _aim_in_view(player)
			for step: int in 360:
				player.look_yaw = -deg_to_rad(step)
				await _ticks(1)
				var now: Vector3 = _camera_in_view(rig, player)
				worst = maxf(worst, now.distance_to(last))
				last = now
				check(_aim_in_view(player).is_equal_approx(last_origin), "the crosshair line does not move")
				clipped += int(_is_clipping(rig))
	check(worst <= CAMERA_STEP, "worst step: %.2f m" % worst)
	check_eq(clipped, 0, "never inside anything")
	main.free()


## Turns at 10 rad/s with four frames per tick: the frames in between count too.
func test_fast_turns_do_not_clip_between_ticks() -> void:
	var main: Node = await _add_main()
	var player: Player = main.get_node("World/Player")
	var rig: CameraRig = main.get_node("World/CameraRig")
	var ticks_per_second: int = Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = 15
	var clipped: int = 0
	for place: Vector3 in [Vector3(-15.0, 0, -15.0), Vector3(13.5, 0, 19)] as Array[Vector3]:
		player.look_pitch = 0.35
		player.teleport(place)
		# At 60 frames and 15 ticks, this is as much per frame and per tick as at 240 and 60.
		for frame: int in 300:
			_mouse_motion(Vector2(10.0 / 240.0 / DesktopInput.RADIANS_PER_PIXEL, 0))
			await tree.process_frame
			clipped += int(_is_clipping(rig))
	check_eq(clipped, 0, "frames inside something")
	Engine.physics_ticks_per_second = ticks_per_second
	main.free()


func test_the_camera_position_is_still_interpolated() -> void:
	var main: Node = await _add_main()
	var rig: CameraRig = main.get_node("World/CameraRig")
	var player: Player = main.get_node("World/Player")
	_key(KEY_W, true)
	await _ticks(20)
	var ticks_per_second: int = Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = 20
	await _ticks(4)
	var moves: int = 0
	var last: float = rig.camera.get_global_transform_interpolated().origin.z
	for frame: int in 12:
		await tree.process_frame
		var now: float = rig.camera.get_global_transform_interpolated().origin.z
		if now < last - 0.05:
			moves += 1
		last = now
	check(moves >= 11, "the camera moves on every frame, not on every tick: %d of 12" % moves)
	check(player.velocity.length() > 5.0, "while running")
	Engine.physics_ticks_per_second = ticks_per_second
	_key(KEY_W, false)
	main.free()


## The menu swallows the touches, wherever they land.
func test_touches_on_the_menu_do_not_reach_the_game() -> void:
	var main: Node = await _add_main()
	var touch: TouchInput = _use_touch(main)
	main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _ticks(30)
	var menu: Menu = main.get_node("UI/PauseMenu")
	for at: Vector2 in [touch.launch_center, menu.buttons[0].get_global_rect().get_center()] as Array[Vector2]:
		check(tree.paused, "still paused")
		for pressed: bool in [true, false] as Array[bool]:
			var tap: InputEventScreenTouch = InputEventScreenTouch.new()
			tap.position = tree.root.get_final_transform() * at
			tap.pressed = pressed
			_send(tap)
			check(not touch.poll(TICK).launch, "nothing gets through")
	check(not tree.paused, "Continuar resumes")
	_finger(0, touch.launch_center, true)
	check(touch.poll(TICK).launch, "the next tap does launch")
	_finger(0, touch.launch_center, false)
	tree.paused = false
	main.free()


## The floor, the player and the camera, with walls of 6 m on these rectangles: boxes, or
## only their surface. As in the rooms, the player is kept 1.2 m away from them.
func _add_walls(walls: Array[Rect2], hollow: bool) -> Node3D:
	var room: Node3D = Node3D.new()
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = Level.LAYER_WORLD
	room.add_child(body)
	var limits: StaticBody3D = StaticBody3D.new()
	limits.collision_layer = Level.LAYER_BARRIER
	room.add_child(limits)
	var ground: CollisionShape3D = CollisionShape3D.new()
	ground.shape = WorldBoundaryShape3D.new()
	body.add_child(ground)
	for wall: Rect2 in walls:
		var place: Vector3 = Vector3(wall.get_center().x, 3.0, wall.get_center().y)
		var mesh: BoxMesh = BoxMesh.new()
		mesh.size = Vector3(wall.size.x, 6.0, wall.size.y)
		var box: BoxShape3D = BoxShape3D.new()
		box.size = mesh.size
		var collider: CollisionShape3D = CollisionShape3D.new()
		collider.shape = mesh.create_trimesh_shape() if hollow else box
		collider.position = place
		body.add_child(collider)
		var limit: BoxShape3D = BoxShape3D.new()
		limit.size = mesh.size + Vector3(2.4, 0, 2.4)
		var barrier: CollisionShape3D = CollisionShape3D.new()
		barrier.shape = limit
		barrier.position = place
		limits.add_child(barrier)
	var player: Player = Player.new()
	player.name = "Player"
	room.add_child(player)
	var rig: CameraRig = CameraRig.new()
	rig.name = "CameraRig"
	rig.target = player
	room.add_child(rig)
	tree.root.add_child(room)
	await _ticks(2)
	return room


func _yaw_to(way: Vector3) -> float:
	return atan2(-way.x, -way.z)


## With the loading screen already gone.
func _add_main() -> Node:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	for i: int in 60:
		if main.get("is_loaded"):
			break
		await tree.process_frame
	Arena.enter(main.get_node("World/GameSession") as GameSession)
	main.call("start_endless")
	return main


## Swaps the input source of the main scene for the one it uses on a phone.
func _use_touch(main: Node) -> TouchInput:
	(main.get("_input_source") as Node).free()
	var touch: TouchInput = TouchInput.new()
	main.get_node("World").add_child(touch)
	touch.set_area(Vector2(1280, 720), Rect2(0, 0, 1280, 720))
	main.set("_input_source", touch)
	return touch


## Pitch and yaw of the camera as rendered.
func _shown_angles(rig: CameraRig) -> Vector3:
	return rig.camera.get_global_transform_interpolated().basis.get_euler()


## The game would shoot the player or push pieces around during the test. What only is
## seen, except the camera, is left out too: it takes most of the time.
func _silence(main: Node) -> void:
	for path: String in ["World/GameSession", "World/DebrisSpawner", "World/Vortex", "World/Vfx"] as Array[String]:
		main.get_node(path).process_mode = Node.PROCESS_MODE_DISABLED
	(main.get_node("World/Player").get("_body") as Node).process_mode = Node.PROCESS_MODE_DISABLED


## From the player to the camera, as rendered.
func _camera_offset(rig: CameraRig, player: Player) -> Vector3:
	return rig.camera.get_global_transform_interpolated().origin \
			- player.get_global_transform_interpolated().origin


## The same, seen from the player's point of view, so that turning does not count.
func _camera_in_view(rig: CameraRig, player: Player) -> Vector3:
	return _camera_offset(rig, player) * Basis(Vector3.UP, player.look_yaw)


func _aim_in_view(player: Player) -> Vector3:
	return (CameraRig.aim_origin(player) - player.global_position) * Basis(Vector3.UP, player.look_yaw)


## True if the rendered camera is inside a solid, or beyond one as seen from the
## shoulder. The radius covers the corners of the near plane at 2.24:1.
func _is_clipping(rig: CameraRig) -> bool:
	var at: Vector3 = rig.camera.get_global_transform_interpolated().origin
	var probe: SphereShape3D = SphereShape3D.new()
	probe.radius = 0.25
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = probe
	query.transform.origin = at
	query.collision_mask = Level.LAYER_WORLD
	var space: PhysicsDirectSpaceState3D = rig.get_world_3d().direct_space_state
	var sight: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			(rig.camera.get_parent() as Node3D).global_position, at, Level.LAYER_WORLD)
	return not space.intersect_shape(query, 1).is_empty() or not space.intersect_ray(sight).is_empty()


func _on_screen(camera: Camera3D, point: Vector3) -> Vector2:
	return camera.unproject_position(point)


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
	_send(_key_event(keycode, pressed))


func _key_event(keycode: Key, pressed: bool) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = keycode
	event.keycode = keycode
	event.pressed = pressed
	return event


func _mouse_button(button: MouseButton, pressed: bool, at: Vector2 = Vector2.ZERO) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = button
	event.pressed = pressed
	_send(event)


func _mouse_motion(relative: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.screen_relative = relative
	tree.root.push_input(event)


func _stick(axis: JoyAxis, value: float) -> void:
	_send(_stick_event(axis, value))


func _stick_event(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var event: InputEventJoypadMotion = InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	return event


func _finger(index: int, position: Vector2, pressed: bool) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	tree.root.push_input(event, true)


func _finger_drag(index: int, position: Vector2, relative: Vector2) -> void:
	var event: InputEventScreenDrag = InputEventScreenDrag.new()
	event.index = index
	event.position = position
	event.relative = relative
	tree.root.push_input(event, true)


func _send(event: InputEvent) -> void:
	# Each parsed event must be a new object.
	Input.parse_input_event(event.duplicate())
	Input.flush_buffered_events()

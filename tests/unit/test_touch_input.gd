extends TestCase
## Drives TouchInput through the viewport, as real fingers do.

const LEFT: Vector2 = Vector2(200, 500)
const RIGHT: Vector2 = Vector2(800, 200)
const TICK: float = 1.0 / 60.0


func test_joystick_moves_and_centres_on_release() -> void:
	var touch: TouchInput = _add()
	_press(0, LEFT)
	check_eq(touch.poll(TICK).move, Vector2.ZERO, "no movement until the finger drags")
	_drag(0, LEFT, LEFT + Vector2(0, -500))
	var move: Vector2 = touch.poll(TICK).move
	check_near(move.y, 1.0, 0.001, "dragging up is full speed forward")
	check_near(move.x, 0.0)
	_release(0, LEFT)
	check_eq(touch.poll(TICK).move, Vector2.ZERO, "released")
	touch.free()


func test_two_fingers_do_not_interfere() -> void:
	var touch: TouchInput = _add()
	_press(3, LEFT)
	_press(7, RIGHT)
	_drag(3, LEFT, LEFT + Vector2(300, 0))
	_drag(7, RIGHT, RIGHT + Vector2(20, 0))
	var intent: PlayerIntent = touch.poll(TICK)
	check_near(intent.move.x, 1.0, 0.001, "finger 3 moves")
	check_near(intent.look.x, 20.0 * TouchInput.LOOK_RADIANS_PER_PIXEL, 0.0001, "finger 7 looks")
	_release(7, RIGHT)
	check_near(touch.poll(TICK).move.x, 1.0, 0.001, "releasing 7 leaves 3 alone")
	_press(8, LEFT + Vector2(50, 0))
	_release(8, LEFT)
	check_near(touch.poll(TICK).move.x, 1.0, 0.001, "a second left finger does not steal the joystick")
	touch.free()


func test_look_adds_up_and_is_consumed_once() -> void:
	var touch: TouchInput = _add()
	_press(0, RIGHT)
	for i: int in 4:
		_drag(0, RIGHT, RIGHT, Vector2(5, -3))
	var look: Vector2 = touch.poll(TICK).look
	check_near(look.x, 20.0 * TouchInput.LOOK_RADIANS_PER_PIXEL, 0.0001)
	check_near(look.y, 12.0 * TouchInput.LOOK_RADIANS_PER_PIXEL, 0.0001, "dragging up looks up")
	check_eq(touch.poll(TICK).look, Vector2.ZERO, "already consumed")
	touch.free()


func test_buttons() -> void:
	var touch: TouchInput = _add()
	_press(0, touch.absorb_center)
	_press(1, touch.launch_center)
	var intent: PlayerIntent = touch.poll(TICK)
	check(intent.absorb and intent.launch, "both buttons held at once")
	_release(0, touch.absorb_center)
	intent = touch.poll(TICK)
	check(not intent.absorb and intent.launch, "only launch is still held")
	_drag(1, touch.launch_center, touch.launch_center + Vector2(60, 0))
	intent = touch.poll(TICK)
	check(intent.launch and intent.look.x > 0.0, "the thumb on a button can also aim")
	touch.free()


func test_tap_shorter_than_a_tick_is_not_lost() -> void:
	var touch: TouchInput = _add()
	_press(0, touch.launch_center)
	_release(0, touch.launch_center)
	check(touch.poll(TICK).launch, "the tap counts for one tick")
	check(not touch.poll(TICK).launch, "and only one")
	touch.free()


func test_reset_leaves_nothing_pressed() -> void:
	var touch: TouchInput = _add()
	_press(0, LEFT)
	_drag(0, LEFT, LEFT + Vector2(300, 0))
	_press(1, touch.absorb_center)
	_press(2, touch.launch_center)
	_press(3, RIGHT)
	_drag(3, RIGHT, RIGHT + Vector2(40, 40))
	touch.reset()
	_check_idle(touch.poll(TICK), "after reset")
	_drag(0, LEFT, LEFT + Vector2(300, 0))
	_drag(3, RIGHT, RIGHT + Vector2(40, 40))
	_check_idle(touch.poll(TICK), "fingers from before the reset are ignored")
	touch.free()


func test_unknown_finger_is_ignored() -> void:
	var touch: TouchInput = _add()
	_release(9, LEFT)
	_drag(9, RIGHT, RIGHT + Vector2(50, 0))
	_check_idle(touch.poll(TICK), "unknown finger")
	touch.free()


func test_buttons_fit_in_the_safe_area() -> void:
	var touch: TouchInput = _add()
	# A long phone with a 100 px notch on each side and a gesture bar.
	var canvas: Vector2 = Vector2(1600, 720)
	var safe: Rect2 = TouchControls.to_canvas(
			Rect2i(100, 0, 2600, 1200), Rect2i(0, 0, 2800, 1260), canvas)
	check_near(safe.position.x, 100.0 * 1600.0 / 2800.0, 0.01)
	check_near(safe.end.y, 1200.0 * 720.0 / 1260.0, 0.01)
	touch.set_area(canvas, safe)
	var circles: Dictionary[Vector2, float] = {
		touch.absorb_center: TouchInput.ABSORB_RADIUS,
		touch.launch_center: TouchInput.LAUNCH_RADIUS,
	}
	for center: Vector2 in circles:
		var radius: float = circles[center]
		check(radius * 2.0 >= 120.0, "at least 120 px")
		check(safe.encloses(Rect2(center, Vector2.ZERO).grow(radius)), "inside the safe area")
	check(touch.absorb_center.distance_to(touch.launch_center)
			> TouchInput.ABSORB_RADIUS + TouchInput.LAUNCH_RADIUS, "they do not overlap")
	touch.free()


func test_unusable_safe_area_falls_back_to_the_whole_screen() -> void:
	var canvas: Vector2 = Vector2(1280, 720)
	check_eq(TouchControls.to_canvas(Rect2i(), Rect2i(0, 0, 1280, 720), canvas),
			Rect2(Vector2.ZERO, canvas), "empty safe area")
	check_eq(TouchControls.to_canvas(Rect2i(0, 0, 9, 9), Rect2i(), canvas),
			Rect2(Vector2.ZERO, canvas), "empty window")


func _check_idle(intent: PlayerIntent, msg: String) -> void:
	check_eq(intent.move, Vector2.ZERO, msg + ": move")
	check_eq(intent.look, Vector2.ZERO, msg + ": look")
	check(not intent.absorb and not intent.launch, msg + ": buttons")


func _add() -> TouchInput:
	var touch: TouchInput = TouchInput.new()
	tree.root.add_child(touch)
	touch.set_area(Vector2(1280, 720), Rect2(0, 0, 1280, 720))
	return touch


func _press(index: int, position: Vector2, pressed: bool = true) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	tree.root.push_input(event, true)


func _release(index: int, position: Vector2) -> void:
	_press(index, position, false)


func _drag(index: int, from: Vector2, to: Vector2, relative: Vector2 = to - from) -> void:
	var event: InputEventScreenDrag = InputEventScreenDrag.new()
	event.index = index
	event.position = to
	event.relative = relative
	tree.root.push_input(event, true)

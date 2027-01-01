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


## With the settings as they come, to the pixel. The rest of the tests here, which are those
## of 0.2.0, never touch a setting either.
func test_by_default_it_is_as_in_0_2_0() -> void:
	var plain: TouchInput = _add()
	var touch: TouchInput = _add()
	touch.configure(SettingsData.new())
	for one: TouchInput in [plain, touch] as Array[TouchInput]:
		check_eq(one.absorb_center, Vector2(1170, 610), "ABSORBER")
		check_eq(one.launch_center, Vector2(1045, 485), "LANZAR")
		check_eq(Vector2(one.absorb_radius, one.launch_radius), Vector2(82, 68), "their size")
	plain.free()
	touch.assist = Assist.new()
	touch.configure(SettingsData.new())
	_press(0, Vector2(639, 700))
	_drag(0, Vector2(639, 700), Vector2(639, 700) + Vector2(95, 0) * 0.5)
	_press(1, Vector2(640, 100))
	_drag(1, Vector2(640, 100), Vector2(660, 90))
	var intent: PlayerIntent = touch.poll(TICK)
	check_near(intent.move.x, 0.5, 0.0001, "the left half moves")
	check(intent.look.is_equal_approx(Vector2(0.08, 0.04)), "the right half looks: %s" % intent.look)
	check(not intent.absorb and not intent.launch, "nothing by itself")
	_release(0, LEFT)
	_release(1, RIGHT)
	check(not touch.poll(TICK).launch, "a tap is not a launch")
	touch.free()


func test_the_buttons_change_size_inside_the_safe_area() -> void:
	var touch: TouchInput = _add()
	var data: SettingsData = SettingsData.new()
	var canvas: Vector2 = Vector2(1280, 720)
	for inset: float in [0.0, 90.0, 140.0] as Array[float]:
		var safe: Rect2 = Rect2(inset, 20, canvas.x - inset * 2.0, 670)
		for is_swapped: bool in [false, true] as Array[bool]:
			data.swap_sides = is_swapped
			for size: float in [0.8, 0.9, 1.0, 1.1, 1.2, 1.3, 1.4, 1.5] as Array[float]:
				data.button_scale = size
				touch.configure(data)
				touch.set_area(canvas, safe)
				var note: String = "%s, inset %s, swapped %s" % [size, inset, is_swapped]
				check_near(touch.absorb_radius, 82.0 * size, 0.01, note)
				check_near(touch.launch_radius, 68.0 * size, 0.01, note)
				for is_absorb: bool in [true, false] as Array[bool]:
					var center: Vector2 = touch.absorb_center if is_absorb else touch.launch_center
					var radius: float = touch.absorb_radius if is_absorb else touch.launch_radius
					check(safe.encloses(Rect2(center, Vector2.ZERO).grow(radius)), "inside: " + note)
					check(center.distance_to(canvas / 2.0) - radius >= Hud.HURT_RADIUS + Hud.HURT_WIDTH + Hud.ARROW_REACH,
							"clear of the crosshair and its arrows: " + note)
					# Under the pause, on whichever side it is.
					check(center.y - radius > safe.position.y + Hud.MARGIN + NeonTheme.TOUCH_SIZE, "clear of the pause: " + note)
				check(touch.absorb_center.distance_to(touch.launch_center) > touch.absorb_radius + touch.launch_radius + 5.0,
						"apart: " + note)
				check_eq(touch.absorb_center.x < canvas.x / 2.0, is_swapped, "its side: " + note)
				_press(0, touch.absorb_center + Vector2(0, touch.absorb_radius))
				_press(1, touch.launch_center - Vector2(0, touch.launch_radius))
				var intent: PlayerIntent = touch.poll(TICK)
				check(intent.absorb and intent.launch, "to their very edge: " + note)
				touch.reset()
	touch.free()


func test_swapped_sides() -> void:
	var touch: TouchInput = _add()
	var data: SettingsData = SettingsData.new()
	data.swap_sides = true
	touch.configure(data)
	_press(0, RIGHT)
	_drag(0, RIGHT, RIGHT + Vector2(0, -95))
	_press(1, Vector2(500, 200))
	_drag(1, Vector2(500, 200), Vector2(520, 200))
	var intent: PlayerIntent = touch.poll(TICK)
	check_near(intent.move.y, 1.0, 0.001, "the right half moves")
	check_near(intent.look.x, 0.08, 0.0001, "the left half looks")
	touch.free()


# ---- With one hand

func test_one_finger_moves_from_anywhere() -> void:
	for hands: int in [SettingsData.Hands.LEFT, SettingsData.Hands.RIGHT] as Array[int]:
		var touch: TouchInput = _add_one_handed(hands)
		for at: Vector2 in [LEFT, RIGHT, Vector2(1170, 610), Vector2(1045, 485), Vector2(30, 30)] as Array[Vector2]:
			_press(0, at)
			_check_idle(touch.poll(TICK), "only touching")
			_drag(0, at, at + Vector2(60, 0))
			check_near(touch.poll(TICK).move.x, 60.0 / 95.0, 0.001, "from %s" % at)
			_drag(0, at, at + Vector2(300, 0))
			check_near(touch.poll(TICK).move.x, 1.0, 0.001, "running")
			# The center came along, so turning back is quick.
			_drag(0, at, at + Vector2(300 - 190, 0))
			check_near(touch.poll(TICK).move.x, -1.0, 0.001, "back")
			_wait(touch, 0.5)
			_release(0, at)
			_check_idle(touch.poll(TICK), "lifted")
		touch.free()


func test_a_short_tap_anywhere_launches_once() -> void:
	var touch: TouchInput = _add_one_handed()
	for at: Vector2 in [LEFT, RIGHT, Vector2(1170, 610)] as Array[Vector2]:
		_press(0, at)
		check(not touch.poll(TICK).launch, "it may still be a drag")
		_release(0, at)
		check(touch.poll(TICK).launch, "lifted: a tap")
		check(not touch.poll(TICK).launch, "only one")
	# All of it between two ticks.
	_press(0, LEFT)
	_release(0, LEFT)
	check(touch.poll(TICK).launch, "however short")
	touch.free()


func test_a_shaky_or_slow_finger_still_taps() -> void:
	var touch: TouchInput = _add_one_handed()
	# Up to 39 units away, back and forth, for more than half a second.
	_press(0, LEFT)
	for i: int in 34:
		_drag(0, LEFT, LEFT + Vector2.from_angle(i * 2.0) * 39.0)
		check_eq(touch.poll(TICK).move, Vector2.ZERO, "it does not walk")
	_release(0, LEFT + Vector2(20, 20))
	check(touch.poll(TICK).launch, "a hand that trembles")
	_press(0, LEFT)
	_wait(touch, 0.65)
	_release(0, LEFT)
	check(touch.poll(TICK).launch, "a slow finger")
	_press(0, LEFT)
	_drag(0, LEFT, LEFT + Vector2(75, 0))
	_wait(touch, 0.1)
	_release(0, LEFT + Vector2(75, 0))
	check(touch.poll(TICK).launch, "one that slips")
	# And what is not a tap.
	_press(0, LEFT)
	_wait(touch, 0.9)
	_release(0, LEFT)
	check(not touch.poll(TICK).launch, "resting")
	_press(0, LEFT)
	_drag(0, LEFT, LEFT + Vector2(75, 0))
	_wait(touch, 0.4)
	_drag(0, LEFT, LEFT)
	_release(0, LEFT)
	check(not touch.poll(TICK).launch, "a walk that ends where it began")
	touch.free()


func test_after_resting_a_small_push_walks_slowly() -> void:
	var touch: TouchInput = _add_one_handed()
	_press(0, LEFT)
	_wait(touch, 0.8)
	_drag(0, LEFT, LEFT + Vector2(0, -15))
	check_eq(touch.poll(TICK).move, Vector2.ZERO, "a tremor is not a push")
	_drag(0, LEFT, LEFT + Vector2(0, -25))
	check_near(touch.poll(TICK).move.y, 25.0 / 95.0, 0.001)
	touch.free()


func test_a_palm_breaks_nothing() -> void:
	# After the finger.
	var touch: TouchInput = _add_one_handed()
	_press(0, LEFT)
	_drag(0, LEFT, LEFT + Vector2(95, 0))
	_press(1, RIGHT)
	_drag(1, RIGHT, RIGHT + Vector2(0, 50))
	check_near(touch.poll(TICK).move.x, 1.0, 0.001, "the finger goes on")
	_wait(touch, 0.8)
	_release(1, RIGHT + Vector2(0, 50))
	var intent: PlayerIntent = touch.poll(TICK)
	check(intent.move.x > 0.99 and not intent.launch, "and when the palm leaves")
	touch.reset()
	# Before it, resting for good.
	_press(4, RIGHT)
	_drag(4, RIGHT, RIGHT + Vector2(0, 5))
	_wait(touch, 1.0)
	_press(0, LEFT)
	_drag(0, LEFT, LEFT + Vector2(95, 0))
	check_near(touch.poll(TICK).move.x, 1.0, 0.001, "under a palm")
	_wait(touch, 0.3)
	_release(0, LEFT)
	check_eq(touch.poll(TICK).move, Vector2.ZERO, "stops")
	_press(0, LEFT)
	_release(0, LEFT)
	check(touch.poll(TICK).launch, "it taps too")
	# A palm that has slid holds the joystick: the finger takes it.
	_drag(4, RIGHT, RIGHT + Vector2(0, 60))
	_press(0, LEFT)
	_drag(0, LEFT, LEFT + Vector2(95, 0))
	check(touch.poll(TICK).move.x > 0.99, "the finger wins")
	# What Android itself takes for a palm.
	touch.reset()
	_press(2, LEFT)
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = 2
	event.position = LEFT
	event.canceled = true
	tree.root.push_input(event, true)
	check(not touch.poll(TICK).launch, "canceled")
	touch.free()


## Its release was lost, or it is a palm: it does not come back by itself.
func test_an_older_finger_does_not_take_over() -> void:
	var touch: TouchInput = _add_one_handed()
	_press(0, LEFT)
	_drag(0, LEFT, LEFT + Vector2(95, 0))
	_wait(touch, 1.0)
	_press(1, RIGHT)
	_drag(1, RIGHT, RIGHT + Vector2(-95, 0))
	check_near(touch.poll(TICK).move.x, -1.0, 0.001, "the new one")
	_drag(0, LEFT, LEFT + Vector2(99, 0))
	check_near(touch.poll(TICK).move.x, -1.0, 0.001, "it is not taken back")
	_release(1, RIGHT + Vector2(-95, 0))
	check_eq(touch.poll(TICK).move, Vector2.ZERO, "lifted: nobody")
	_drag(0, LEFT, LEFT + Vector2(125, 0))
	check_eq(touch.poll(TICK).move, Vector2.ZERO, "nor for a tremor")
	# Unless it was a finger after all, and it moves: from where it is.
	_drag(0, LEFT, LEFT + Vector2(99, 60))
	var move: Vector2 = touch.poll(TICK).move
	check(move.y < -0.5 and absf(move.x) < 0.1, "again: %s" % move)
	_release(0, LEFT)
	check(not touch.poll(TICK).launch, "and it was no tap")
	touch.free()


func test_a_new_finger_wins_over_a_palm_that_slides() -> void:
	var touch: TouchInput = _add_one_handed()
	_press(4, RIGHT)
	_wait(touch, 1.0)
	_drag(4, RIGHT, RIGHT + Vector2(0, 30))
	_press(0, LEFT)
	_drag(0, LEFT, LEFT + Vector2(45, 0))
	check_near(touch.poll(TICK).move.x, 45.0 / 95.0, 0.001, "as soon as it drags")
	touch.free()


func test_slow_motion_does_not_make_a_finger_slower() -> void:
	var touch: TouchInput = _add_one_handed()
	Engine.time_scale = 0.25
	_press(0, LEFT)
	_wait(touch, 0.2)
	Engine.time_scale = 1.0
	_release(0, LEFT)
	check(not touch.poll(TICK).launch, "0.8 s are a rest")
	touch.free()


func test_changing_hands_leaves_nothing_held() -> void:
	var touch: TouchInput = _add()
	var one: SettingsData = SettingsData.new()
	one.hands = SettingsData.Hands.LEFT
	_press(0, LEFT)
	_drag(0, LEFT, LEFT + Vector2(95, 0))
	_press(1, touch.absorb_center)
	for data: SettingsData in [one, SettingsData.new()] as Array[SettingsData]:
		touch.configure(data)
		touch.reset()
		_check_idle(touch.poll(TICK), "at once")
		_drag(0, LEFT, LEFT + Vector2(95, 0))
		_release(0, LEFT)
		_release(1, touch.absorb_center)
		_check_idle(touch.poll(TICK), "the fingers from before are nobody")
		_press(0, LEFT)
		_drag(0, LEFT, LEFT + Vector2(95, 0))
		check(touch.is_held(TouchInput.Role.MOVE) and touch.poll(TICK).move.x > 0.99, "a new one works")
	touch.free()


func _add_one_handed(hands: int = SettingsData.Hands.LEFT) -> TouchInput:
	var touch: TouchInput = _add()
	var data: SettingsData = SettingsData.new()
	data.hands = hands
	touch.configure(data)
	return touch


func _wait(touch: TouchInput, seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		touch.poll(TICK)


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

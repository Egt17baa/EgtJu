extends TestCase


func test_it_never_goes_far_from_what_was_asked_for() -> void:
	for wanted: int in [10, 30, 60, 120] as Array[int]:
		for refresh: int in range(50, 361):
			var rate: float = FramePace.even(wanted, refresh)
			check(rate <= wanted * FramePace.EVEN + 0.001 and rate <= refresh and rate >= minf(wanted / 1.75, refresh),
					"%d at %d Hz: %.1f" % [wanted, refresh, rate])
			check_near(fposmod(refresh / rate + 0.5, 1.0), 0.5, 0.001, "each frame stays for as long as the others")


func test_the_limit_of_each_screen() -> void:
	check_eq(FramePace.limit(60, 60.0), 63, "the screen sets the pace")
	check_eq(FramePace.limit(60, 59.0), 62, "what Windows says of one of 59.94")
	check_eq(FramePace.limit(60, 75.0), 79)
	check_eq(FramePace.limit(60, 120.0), 60)
	check_eq(FramePace.limit(60, 144.0), 72, "one in two, all of them for as long")
	check_eq(FramePace.limit(60, 165.0), 55, "one in three")
	check_eq(FramePace.limit(30, 60.0), 30)
	check_eq(FramePace.limit(120, 60.0), 63, "it cannot show more")
	check_eq(FramePace.limit(0, 144.0), 0, "without a limit")
	check_eq(FramePace.limit(60, -1.0), 60, "nobody knows")
	check_eq(FramePace.limit(FramePace.AWAY, 60.0), 10)


func test_what_it_should_hold() -> void:
	check_near(FramePace.goal(60, 60.0), 60.0)
	check_near(FramePace.goal(30, 60.0), 30.0)
	check_near(FramePace.goal(120, 60.0), 60.0)
	check_near(FramePace.goal(0, 144.0), 60.0, 0.001, "no limit is not a wish for 144")
	check_near(FramePace.goal(0, 50.0), 50.0)
	check_near(FramePace.goal(0, -1.0), 60.0)
	check_near(FramePace.goal(120, 120.0), 60.0, 0.001, "the picture is not made worse for 120")
	check_near(FramePace.goal(120, -1.0), 60.0)


func test_the_limit_of_a_phone() -> void:
	for rate: float in [60.0, 59.94, 60.1, 90.0, 120.0]:
		check_eq(FramePace.phone_limit(30, rate), 30)
	check_eq(FramePace.phone_limit(60, 120.0), 60, "half of what it shows")
	check_eq(FramePace.phone_limit(60, 60.0), 63, "the screen sets the pace")
	check_eq(FramePace.phone_limit(60, 60.1), 64)
	check_eq(FramePace.phone_limit(120, 120.0), 126)
	check_eq(FramePace.phone_limit(120, 60.0), 63, "no more than it shows")
	check_eq(FramePace.phone_limit(60, -1.0), 60, "unknown")


func test_what_a_phone_should_hold() -> void:
	check_near(FramePace.phone_goal(60, 120.0), 60.0)
	check_near(FramePace.phone_goal(30, 120.0), 30.0)
	check_near(FramePace.phone_goal(60, 60.0), 60.0)
	check_near(FramePace.phone_goal(60, 144.0), 60.0, 0.001, "never more than its limit, or it would always be late")
	check_near(FramePace.phone_goal(60, -1.0), 60.0)
	check_near(FramePace.phone_goal(120, 60.0), 60.0, 0.001, "the screen has not changed yet")
	var fast: float = FramePace.phone_goal(120, 120.0)
	check(fast < 110.0 and fast / AutoResolution.LATE > SteadyRate.LEAST, "it tries before it gives up: %.0f" % fast)


## The engine does no more than 8 ticks in a frame: with fewer frames, time would be lost.
func test_nobody_looking_loses_no_time() -> void:
	var ticks: int = ProjectSettings.get_setting("physics/common/physics_ticks_per_second")
	for refresh: float in [50.0, 59.0, 60.0, 75.0, 90.0, 144.0, 165.0, 240.0] as Array[float]:
		check(ticks / FramePace.even(FramePace.AWAY, refresh) < Engine.max_physics_steps_per_frame - 1, "%.0f Hz" % refresh)

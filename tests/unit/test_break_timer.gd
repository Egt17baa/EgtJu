extends TestCase


func test_it_counts_only_what_is_played() -> void:
	var timer: BreakTimer = BreakTimer.new()
	timer.play(14.0 * 60.0)
	timer.rest(200.0)
	check(not timer.is_due(15), "not yet")
	timer.play(60.0)
	check(timer.is_due(15) and not timer.is_due(30), "a short pause neither counts nor starts it again")
	check(not timer.is_due(0), "never")
	timer.told()
	check(not timer.is_due(15), "once")
	timer.play(15.0 * 60.0)
	check(timer.is_due(15), "and again after as long")


func test_a_rest_starts_it_again() -> void:
	var timer: BreakTimer = BreakTimer.new()
	timer.play(1000.0)
	for i: int in 299:
		timer.rest(1.0)
	timer.play(0.1)
	timer.rest(200.0)
	check_near(timer.played, 1000.1, 0.001, "two short ones are not a long one")
	timer.rest(100.0)
	check_eq(timer.played, 0.0, "five minutes")

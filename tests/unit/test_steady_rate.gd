extends TestCase
## A phone that is asked for 120 frames a second, and what it does if it cannot.

var _steady: SteadyRate = SteadyRate.new()
## Real seconds until it gave up, or INF.
var _gave_up: float = INF
var _clock: float = 0.0


func test_one_that_holds_it_keeps_it() -> void:
	_play(600.0, 118.0)
	check_eq(_gave_up, INF)
	_play(600.0, 93.0)
	check_eq(_gave_up, INF, "nearly is enough")


func test_half_a_minute_without_reaching_it() -> void:
	_play(28.0, 62.0)
	check_eq(_gave_up, INF, "not yet")
	_play(4.0, 62.0)
	check(_gave_up > 28.0 and _gave_up <= 32.0, "%.1f s" % _gave_up)
	check(_steady.has_given_up, "it has given up")
	_gave_up = INF
	_play(100.0, 62.0)
	check_eq(_gave_up, INF, "it says it once")
	check(_steady.has_given_up, "and it does not go back by itself")
	_play(100.0, 119.0)
	check(_steady.has_given_up, "nor when it could")
	_steady.start()
	check(not _steady.has_given_up, "only if they ask for it again")
	_play(60.0, 119.0)
	check_eq(_gave_up, INF)


## A fight of a few seconds does not take it away, and one half of the time does.
func test_a_hard_moment_is_forgiven() -> void:
	for i: int in 40:
		_play(10.0, 70.0)
		_play(15.0, 119.0)
	check_eq(_gave_up, INF, "less than half of the time")
	for i: int in 40:
		_play(10.0, 70.0)
		_play(5.0, 119.0)
	check(_gave_up < INF, "most of it")


func test_loading_and_pauses_do_not_count() -> void:
	for i: int in 300:
		check(not _steady.add(0.3), "a hitch")
		_play(0.5, 119.0)
	check_eq(_gave_up, INF)
	_play(20.0, 60.0)
	_steady.forget()
	_play(15.0, 60.0)
	check(_gave_up < INF, "what it already knew stays after a pause")


func _play(seconds: float, rate: float) -> void:
	var end: float = _clock + seconds
	while _clock < end:
		_clock += 1.0 / rate
		if _steady.add(1.0 / rate):
			_gave_up = _clock

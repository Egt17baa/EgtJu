extends TestCase

const GOAL: float = 1.0 / 60.0

var _auto: AutoResolution = AutoResolution.new()
## Of the simulated computer, in seconds: what does not depend on the size, and what a whole one adds.
var _fixed: float = 0.004
var _pixels: float = 0.008
## Every size that there has been, and the time of each change.
var _sizes: Array[float] = []
var _times: Array[float] = []
var _clock: float = 0.0


func test_it_stays_whole_when_there_is_time() -> void:
	_auto.start(1.0)
	_play(300.0)
	check_eq(_sizes.size(), 0, "nothing to do")


func test_it_goes_down_slowly_until_it_is_on_time() -> void:
	_auto.start(1.0)
	_pixels = 0.02
	_play(20.0)
	check(_auto.scale < 0.85 and _auto.scale > 0.7, "as much as needed: %.2f" % _auto.scale)
	check(_frame() < GOAL * AutoResolution.LATE, "on time")
	for i: int in _sizes.size():
		check_near((1.0 if i == 0 else _sizes[i - 1]) - _sizes[i], AutoResolution.STEP, 0.001, "small steps")
		check(_times[i] - (0.0 if i == 0 else _times[i - 1]) > 1.9, "and slow")


func test_it_has_a_floor_and_a_ceiling() -> void:
	for most: float in [0.7, 0.85, 1.0] as Array[float]:
		_auto.start(most)
		_pixels = 0.09
		_play(60.0)
		check_eq(_auto.scale, AutoResolution.LEAST, "no smaller")
		_pixels = 0.001
		_play(400.0)
		check_eq(_auto.scale, most, "back to the whole one, and no larger")


func test_it_does_not_come_and_go() -> void:
	_auto.start(1.0)
	_pixels = 0.02
	_play(600.0)
	check(_sizes.size() < 24, "%d changes in ten minutes" % _sizes.size())
	var last: Array[float] = _times.filter(func(at: float) -> bool: return at > 300.0)
	check(last.size() <= 4, "and fewer and fewer: %d" % last.size())


func test_loading_does_not_count() -> void:
	_auto.start(1.0)
	for i: int in 200:
		check(not _auto.add(0.3, GOAL), "a hitch")
		for frame: int in 30:
			_auto.add(GOAL, GOAL)
	check_eq(_auto.scale, 1.0)
	# One slow second alone.
	for i: int in 20:
		for frame: int in 40:
			_auto.add(GOAL * 1.6, GOAL)
		for frame: int in 180:
			_auto.add(GOAL, GOAL)
	check_eq(_auto.scale, 1.0)


## With a slow processor, a smaller picture only looks worse.
func test_it_gives_up_when_the_size_is_not_to_blame() -> void:
	for most: float in [0.7, 0.85, 1.0] as Array[float]:
		_auto.start(most)
		_fixed = 0.025
		_pixels = 0.0005
		_play(20.0)
		check_eq(_auto.scale, most, "back to the whole one")
		var changes: int = _sizes.size()
		_play(90.0)
		check_eq(_sizes.size(), changes, "and it stays there")


func test_a_new_quality_begins_again() -> void:
	_auto.start(1.0)
	_pixels = 0.09
	_play(60.0)
	_auto.start(0.85)
	check_eq(_auto.scale, 0.85)
	check_eq(_auto.most, 0.85)


func _frame() -> float:
	return maxf(GOAL, _fixed + _pixels * _auto.scale * _auto.scale)


func _play(seconds: float) -> void:
	var end: float = _clock + seconds
	while _clock < end:
		var frame: float = _frame()
		_clock += frame
		if _auto.add(frame, GOAL):
			_sizes.append(_auto.scale)
			_times.append(_clock)

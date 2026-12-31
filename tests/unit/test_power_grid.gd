extends TestCase
## The generators: one in each place, fed with scrap.

const FULL: float = PowerGrid.FULL
const RUN: float = PowerGrid.RUN_SECONDS

var _heard: Array[String] = []


func test_it_runs_once_full_and_then_is_empty_again() -> void:
	var grid: PowerGrid = _grid()
	check_eq(grid.charge(&"reactor"), 0.0)
	check_near(grid.feed(&"reactor", FULL / 4.0), FULL / 4.0)
	check_near(grid.charge(&"reactor"), 0.25)
	check(not grid.is_running(&"reactor"), "not yet")
	grid.advance(&"reactor", 1000.0)
	check_near(grid.charge(&"reactor"), 0.25, 0.001, "it does not go down while it is filled")
	check_near(grid.feed(&"reactor", FULL), FULL * 0.75, 0.001, "only what it needed")
	check(grid.is_running(&"reactor"), "full")
	check_eq(grid.charge(&"reactor"), 1.0)
	check_eq(_heard, ["started reactor"] as Array[String])
	grid.advance(&"reactor", RUN / 3.0)
	check_near(grid.charge(&"reactor"), 2.0 / 3.0, 0.001, "what is left")
	grid.advance(&"reactor", RUN)
	check(not grid.is_running(&"reactor"), "over")
	check_eq(grid.charge(&"reactor"), 0.0)
	check_eq(_heard, ["started reactor", "stopped reactor"] as Array[String])
	grid.advance(&"reactor", RUN)
	check_eq(_heard.size(), 2, "only once")


func test_many_small_pieces_and_steps_add_up() -> void:
	for mass: float in [0.1, 0.3, 1.0, 7.0] as Array[float]:
		var grid: PowerGrid = _grid()
		var pieces: int = 0
		while not grid.is_running(&"plaza") and pieces < 5000:
			check(grid.feed(&"plaza", mass) > 0.0, "taken")
			pieces += 1
		check_eq(pieces, ceili(FULL / mass - 0.0001), "of %s" % mass)
		for tick: int in roundi(RUN * 60.0) - 1:
			grid.advance(&"plaza", 1.0 / 60.0)
		check(grid.is_running(&"plaza"), "until the last moment")
		grid.advance(&"plaza", 1.0 / 60.0)
		check(not grid.is_running(&"plaza"), "and not one more")


func test_fed_while_it_runs_it_lasts_longer_up_to_the_most() -> void:
	var grid: PowerGrid = _running([&"hangar"])
	check_eq(grid.feed(&"hangar", 10.0), 0.0, "there is no room")
	grid.advance(&"hangar", RUN / 2.0)
	check_near(grid.feed(&"hangar", FULL / 4.0), FULL / 4.0)
	check_near(grid.charge(&"hangar"), 0.75)
	check_near(grid.feed(&"hangar", FULL), FULL / 4.0, 0.001, "up to the most")
	check_eq(grid.charge(&"hangar"), 1.0)
	check_eq(_heard, ["started hangar"] as Array[String], "it never stopped")


func test_each_place_keeps_its_own_while_one_is_away() -> void:
	var grid: PowerGrid = _running([&"reactor"])
	grid.feed(&"beach", 30.0)
	var before: float = grid.charge(&"beach")
	grid.advance(&"plaza", 1000.0)
	grid.advance(&"beach", 1000.0)
	check_eq(grid.charge(&"reactor"), 1.0, "it stands still")
	check_eq(grid.charge(&"beach"), before)


func test_the_others_that_run_help() -> void:
	var grid: PowerGrid = _running([&"a"])
	check_near(grid.need(&"a"), FULL, 0.001, "not itself")
	for others: int in range(1, 6):
		check_near(grid.need(&"new"), FULL * maxf(1.0 - 0.15 * others, 0.55), 0.001, "%d others" % others)
		var next: StringName = StringName("b%d" % others)
		check_near(grid.feed(next, FULL), grid.need(next), 0.001, "that is all it takes")
		check(grid.is_running(next), "and it runs")
	grid.advance(&"a", RUN)
	check_near(grid.need(&"b5"), FULL * 0.55, 0.001, "four are enough")


## What has been fed is never lost, nor does it start by itself, when the others change.
func test_the_help_that_comes_and_goes_only_changes_what_is_left() -> void:
	var grid: PowerGrid = _grid()
	grid.feed(&"plaza", FULL * 0.9)
	for other: StringName in [&"a", &"b", &"c"] as Array[StringName]:
		grid.feed(other, FULL)
	check_near(grid.charge(&"plaza"), 0.9)
	check(not grid.is_running(&"plaza"), "not until it is fed")
	check_near(grid.feed(&"plaza", FULL), FULL * 0.1 * 0.55)
	check(grid.is_running(&"plaza"), "now")


func test_nonsense_changes_nothing() -> void:
	var grid: PowerGrid = _grid()
	grid.feed(&"plaza", FULL / 2.0)
	var other: PowerGrid = _running([&"reactor"])
	for bad: float in [NAN, INF, -INF, -5.0, 0.0] as Array[float]:
		check_eq(grid.feed(&"plaza", bad), 0.0, "fed with %s" % bad)
		other.advance(&"reactor", bad)
	check_near(grid.charge(&"plaza"), 0.5)
	check_eq(other.charge(&"reactor"), 1.0)
	check_eq(grid.feed(&"", 50.0), 0.0, "nowhere")
	check_eq(grid.charge(&"nowhere"), 0.0)
	check(not grid.is_running(&"nowhere"), "nor there")
	check_near(grid.need(&"nowhere"), FULL)
	grid.advance(&"nowhere", 1.0)
	check_eq(grid.to_data(), {"plaza": {"charge": 0.5, "running": false}}, "asking leaves nothing")
	check_near(grid.feed(&"plaza", 1.0e308), FULL / 2.0, 0.001, "a huge one only fills it")
	grid.advance(&"plaza", 1.0e308)
	check_eq(grid.charge(&"plaza"), 0.0)


func test_reset_leaves_all_of_them_empty() -> void:
	var grid: PowerGrid = _running([&"reactor", &"plaza"])
	grid.feed(&"beach", 10.0)
	_heard.clear()
	grid.reset()
	check_eq(grid.to_data(), {})
	check_near(grid.need(&"beach"), FULL)
	check_eq(_heard, [] as Array[String], "it is another game, nothing has stopped")


func test_the_state_can_be_sent() -> void:
	var grid: PowerGrid = _running([&"reactor", &"hangar"])
	grid.advance(&"reactor", 12.34)
	grid.feed(&"beach", 33.3)
	for is_text: bool in [false, true] as Array[bool]:
		var data: Dictionary = grid.to_data()
		if is_text:
			data = JSON.parse_string(JSON.stringify(data))
		var other: PowerGrid = _running([&"plaza"])
		_heard.clear()
		check(other.restore(data), "taken")
		check_eq(_heard, [] as Array[String], "in silence")
		check(not other.is_running(&"plaza"), "nothing of before is left")
		for place: StringName in [&"reactor", &"hangar", &"beach", &"plaza"] as Array[StringName]:
			check_near(other.charge(place), grid.charge(place), 0.000001, place)
			check_eq(other.is_running(place), grid.is_running(place), place)
			check_near(other.need(place), grid.need(place), 0.001, place)
		data.clear()
		check(other.is_running(&"reactor"), "it is a copy")
	check(grid.restore({}), "an empty one is of a new game")
	check_eq(grid.to_data(), {})


func test_a_false_state_is_not_taken_at_all() -> void:
	var grid: PowerGrid = _running([&"reactor"])
	grid.advance(&"reactor", 9.0)
	var before: Dictionary = grid.to_data()
	var good: Dictionary = {"charge": 0.5, "running": true}
	var bad: Array[Variant] = [null, 1, "x", [], {}, {"charge": 0.5}, {"running": true},
			{"charge": 0.5, "running": true, "more": 1}]
	for charge: Variant in [NAN, INF, -INF, -0.1, 1.1, 1.0e308, "0.5", null, true, [0.5]] as Array[Variant]:
		bad.append({"charge": charge, "running": true})
		bad.append({"charge": charge, "running": false})
	for running: Variant in [1, 0, "true", null] as Array[Variant]:
		bad.append({"charge": 0.5, "running": running})
	# Full without running, and running without anything left.
	bad.append({"charge": 1.0, "running": false})
	bad.append({"charge": 0.0, "running": true})
	for state: Variant in bad:
		check(not grid.restore({"plaza": good, "hangar": state}), "refused: %s" % [state])
		check_eq(grid.to_data(), before, "as it was: %s" % [state])
	for place: Variant in ["", &"", 1, null, [], Vector2.ZERO] as Array[Variant]:
		check(not grid.restore({"plaza": good, place: good}), "refused: %s" % [place])
		check_eq(grid.to_data(), before, "as it was: %s" % [place])


func _grid() -> PowerGrid:
	_heard.clear()
	var grid: PowerGrid = PowerGrid.new()
	grid.started.connect(func(place: StringName) -> void: _heard.append("started %s" % place))
	grid.stopped.connect(func(place: StringName) -> void: _heard.append("stopped %s" % place))
	return grid


func _running(places: Array[StringName]) -> PowerGrid:
	var grid: PowerGrid = _grid()
	for place: StringName in places:
		grid.feed(place, FULL)
		check(grid.is_running(place), "runs: %s" % place)
	return grid

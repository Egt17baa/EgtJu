extends TestCase
## What the generator of each place does: its file, and what is decided without the game.


func test_every_place_of_the_endless_mode_has_its_system() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(StationSystems.PATH))
	check_eq(StationSystems.problems(data), PackedStringArray())
	var systems: StationSystems = StationSystems.load_default()
	var found: Array[StringName] = []
	for place: Dictionary in EndlessDirector.PLACES:
		found.append(systems.of(place["id"]).get("system", &""))
	check_eq(found, [&"defence", &"supply", &"weight", &"tide", &"repair", &"pulse"] as Array[StringName])
	for system: StringName in found:
		check(EndlessDirector.GENERATORS.has(system), "it is told: %s" % system)
	check_eq((data as Dictionary).size(), EndlessDirector.PLACES.size(), "and no more places")
	check_eq(systems.of(&"nowhere"), {})
	check_near(systems.of(&"hangar")["pace"], 0.7)
	check_near(systems.of(&"yard")["wait"], 13.0)
	check_near(systems.of(&"plaza")["health"], 1.0)


func test_a_broken_file_is_told() -> void:
	var good: Dictionary = {"x": {"system": "pulse", "every": 6, "reach": 9.5, "push": 14}}
	check_eq(StationSystems.problems(good), PackedStringArray())
	var bad: Array[Variant] = [null, 1, [], "x", {"a b": good["x"]}, {"": good["x"]}, {1: good["x"]}, {"x": 1}, {"x": {}},
			{"x": {"system": "magic"}}, {"x": {"system": 1}}, {"x": {"system": "weight"}}, {"x": {"system": "weight", "pace": 0.7, "more": 1}},
			{"x": {"system": "supply", "every": 5, "light": 1, "heavy": 1, "near": 7, "far": 7}}]
	for value: Variant in [null, "6", NAN, INF, -INF, -1, 0.0, 1.0e30, true, [6]] as Array[Variant]:
		var other: Dictionary = good.duplicate(true)
		other["x"]["every"] = value
		bad.append(other)
	for data: Variant in bad:
		check(not StationSystems.problems(data).is_empty(), "told: %s" % [data])
	Engine.print_error_messages = false
	var systems: StationSystems = StationSystems.from_data({"good": good["x"], "x": {}})
	Engine.print_error_messages = true
	check_eq(systems.of(&"good"), {}, "whole or nothing")


func test_the_second_way_is_another_one() -> void:
	var open: Array[StringName] = [&"a", &"b", &"c", &"d"]
	var seen: Dictionary[StringName, bool] = {}
	for luck: float in [0.0, 0.3, 0.49, 0.5, 0.99, 1.0] as Array[float]:
		seen[StationSystems.second_way(open, &"a", &"b", luck)] = true
	check_eq(seen.keys(), [&"c", &"d"] as Array[StringName])
	check_eq(StationSystems.second_way([&"a", &"b", &"c"], &"c", &"a", 0.9), &"b")
	check_eq(StationSystems.second_way([&"a", &"b"], &"a", &"b", 0.5), &"", "with two there is none")
	check_eq(StationSystems.second_way([&"a"], &"a", &"a", 0.5), &"")


func test_what_it_takes_from_who_stands_there() -> void:
	check(StationSystems.takes(20.0, 0.99, 120.0, false), "any piece until it runs")
	check(not StationSystems.takes(3.0, 1.0, 120.0, true), "nothing once full")
	check(not StationSystems.takes(20.0, 0.9, 120.0, true), "then only what fits whole")
	check(StationSystems.takes(12.0, 0.8, 120.0, true), "as this one")

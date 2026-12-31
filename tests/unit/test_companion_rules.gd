extends TestCase
## The numbers of the companion: its file, and that a broken one is told.


func test_the_file_is_whole() -> void:
	check_eq(CompanionRules.problems(_read()), PackedStringArray())
	var rules: CompanionRules = CompanionRules.load_default()
	check(rules.is_valid(), "it can be used")
	check_near(rules.of(&"think")["every"], 0.5)
	check_eq(rules.of(&"nothing"), {})
	check_near(rules.of(&"aim")["line"], CameraRig.SHOULDER, 0.001, "where the crosshair passes next to the player")
	check_near(rules.of(&"aim")["eye"], CameraRig.DISTANCE)
	for kind: StringName in [&"drone", &"gnat", &"walker", &"escort", &"hunter", &"sniper", &"miniboss"] as Array[StringName]:
		check(rules.of(&"kinds").has(kind), "it knows %s" % kind)


func test_a_broken_file_is_told() -> void:
	var bad: Array[Variant] = [null, 1, [], "x", {}]
	for group: String in _read():
		var without: Dictionary = _read()
		without.erase(group)
		bad.append(without)
		without = _read()
		without[group] = 1
		bad.append(without)
	var more: Dictionary = _read()
	more["other"] = {}
	bad.append(more)
	more = _read()
	more["warn"]["other"] = 1
	bad.append(more)
	for value: Variant in [null, "6", NAN, INF, -INF, -1, 1.0e30, true, [6]] as Array[Variant]:
		var other: Dictionary = _read()
		other["think"]["every"] = value
		bad.append(other)
	for value: Variant in [1, null, "there"] as Array[Variant]:
		var other: Dictionary = _read()
		other["steps"]["combat"] = value
		bad.append(other)
	var nothing_else: Dictionary = _read()
	nothing_else["steps"].erase("default")
	bad.append(nothing_else)
	for data: Variant in bad:
		check(not CompanionRules.problems(data).is_empty(), "told: %s" % str(data).left(60))
	Engine.print_error_messages = false
	var rules: CompanionRules = CompanionRules.from_data(more)
	Engine.print_error_messages = true
	check(not rules.is_valid() and rules.of(&"think").is_empty(), "whole or nothing")


func test_it_knows_how_to_be_in_each_step() -> void:
	var rules: CompanionRules = CompanionRules.load_default()
	for type: String in StoryCheck.STEPS:
		if type != "walk":
			check(rules.of(&"steps").has(type), "%s is in the list" % type)
	for type: StringName in [&"cutscene", &"dialogue", &"ask", &"choice", &"upgrade", &"credits", &"another"] as Array[StringName]:
		check_eq(rules.manner(type), CompanionRules.AWAY, type)
	check_eq([rules.manner(&"truce"), rules.manner(&"combat")], [CompanionRules.STILL, CompanionRules.PRESENT])


func _read() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(CompanionRules.PATH))

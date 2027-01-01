extends TestCase
## What the companion remembers from one game to the next.

const GOOD: String = "[companion]\nversion=1\nruns=3\nbond=2500\ndown_drone=2\nvisited_reactor=4\nheeded_reactor=1\nalone_door=5\n"
const NEWER: String = "[companion]\nversion=2\nruns=3\n"

## Of its own, for when the tests run twice at once.
var _path: String = "user://test_companion_%d.cfg" % OS.get_process_id()


func test_it_remembers() -> void:
	_remove()
	var memory: CompanionMemory = _loaded()
	check_eq([memory.runs, memory.bond, memory.count(&"down", &"drone")], [0, 0.0, 0])
	memory.note_run()
	memory.note(&"down", &"hunter")
	memory.note(&"down", &"hunter")
	memory.note(&"visited", &"reactor")
	memory.note(&"heeded", &"reactor")
	memory.note(&"alone", &"door")
	memory.grow(0.25)
	check(not FileAccess.file_exists(_path), "it is written when there is time for it")
	memory.save_file()
	memory = _loaded()
	check_eq([memory.runs, memory.count(&"down", &"hunter"), memory.count(&"visited", &"reactor"), memory.count(&"heeded", &"reactor"),
			memory.count(&"alone", &"door"), memory.count(&"alone", &"reactor")], [1, 2, 1, 1, 1, 0])
	check_near(memory.bond, 0.25)
	check_eq(CompanionMemory.new().path, "user://companion.cfg")
	_remove()


func test_the_bond_only_grows_and_has_an_end() -> void:
	var memory: CompanionMemory = CompanionMemory.new()
	for amount: float in [0.4, -0.3, NAN, INF, 0.0] as Array[float]:
		memory.grow(amount)
		check_near(memory.bond, 0.4, 0.0001, "after %s" % amount)
	memory.grow(5.0)
	check_eq(memory.bond, 1.0)


func test_very_little_at_a_time_is_not_lost() -> void:
	_remove()
	var memory: CompanionMemory = _loaded()
	for i: int in 1000:
		memory.grow(0.00001)
	check_near(memory.bond, 0.01, 0.00001)
	memory.save_file()
	check_near(_loaded().bond, 0.01, 0.0001)
	_remove()


func test_it_counts_up_to_the_most() -> void:
	_remove()
	var memory: CompanionMemory = _loaded()
	for i: int in CompanionMemory.MOST + 20:
		memory.note_run()
		memory.note(&"down", &"drone")
	check_eq([memory.runs, memory.count(&"down", &"drone")], [CompanionMemory.MOST, CompanionMemory.MOST])
	memory.save_file()
	check_eq(_loaded().runs, CompanionMemory.MOST)
	_remove()


func test_what_could_not_be_read_back_is_not_noted() -> void:
	var memory: CompanionMemory = CompanionMemory.new()
	for id: StringName in [&"", &"a b", &"a=1", &"a\nversion=2", &"ñ"] as Array[StringName]:
		memory.note(&"down", id)
		check_eq(memory.count(&"down", id), 0, id)
	memory.note(&"else", &"drone")
	check_eq(memory.count(&"else", &"drone"), 0, "nor something that it does not know about")


func test_nothing_new_is_not_written() -> void:
	_remove()
	_loaded().save_file()
	check(not FileAccess.file_exists(_path), "nothing to save")
	_write(GOOD)
	var memory: CompanionMemory = _loaded()
	_remove()
	memory.save_file()
	check(not FileAccess.file_exists(_path), "nor again")


func test_a_broken_file_is_as_none() -> void:
	_write(GOOD)
	check_eq([_loaded().runs, _loaded().count(&"alone", &"door")], [3, 5])
	check_near(_loaded().bond, 0.25)
	var bad: Array[String] = ["", "[companion]", "[companion]\n", GOOD.replace("companion", "station"), NEWER,
			GOOD.replace("version=1\n", ""), GOOD.replace("version=1", "version=\"1\""), GOOD.replace("version=1", "version=true"),
			GOOD + "extra=1\n", GOOD + "down_=1\n", GOOD + "down_a b=1\n", GOOD + "down_drone=1\n",
			GOOD + "down_x=Object(Node,\"name\",\"x\")\n", GOOD + "down_ñ=1\n", GOOD.replace("bond=2500", "bond=10001"),
			GOOD.replace("bond=2500", "bond=0.5"), GOOD + "down_%s=1\n" % "x".repeat(LineFile.MAX_BYTES)]
	for value: String in ["-1", "100", "999999999", "99999999999999999999", "1.0", "nan", "inf", "true", "\"1\"", "null", ""] as Array[String]:
		bad.append(GOOD.replace("drone=2", "drone=" + value))
		bad.append(GOOD.replace("runs=3", "runs=" + value))
	for text: String in bad:
		_write(text)
		var memory: CompanionMemory = CompanionMemory.new()
		memory.path = _path
		memory.note(&"down", &"walker")
		memory.grow(0.5)
		memory.load_file()
		check_eq([memory.runs, memory.bond, memory.count(&"down", &"drone"), memory.count(&"down", &"walker")], [0, 0.0, 0, 0], text.left(100))
	_remove()


func test_what_is_not_understood_is_kept_before_writing_over_it() -> void:
	_write(NEWER)
	var memory: CompanionMemory = _loaded()
	memory.note_run()
	memory.save_file()
	check_eq(_loaded().runs, 1)
	check_eq(FileAccess.get_file_as_string(_path + ".old"), NEWER)
	_write(GOOD, _path + ".old")
	_write("broken")
	memory = _loaded()
	memory.note_run()
	memory.save_file()
	check_eq(FileAccess.get_file_as_string(_path + ".old"), GOOD, "never over one that is understood")
	_remove()


func test_all_that_there_is_fits_with_room_to_spare() -> void:
	_remove()
	var memory: CompanionMemory = _loaded()
	for place: Dictionary in EndlessDirector.PLACES:
		for about: StringName in [&"visited", &"heeded", &"alone"] as Array[StringName]:
			memory.note(about, place["id"])
	for kind: String in CompanionRules.load_default().of(&"kinds"):
		memory.note(&"down", StringName(kind))
	memory.save_file()
	check(FileAccess.get_file_as_bytes(_path).size() * 4 < LineFile.MAX_BYTES, "small")
	check_eq(_loaded().count(&"alone", &"beach"), 1)
	_remove()


## Written by hand, or by something else: as long as it can be read.
func test_what_the_game_does_not_know_is_dropped() -> void:
	_remove()
	var text: String = GOOD + "visited_nowhere=1\nalone_goal=3\nheeded_drone=2\n"
	while text.length() < LineFile.MAX_BYTES - 30:
		text += "down_k%d=1\n" % text.length()
	_write(text)
	_loaded().save_file()
	check(FileAccess.get_file_as_string(_path) == GOOD, "saved again without it")
	check(not FileAccess.file_exists(_path + ".old"), "it was understood")
	_write(text)
	var memory: CompanionMemory = _loaded()
	check_eq([memory.runs, memory.count(&"down", &"drone"), memory.count(&"alone", &"door")], [3, 2, 5], "the rest is there")
	memory.note(&"visited", &"reactor")
	memory.save_file()
	check_eq(_loaded().count(&"visited", &"reactor"), 5, "and goes on")
	_remove()


func test_all_that_the_game_notes_is_read_back() -> void:
	_remove()
	var noted: Array[Array] = [[&"told", &"name"], [&"down", &"rain"], [&"down", &"overload"], [&"down", &"guardian"]]
	for kind: String in CompanionRules.load_default().of(&"kinds"):
		noted.append([&"down", StringName(kind)])
	for about: StringName in [&"visited", &"heeded", &"alone"] as Array[StringName]:
		for place: StringName in Place.LEVELS + ([&"reactor", Companion.DOOR] as Array[StringName]):
			noted.append([about, place])
	var memory: CompanionMemory = _loaded()
	for one: Array in noted:
		memory.note(one[0], one[1])
	memory.save_file()
	check(FileAccess.get_file_as_bytes(_path).size() * 4 < LineFile.MAX_BYTES, "small")
	memory = _loaded()
	for one: Array in noted:
		check_eq(memory.count(one[0], one[1]), 1, "%s %s" % one)
	_remove()


func _loaded() -> CompanionMemory:
	var memory: CompanionMemory = CompanionMemory.new()
	memory.path = _path
	memory.load_file()
	return memory


func _write(text: String, to: String = _path) -> void:
	var file: FileAccess = FileAccess.open(to, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _remove() -> void:
	for file: String in [_path, _path + ".old"] as Array[String]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)

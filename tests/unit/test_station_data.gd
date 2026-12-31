extends TestCase
## How many times each place has been powered, from one game to the next.

const GOOD: String = "[station]\nversion=1\nrestored_reactor=2\nrestored_plaza=3\n"
const NEWER: String = "[station]\nversion=2\nrestored_reactor=2\n"

## Of its own, for when the tests run twice at once.
var _path: String = "user://test_station_%d.cfg" % OS.get_process_id()


func test_each_place_remembers_up_to_the_most() -> void:
	_remove()
	var data: StationData = _loaded()
	check_eq(data.path, _path)
	check_eq(data.restored(&"reactor"), 0)
	for times: int in range(1, 6):
		data.note_powered(&"reactor")
		check_eq(data.restored(&"reactor"), mini(times, StationData.MOST_RESTORED))
		check_eq(_loaded().restored(&"reactor"), mini(times, StationData.MOST_RESTORED), "saved at once")
	data.note_powered(&"beach")
	data = _loaded()
	check_eq([data.restored(&"reactor"), data.restored(&"beach"), data.restored(&"plaza")], [3, 1, 0])
	check_eq(FileAccess.get_file_as_string(_path), "[station]\nversion=1\nrestored_reactor=3\nrestored_beach=1\n")
	check_eq(StationData.new().path, "user://station.cfg")
	_remove()


func test_a_name_that_could_not_be_read_back_is_not_written() -> void:
	_remove()
	var data: StationData = _loaded()
	for place: StringName in [&"", &"a b", &"a=1", &"a\nversion=2", &"ñ"] as Array[StringName]:
		data.note_powered(place)
		check_eq(data.restored(place), 0, place)
	check(not FileAccess.file_exists(_path), "nothing to save")
	_remove()


func test_a_name_that_does_not_fit_loses_nothing() -> void:
	_write(GOOD)
	# It warns, as it should.
	Engine.print_error_messages = false
	_loaded().note_powered(StringName("x".repeat(LineFile.MAX_BYTES)))
	Engine.print_error_messages = true
	check_eq(FileAccess.get_file_as_string(_path), GOOD)
	_remove()


func test_a_broken_file_is_as_none() -> void:
	_write(GOOD)
	check_eq([_loaded().restored(&"reactor"), _loaded().restored(&"plaza")], [2, 3])
	# A place of another version stays.
	_write(GOOD + "restored_moon=1\n")
	_loaded().note_powered(&"reactor")
	check_eq([_loaded().restored(&"moon"), _loaded().restored(&"reactor")], [1, 3])
	var bad: Array[String] = ["", "[station]", "[station]\n", GOOD.replace("station", "campaign"), NEWER,
			GOOD.replace("version=1\n", ""), GOOD.replace("version=1", "version=\"1\""), GOOD.replace("version=1", "version=true"),
			GOOD + "extra=1\n", GOOD + "restored_=1\n", GOOD + "restored_a b=1\n", GOOD + "restored_reactor=1\n",
			GOOD + "restored_x=Object(Node,\"name\",\"x\")\n", GOOD + "restored_ñ=1\n",
			GOOD + "restored_%s=1\n" % "x".repeat(LineFile.MAX_BYTES)]
	for value: String in ["-1", "4", "999999999", "99999999999999999999", "1.0", "nan", "inf", "true", "\"1\"", "null", ""] as Array[String]:
		bad.append(GOOD.replace("reactor=2", "reactor=" + value))
	for text: String in bad:
		_write(text)
		var data: StationData = StationData.new()
		data.path = _path
		data.note_powered(&"hangar")
		_write(text)
		data.load_file()
		check_eq([data.restored(&"reactor"), data.restored(&"plaza"), data.restored(&"hangar")], [0, 0, 0], text.left(100))
	_remove()


func test_what_is_not_understood_is_kept_before_writing_over_it() -> void:
	_write(NEWER)
	var data: StationData = _loaded()
	data.note_powered(&"plaza")
	data.note_powered(&"plaza")
	check_eq(_loaded().restored(&"plaza"), 2)
	check_eq(FileAccess.get_file_as_string(_path + ".old"), NEWER)
	_write(GOOD, _path + ".old")
	_write("broken")
	_loaded().note_powered(&"plaza")
	check_eq(FileAccess.get_file_as_string(_path + ".old"), GOOD, "never over one that is understood")
	_remove()


func test_the_places_of_the_game_fit_with_room_to_spare() -> void:
	_remove()
	var data: StationData = _loaded()
	for place: Dictionary in EndlessDirector.PLACES:
		data.note_powered(place["id"])
	check(FileAccess.get_file_as_bytes(_path).size() * 4 < LineFile.MAX_BYTES, "small")
	for place: Dictionary in EndlessDirector.PLACES:
		check_eq(_loaded().restored(place["id"]), 1)
	_remove()


func _loaded() -> StationData:
	var data: StationData = StationData.new()
	data.path = _path
	data.load_file()
	return data


func _write(text: String, to: String = _path) -> void:
	var file: FileAccess = FileAccess.open(to, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _remove() -> void:
	for file: String in [_path, _path + ".old"] as Array[String]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)

extends TestCase
## The files of the settings and of the record: nothing in them can run code, and a save
## that fails leaves the previous one.

const OBJECT: String = "Object(Node,\"name\":\"x\")"

var _path: String = "user://test_safe_%d.cfg" % OS.get_process_id()


func test_a_save_that_does_not_fit_keeps_the_previous_one() -> void:
	_write("the old one")
	for fits: int in [0, 3, 6] as Array[int]:
		# As on a full disk: the system reports success and the file ends up cut short.
		var cut: Callable = func(to: String, text: String) -> Error: return SafeFile.store(to, text.left(fits))
		check_eq(SafeFile.save(_path, "the new", cut), ERR_FILE_CANT_WRITE, "it says so")
		check_eq(FileAccess.get_file_as_string(_path), "the old one", "after %d letters" % fits)
		check(not FileAccess.file_exists(_path + ".tmp"), "nothing left behind")
	check_eq(SafeFile.save(_path, "the new"), OK)
	check_eq(FileAccess.get_file_as_string(_path), "the new")
	_remove()


## Windows removes the old file before moving the new one, and an antivirus that is
## reading the new one stops the move.
func test_a_move_that_fails_halfway_loses_nothing() -> void:
	var fails: Callable = func(_from: String, to: String) -> Error:
		DirAccess.remove_absolute(to)
		return FAILED
	_write("[record]\nscore=70\n")
	check_eq(SafeFile.save(_path, "[record]\nscore=90\n", SafeFile.store, fails), FAILED, "it says so")
	var session: GameSession = _session()
	session.load_record()
	check_eq(session.best, 90, "the new one is read")
	var campaign: CampaignData = CampaignData.new()
	campaign.path = _path
	campaign.is_endless_unlocked = true
	campaign.save_file()
	check(not FileAccess.file_exists(_path + ".tmp"), "the next save leaves everything in its place")
	DirAccess.rename_absolute(_path, _path + ".tmp")
	campaign.load_file()
	check(campaign.is_endless_unlocked, "and the story is read from there too")
	# The only copy is not risked by the next save.
	var cut: Callable = func(to: String, _text: String) -> Error: return SafeFile.store(to, "")
	check_eq(SafeFile.save(_path, "other", cut), ERR_FILE_CANT_WRITE)
	campaign.load_file()
	check(campaign.is_endless_unlocked, "even on a full disk")
	_remove()
	session.free()


func test_the_settings_and_the_record_are_saved_with_care() -> void:
	var settings: Node = _settings()
	var session: GameSession = _session()
	var saves: Array[Callable] = [settings.save_file, session._save_record]
	session.score.register_kill(100)
	# Nobody can write there.
	DirAccess.make_dir_absolute(_path + ".tmp")
	for save: Callable in saves:
		_write("the old one")
		Engine.print_error_messages = false
		save.call()
		Engine.print_error_messages = true
		check_eq(FileAccess.get_file_as_string(_path), "the old one", "still there: %s" % save.get_method())
	_remove()
	settings.free()
	session.free()


func test_an_object_in_a_file_is_never_built() -> void:
	var settings: Node = _settings()
	var session: GameSession = _session()
	var nodes: int = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	_write("[settings]\nvolume=0.25\nextra=%s\n" % OBJECT)
	settings.load_file()
	check(settings.data.volume != 0.25, "as if there was none")
	_write("[record]\nscore=70\nextra=%s\n" % OBJECT)
	session.load_record()
	check_eq(session.best, 0)
	check_eq(Performance.get_monitor(Performance.OBJECT_NODE_COUNT), float(nodes), "nothing built")
	_remove()
	settings.free()
	session.free()


## As version 0.1.0 wrote them.
func test_the_files_of_the_first_version_still_load() -> void:
	var settings: Node = _settings()
	var session: GameSession = _session()
	_write("[settings]\n\nquality=0\nreduce_flashes=true\nsensitivity=1.5\nvolume=0.25\n")
	settings.load_file()
	check_eq([settings.data.quality, settings.data.reduce_flashes, settings.data.sensitivity, settings.data.volume],
			[0, true, 1.5, 0.25])
	settings.save_file()
	settings.load_file()
	check_eq(settings.data.sensitivity, 1.5, "and are saved again")
	_write("[record]\n\nscore=1234\n")
	session.load_record()
	check_eq(session.best, 1234)
	_remove()
	settings.free()
	session.free()


func _settings() -> Node:
	var settings: Node = (load("res://src/game/settings.gd") as GDScript).new()
	settings.path = _path
	return settings


func _session() -> GameSession:
	var session: GameSession = GameSession.new()
	session.record_path = _path
	return session


func _write(text: String) -> void:
	var file: FileAccess = FileAccess.open(_path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _remove() -> void:
	DirAccess.remove_absolute(_path)
	if DirAccess.dir_exists_absolute(_path + ".tmp"):
		DirAccess.remove_absolute(_path + ".tmp")

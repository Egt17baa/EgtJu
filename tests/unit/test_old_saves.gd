extends TestCase
## What earlier versions left on the disk goes on, and what cannot be read is kept apart
## before anything is written over it.
##
## The files of tests/fixtures/saves were written by the code of each version, playing its
## story with its CampaignData: 0.2.0 is commit cc226f1, 0.4.0 is bff88f0 and 0.6.2 is
## 6e3c0ba. "fight" was closed before a fight, "chosen" after the final choice (0.2.0 could
## not save there) and "over" once the credits had been reached.

const SAVES: String = "res://tests/fixtures/saves"
## [file, step, ending of the game that goes on, upgrades taken, answers, places visited]
const GAMES: Array[Array] = [
	["0.2.0/fight", &"guardian", &"", 3, 0, 0],
	["0.2.0/over", &"epilogue", &"close", 3, 0, 0],
	["0.2.0/over_release", &"epilogue", &"release", 3, 0, 0],
	["0.4.0/fight", &"guardian", &"", 3, 3, 0],
	["0.4.0/chosen", &"release_run", &"release", 3, 3, 0],
	["0.4.0/over", &"epilogue", &"close", 3, 3, 0],
	["0.6.2/fight", &"cargo_mute", &"", 3, 3, 0],
	["0.6.2/chosen", &"open_locks", &"release", 5, 5, 2],
	["0.6.2/over", &"epilogue", &"close", 5, 5, 2],
]
const NEWER: String = "[campaign]\nversion=2\nsomething=\"new\"\n"

## Of its own, for when the tests run twice at once.
var _path: String = "user://test_old_saves_%d.cfg" % OS.get_process_id()


## A version in which what is now the step had another name, two versions ago.
class Migrated extends CampaignData:
	func _migrations() -> Dictionary[int, Callable]:
		return {
			-1: func(values: Dictionary) -> Dictionary:
				values["place"] = values["where"]
				values.erase("where")
				return values,
			0: func(values: Dictionary) -> Dictionary:
				values["step"] = values["place"]
				values.erase("place")
				return values,
		}


func test_the_games_of_each_version_open_and_go_on() -> void:
	for game: Array in GAMES:
		var text: String = _fixture(game[0])
		_write(text)
		var data: CampaignData = _loaded()
		var campaign: CampaignModel = CampaignModel.new()
		var upgrades: UpgradeModel = UpgradeModel.new()
		check(data.resume(campaign, upgrades), "goes on: %s" % game[0])
		check_eq(campaign.current().get("id"), game[1], game[0])
		check_eq(campaign.ending, game[2], game[0])
		check_eq(upgrades.levels().values().reduce(func(sum: int, level: int) -> int: return sum + level),
				game[3], game[0])
		check_eq(campaign.answers.size(), game[4], game[0])
		check_eq(data.visited.size(), game[5], game[0])
		check_eq(data.is_endless_unlocked, (game[0] as String).contains("over"), game[0])
		data.save_file()
		check_eq(FileAccess.get_file_as_string(_path), text, "byte for byte: %s" % game[0])
		check(not FileAccess.file_exists(_old()), "nothing to keep apart: %s" % game[0])
		# And it can be saved further on.
		campaign.advance()
		while not campaign.is_finished and not campaign.is_at_checkpoint():
			campaign.advance()
		data.record(campaign, upgrades)
		check(_loaded().has_progress() != campaign.is_finished, "and further: %s" % game[0])
	_remove()


func test_a_file_that_is_not_understood_is_kept_before_writing_over_it() -> void:
	var broken: Array[String] = [NEWER, "[campaign]\nversion=1\nst", "nothing of ours", "x".repeat(20000)]
	for text: String in broken:
		_remove()
		_write(text)
		var data: CampaignData = _loaded()
		check(not data.has_progress(), "no game")
		check(not FileAccess.file_exists(_old()), "reading changes nothing")
		data.record(CampaignModel.new(), UpgradeModel.new())
		check(_loaded().has_progress(), "the new game is saved")
		check_eq(FileAccess.get_file_as_string(_old()), text, "and the other is kept")
		data.visit(&"plaza")
		check_eq(FileAccess.get_file_as_string(_old()), text, "also after more saves")
	_remove()


## Of a version with more story, or with more upgrades: the rest is read, the progress is not.
func test_a_progress_that_cannot_go_on_is_kept_too() -> void:
	var game: String = _fixture("0.6.2/chosen")
	for text: String in [game.replace("open_locks", "a_step_of_later"),
			game.replace("upgrade_repair=1", "upgrade_repair=2")] as Array[String]:
		_remove()
		_write(text)
		var data: CampaignData = _loaded()
		check(not data.has_progress(), "it cannot go on")
		check_eq(data.visited.size(), 2, "the rest is read")
		data.record(CampaignModel.new(), UpgradeModel.new())
		check_eq(FileAccess.get_file_as_string(_old()), text, "kept")
		check_eq(_loaded().visited.size(), 2, "and the rest goes on in the new one")
		data.record(CampaignModel.new(), UpgradeModel.new())
		check_eq(FileAccess.get_file_as_string(_old()), text, "also after more saves")
		# One that can go on is worth more.
		_write(game, _old())
		_write(text)
		_loaded().save_file()
		check_eq(FileAccess.get_file_as_string(_old()), game, "never written over")
	# Without a progress there is none to lose.
	_remove()
	_write(game.replace("step=\"open_locks\"", "step=\"\""))
	_loaded().save_file()
	check(not FileAccess.file_exists(_old()), "nothing to keep")
	_remove()


## Whoever saves without having loaded does not know what is there.
func test_it_is_also_kept_by_who_did_not_read_it() -> void:
	_write(NEWER)
	var data: CampaignData = CampaignData.new()
	data.path = _path
	data.save_file()
	check_eq(FileAccess.get_file_as_string(_old()), NEWER)
	_remove()


func test_a_kept_game_that_is_understood_is_never_written_over() -> void:
	var game: String = _fixture("0.6.2/chosen")
	_write(game, _old())
	_write("broken")
	_loaded().save_file()
	check_eq(FileAccess.get_file_as_string(_old()), game, "the good one stays")
	check(not FileAccess.get_file_as_string(_path).contains("broken"), "and the new one is saved")
	_write("broken before", _old())
	_write(NEWER)
	_loaded().save_file()
	check_eq(FileAccess.get_file_as_string(_old()), NEWER, "a broken one makes way")
	_remove()


func test_what_cannot_be_kept_is_not_written_over() -> void:
	_write(NEWER)
	# Nobody can write there.
	DirAccess.make_dir_absolute(_old())
	var data: CampaignData = _loaded()
	# It warns, as it should.
	Engine.print_error_messages = false
	data.save_file()
	Engine.print_error_messages = true
	check_eq(FileAccess.get_file_as_string(_path), NEWER, "still there")
	DirAccess.remove_absolute(_old())
	data.save_file()
	check_eq(FileAccess.get_file_as_string(_old()), NEWER, "kept as soon as it can be")
	check(FileAccess.get_file_as_string(_path) != NEWER, "and then the new one is saved")
	_remove()


## A new game that does not fit on the disk leaves the one that was not understood.
func test_a_failed_save_leaves_the_file_that_was_not_understood() -> void:
	_write(NEWER)
	DirAccess.make_dir_absolute(_path + ".tmp")
	Engine.print_error_messages = false
	_loaded().save_file()
	Engine.print_error_messages = true
	check_eq(FileAccess.get_file_as_string(_path), NEWER)
	DirAccess.remove_absolute(_path + ".tmp")
	_remove()


func test_a_file_of_an_earlier_format_is_brought_up_to_date() -> void:
	var now: String = _fixture("0.6.2/chosen")
	var formats: Dictionary[String, String] = {
		now: "of now",
		now.replace("version=1", "version=0").replace("step=", "place="): "one behind",
		now.replace("version=1", "version=-1").replace("step=", "where="): "two behind",
	}
	for text: String in formats:
		_remove()
		_write(text)
		var data: Migrated = Migrated.new()
		data.path = _path
		data.load_file()
		var campaign: CampaignModel = CampaignModel.new()
		check(data.resume(campaign, UpgradeModel.new()), "goes on: %s" % formats[text])
		check_eq(campaign.current()["id"], &"open_locks", formats[text])
		data.save_file()
		check_eq(FileAccess.get_file_as_string(_path), now, "saved as now: %s" % formats[text])
		check(not FileAccess.file_exists(_old()), "it was understood: %s" % formats[text])
	for text: String in [now.replace("version=1", "version=-2"), now.replace("version=1", "version=2"),
			now.replace("version=1", "version=-999999999")] as Array[String]:
		_write(text)
		var data: Migrated = Migrated.new()
		data.path = _path
		data.load_file()
		check(not data.has_progress(), "nobody knows how to read it: %s" % text.left(40))
	# Without a table there is only one version.
	_write(formats.keys()[1])
	check(not _loaded().has_progress(), "not of ours")
	_remove()


## Everything at its longest: more than any real game can have at once.
func test_the_largest_game_fits_twice() -> void:
	_remove()
	var campaign: CampaignModel = CampaignModel.new()
	var longest: Callable = func(ids: Array) -> StringName:
		return ids.reduce(func(best: StringName, id: StringName) -> StringName:
			return id if String(id).length() > String(best).length() else best, &"")
	var data: CampaignData = CampaignData.new()
	data.path = _path
	data.ending = longest.call(campaign.endings())
	data.set("_chosen", data.ending)
	data.set("_checkpoint", {"step": longest.call(campaign.story.steps.map(
			func(step: Dictionary) -> StringName: return step["id"]))})
	var levels: Dictionary = {}
	for id: StringName in UpgradeModel.IDS:
		levels[id] = UpgradeModel.max_level(id)
	data.set("_levels", levels)
	var answers: Dictionary[StringName, StringName] = {}
	var questions: Dictionary[StringName, Array] = campaign.questions()
	for question: StringName in questions:
		answers[question] = longest.call(questions[question])
	data.set("_answers", answers)
	for place: Dictionary in EndlessDirector.PLACES:
		data.visit(place["id"])
	var text: String = FileAccess.get_file_as_string(_path)
	check_eq(text.count("\n"), 6 + UpgradeModel.IDS.size() + questions.size() + EndlessDirector.PLACES.size(),
			"all of it was written")
	var size: int = text.length()
	check(size * 2 <= LineFile.MAX_BYTES, "%d bytes of %d" % [size, LineFile.MAX_BYTES])
	check_eq(_loaded().visited.size(), EndlessDirector.PLACES.size(), "and it is read")
	_remove()


func _fixture(game: String) -> String:
	var text: String = FileAccess.get_file_as_string("%s/%s.cfg" % [SAVES, game])
	check(text.begins_with("[campaign]\nversion=1\n"), "the file is there: %s" % game)
	return text


func _loaded() -> CampaignData:
	var data: CampaignData = CampaignData.new()
	data.path = _path
	data.load_file()
	return data


func _old() -> String:
	return _path + ".old"


func _write(text: String, to: String = _path) -> void:
	var file: FileAccess = FileAccess.open(to, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _remove() -> void:
	for file: String in [_path, _old()] as Array[String]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)

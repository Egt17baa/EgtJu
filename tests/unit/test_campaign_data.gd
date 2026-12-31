extends TestCase

## Of its own, for when the tests run twice at once.
var _path: String = "user://test_campaign_%d.cfg" % OS.get_process_id()


## As on a full disk: the system reports success and the file ends up cut short.
class FullDisk extends CampaignData:
	var fits: int = 0

	func _store(to: String, text: String) -> Error:
		return super(to, text.left(fits))


func test_without_a_file_there_is_nothing_to_continue() -> void:
	_remove()
	_check_empty(_loaded(), "no file")


func test_continues_from_the_checkpoint_with_the_upgrades_it_had() -> void:
	_remove()
	var campaign: CampaignModel = CampaignModel.new()
	var upgrades: UpgradeModel = UpgradeModel.new()
	var data: CampaignData = _loaded()
	data.record(campaign, upgrades)
	var fights: int = 0
	while fights < 5:
		_advance(campaign)
		if campaign.current()["type"] == &"upgrade":
			upgrades.take(&"blast")
		if campaign.current()["type"] == &"combat":
			fights += 1
		data.record(campaign, upgrades)
	var at: StringName = campaign.current()["id"]

	var saved: CampaignData = _loaded()
	check(saved.has_progress(), "something to continue")
	check(not saved.is_endless_unlocked, "not finished yet")
	check(saved.resume(campaign, upgrades), "resumed")
	check_eq(campaign.current()["id"], at)
	check_eq(upgrades.level(&"blast"), 1)
	# The same without going through the file, for when the player dies.
	upgrades.take(&"capacity")
	check(data.resume(campaign, upgrades), "resumed after dying")
	check_eq(upgrades.level(&"capacity"), 0)
	_remove()


func test_closing_on_an_upgrade_offers_it_again_and_grants_only_one() -> void:
	_remove()
	var campaign: CampaignModel = CampaignModel.new()
	var upgrades: UpgradeModel = UpgradeModel.new()
	var data: CampaignData = _loaded()
	while campaign.current()["type"] != &"upgrade":
		_advance(campaign)
		data.record(campaign, upgrades)
	var at: StringName = campaign.current()["id"]
	# Closed right after taking it, even if that is recorded, or on the next step.
	upgrades.take(&"blast")
	data.record(campaign, upgrades)
	_check_resumes_without_upgrades(at)
	_advance(campaign)
	data.record(campaign, upgrades)
	_check_resumes_without_upgrades(at)
	# The same with a game that was itself loaded.
	data = _loaded()
	check(data.resume(campaign, upgrades), "resumed")
	upgrades.take(&"blast")
	data.record(campaign, upgrades)
	_check_resumes_without_upgrades(at)
	# The next checkpoint is where it is kept.
	_advance(campaign)
	while not campaign.is_at_checkpoint():
		_advance(campaign)
	data.record(campaign, upgrades)
	check(_loaded().resume(campaign, upgrades), "resumed")
	check_eq(upgrades.level(&"blast"), 1)
	_remove()


func test_reaching_the_credits_unlocks_the_endless_mode_for_good() -> void:
	_remove()
	var campaign: CampaignModel = CampaignModel.new()
	var upgrades: UpgradeModel = UpgradeModel.new()
	var data: CampaignData = _loaded()
	while campaign.current()["type"] != &"credits":
		data.record(campaign, upgrades)
		check(not data.is_endless_unlocked, "locked until the end")
		_advance(campaign, &"release")
	data.record(campaign, upgrades)
	check_eq(_loaded().ending, &"release")
	# What comes after the credits waits until it has been seen.
	for i: int in 2:
		var later: CampaignModel = CampaignModel.new()
		check(_loaded().resume(later, UpgradeModel.new()), "the epilogue is left")
		check_eq(later.current()["id"], &"epilogue")
		check_eq(later.ending, &"release", "of its ending")
		check(_loaded().is_endless_unlocked, "already unlocked")
		if i == 0:
			_advance(campaign)
			data.record(campaign, upgrades)
	_advance(campaign)
	check(campaign.is_finished, "finished")
	data.record(campaign, upgrades)
	data = _loaded()
	check_eq(data.ending, &"release")
	check(data.is_endless_unlocked, "unlocked")
	check(not data.has_progress(), "nothing to continue")
	check(not data.resume(campaign, upgrades), "nothing to resume")
	check_eq(campaign.step, 0)
	# A new game.
	data.record(CampaignModel.new(), UpgradeModel.new())
	data = _loaded()
	check(data.has_progress(), "the new game")
	check(data.is_endless_unlocked, "still unlocked")
	check_eq(data.ending, &"release", "kept until another is reached")
	_remove()


func test_an_epilogue_without_its_ending_is_lost() -> void:
	var good: String = _good_file()
	var step: String = "step=\"%s\"" % CampaignModel.new().current()["id"]
	for ending: String in ["", "both"] as Array[String]:
		_write(good.replace(step, "step=\"epilogue\"").replace("ending=\"\"", "ending=\"%s\"" % ending).to_utf8_buffer())
		check(not _loaded().has_progress(), "no progress")
		check(_loaded().is_endless_unlocked, "still unlocked")
	_write(good.replace(step, "step=\"epilogue\"").replace("ending=\"\"", "ending=\"close\"").to_utf8_buffer())
	check(_loaded().has_progress(), "with it, it is there")
	_remove()


func test_the_answers_are_kept_with_each_checkpoint() -> void:
	_remove()
	var campaign: CampaignModel = CampaignModel.new()
	var data: CampaignData = _loaded()
	var at_checkpoint: Dictionary[StringName, StringName] = {}
	while not campaign.is_finished:
		data.record(campaign, UpgradeModel.new())
		if campaign.is_at_checkpoint():
			at_checkpoint = campaign.answers.duplicate()
		if campaign.current()["type"] != &"credits":
			var later: CampaignModel = CampaignModel.new()
			check(_loaded().resume(later, UpgradeModel.new()), "resumed")
			check_eq(later.answers, at_checkpoint, "before %s" % campaign.current()["id"])
		_advance(campaign, &"release")
	check_eq(at_checkpoint.size(), 5)
	data.record(campaign, UpgradeModel.new())
	for question: StringName in at_checkpoint:
		check(FileAccess.get_file_as_string(_path).contains("answer_%s=\"%s\"" % [question, at_checkpoint[question]]),
				"kept with the ending")
	data = _loaded()
	data.save_file()
	check(FileAccess.get_file_as_string(_path).contains("answer_truce"), "also after loading it")
	data.record(CampaignModel.new(), UpgradeModel.new())
	check(not FileAccess.get_file_as_string(_path).contains("answer_"), "a new game has none")
	_remove()


func test_closing_at_a_question_keeps_the_combat_before_it() -> void:
	_remove()
	var campaign: CampaignModel = CampaignModel.new()
	var data: CampaignData = _loaded()
	var asked: int = 0
	while not campaign.is_finished:
		data.record(campaign, UpgradeModel.new())
		if campaign.current()["type"] == &"ask":
			asked += 1
			var later: CampaignModel = CampaignModel.new()
			check(_loaded().resume(later, UpgradeModel.new()), "resumed")
			check_eq(later.current()["id"], campaign.current()["id"])
			check_eq(later.answers, campaign.answers, "what was answered before is kept")
			check(not later.answers.has(later.current()["id"]), "and this one is asked again")
		_advance(campaign)
	check_eq(asked, campaign.questions().size() - 1, "all but the truce, which is one of a fight")
	_remove()


func test_a_chosen_ending_can_be_continued() -> void:
	for ending: StringName in [&"close", &"release"] as Array[StringName]:
		_remove()
		var data: CampaignData = _loaded()
		# Of a game before this one.
		data.ending = &"release" if ending == &"close" else &"close"
		var campaign: CampaignModel = CampaignModel.new()
		data.record(campaign, UpgradeModel.new())
		while campaign.ending.is_empty() or campaign.current()["type"] != &"marks":
			_advance(campaign, ending)
			data.record(campaign, UpgradeModel.new())
		check_eq(_loaded().ending, &"release" if ending == &"close" else &"close", "the one seen, until the credits")
		check(not _loaded().is_endless_unlocked, "not until the credits")
		var later: CampaignModel = CampaignModel.new()
		check(_loaded().resume(later, UpgradeModel.new()), "resumed")
		check_eq(later.current()["id"], campaign.current()["id"])
		check_eq(later.ending, ending)
		# Closed again there, without going on.
		data = _loaded()
		data.save_file()
		check(_loaded().resume(later, UpgradeModel.new()), "resumed")
		check_eq(later.ending, ending)
		while campaign.current()["type"] != &"credits":
			_advance(campaign)
			data.record(campaign, UpgradeModel.new())
		check_eq(_loaded().ending, ending, "now it has been seen")
		check(not FileAccess.get_file_as_string(_path).contains("chosen="), "and the file is as in 0.2.0")
		check(_loaded().resume(later, UpgradeModel.new()), "resumed")
		check_eq(later.ending, ending, "the epilogue is its own")
	_remove()


func test_a_new_game_forgets_the_ending_that_was_not_seen() -> void:
	_remove()
	var campaign: CampaignModel = CampaignModel.new()
	var data: CampaignData = _loaded()
	while campaign.current()["id"] != &"release_run":
		_advance(campaign, &"release")
		data.record(campaign, UpgradeModel.new())
	check(FileAccess.get_file_as_string(_path).contains("chosen=\"release\""), "kept to go on")
	check_eq(_loaded().ending, &"", "none seen")
	data.record(CampaignModel.new(), UpgradeModel.new())
	check(not FileAccess.get_file_as_string(_path).contains("release"), "a new game")
	_remove()


## A save of before kept there the one that was going on.
func test_a_false_choice_only_loses_itself() -> void:
	var good: String = _good_file().replace("step=\"wake\"", "step=\"close_shift\"").replace("ending=\"\"", "ending=\"close\"")
	for bad: String in ["", "chosen=\"both\"\n", "chosen=\"\"\n", "chosen=1\n"] as Array[String]:
		_write((good + bad).to_utf8_buffer())
		var campaign: CampaignModel = CampaignModel.new()
		check(_loaded().resume(campaign, UpgradeModel.new()), "goes on: %s" % bad)
		check_eq(campaign.ending, &"close")
		check(_loaded().is_endless_unlocked, "still unlocked")
	_write((good + "chosen=\"release\"\n").to_utf8_buffer())
	check(not _loaded().has_progress(), "that step is not in the other one")
	check_eq(_loaded().ending, &"close")
	_remove()


## Written by 0.2.0 at each place where it saved.
func test_a_game_of_the_version_before_goes_on() -> void:
	var taken: Dictionary[String, int] = {"wake": 0, "dock_first": 0, "deck_arrival": 0, "cargo_1": 0, "upgrade_1": 0,
			"cargo_2": 1, "upgrade_2": 1, "cargo_3": 2, "upgrade_3": 2, "core_arrival": 3, "guardian": 3,
			"final_choice": 3, "epilogue": 3}
	for step: String in taken:
		var is_over: bool = step == "epilogue"
		_write(("[campaign]\nversion=1\nendless_unlocked=%s\nending=\"%s\"\nstep=\"%s\"\nupgrade_capacity=%d\n" % [
				is_over, "close" if is_over else "", step, mini(taken[step], 2)] + "upgrade_wide_magnet=%d\n" % maxi(taken[step] - 2, 0)
				+ "upgrade_double_launch=0\nupgrade_blast=0\nupgrade_tough_shield=0\nupgrade_repair=0\n"
				+ "upgrade_fast_legs=0\nupgrade_late_overload=0\n").to_utf8_buffer())
		var campaign: CampaignModel = CampaignModel.new()
		var upgrades: UpgradeModel = UpgradeModel.new()
		check(_loaded().resume(campaign, upgrades), "goes on at %s" % step)
		check_eq(campaign.current().get("id"), StringName(step))
		check_eq(campaign.answers, {})
		check_eq(upgrades.level(&"capacity"), mini(taken[step], 2))
	_remove()


func test_a_false_answer_only_loses_the_answer() -> void:
	var good: String = _good_file().replace("step=\"wake\"", "step=\"cargo_3\"")
	var tail: String = "answer_suspicion=\"hide\"\n"
	for bad: String in ["answer_farewell=\"\"\n", "answer_farewell=\"listen\"\n", "answer_farewell=\"both\"\n",
			"answer_farewell=1\n", "answer_farewell=true\n", "answer_farewell=stay\n", "answer_farewell=\n", "answer_farewell=null\n",
			"answer_farewell=\"a b\"\n", "answer_farewell=Object(Node)\n"] as Array[String]:
		_write((good + bad + tail).to_utf8_buffer())
		var campaign: CampaignModel = CampaignModel.new()
		check(_loaded().resume(campaign, UpgradeModel.new()), "the rest is good: %s" % bad)
		check_eq(campaign.answers, {&"suspicion": &"hide"}, bad)
		check(_loaded().is_endless_unlocked, "still unlocked: %s" % bad)
	# Answers from later than the checkpoint.
	_write((good.replace("cargo_3", "cargo_1") + tail + "answer_truce=\"fire\"\nanswer_farewell=\"go\"\n").to_utf8_buffer())
	var early: CampaignModel = CampaignModel.new()
	check(_loaded().resume(early, UpgradeModel.new()), "resumed")
	check_eq(early.answers, {&"farewell": &"go"})
	# These are not ours.
	for bad: String in ["answer_nothing=\"stay\"\n", "answer_nothing=1\n",
			"answer_final_choice=\"close\"\n", "answer_=\"stay\"\n", tail] as Array[String]:
		_write((good + tail + bad).to_utf8_buffer())
		_check_empty(_loaded(), bad)
	_remove()


func test_an_unknown_ending_only_loses_the_ending() -> void:
	var good: String = _good_file()
	check(good.contains("ending=\"\""), "none yet")
	for ending: String in ["close", "release"] as Array[String]:
		_write(good.replace("ending=\"\"", "ending=\"%s\"" % ending).to_utf8_buffer())
		check_eq(_loaded().ending, StringName(ending))
	_write(good.replace("ending=\"\"", "ending=\"both\"").to_utf8_buffer())
	var data: CampaignData = _loaded()
	check_eq(data.ending, &"")
	check(data.has_progress() and data.is_endless_unlocked, "the rest stays")
	_remove()


func test_a_broken_file_starts_again() -> void:
	var good: String = _good_file()
	_write(good.to_utf8_buffer())
	check(_loaded().has_progress(), "the good file is good")
	var step: String = "step=\"%s\"" % CampaignModel.new().current()["id"]
	var bad: Array[String] = ["", "[campaign", "[campaign]", "\n\n", "version=1", good.left(good.length() / 2),
			good + good, good + "extra=1\n", good + "[other]\n", good.replace("[campaign]", "[settings]"),
			good.replace("version=1", "version=2"), good.replace("version=1", "version=1.0"),
			good.replace("version=1", "version=\"1\""), good.replace("version=1\n", ""),
			good + "version=1\n", good.repeat(100)]
	for value: String in ["\"\"\"", "\"a\\\"b\"", "0", "true", "null", "nan", "[]", "\"", "",
			"Object(Node)", "Resource(\"res://src/game/main.gd\")", "\"" + "a".repeat(9000) + "\""] as Array[String]:
		bad.append(good.replace(step, "step=" + value))
	for value: String in ["-1", "3", "99999999999999999999999", "1.0", "nan", "inf", "\"1\"", "true", "null", "",
			"Object(Node,\"script\",null)"] as Array[String]:
		bad.append(good.replace("upgrade_capacity=0", "upgrade_capacity=" + value))
	for value: String in ["1", "true", "null", "nan", "", "Object(Node)", "\"a b\""] as Array[String]:
		bad.append(good.replace("ending=\"\"", "ending=" + value))
	for value: String in ["1", "0", "\"true\"", "null", "nan", "", "TRUE"] as Array[String]:
		bad.append(good.replace("endless_unlocked=true", "endless_unlocked=" + value))
	for content: String in bad:
		check(content != good, "the case changes the file")
		_write(content.to_utf8_buffer())
		_check_empty(_loaded(), content.left(300))
	_write(PackedByteArray([0, 255, 254, 200, 91, 10]))
	_check_empty(_loaded(), "binary")
	_write(good.to_utf8_buffer() + PackedByteArray([0, 195]))
	_check_empty(_loaded(), "binary tail")
	_remove()


func test_more_upgrades_than_the_story_gave_only_lose_the_progress() -> void:
	var campaign: CampaignModel = CampaignModel.new()
	var upgrades: UpgradeModel = UpgradeModel.new()
	var data: CampaignData = CampaignData.new()
	data.path = _path
	while campaign.current()["type"] != &"upgrade":
		_advance(campaign)
	upgrades.take(&"blast")
	while not campaign.is_at_checkpoint() or campaign.current()["type"] == &"upgrade":
		_advance(campaign)
	data.record(campaign, upgrades)
	check(_loaded().has_progress(), "one upgrade after one offer")
	var content: String = FileAccess.get_file_as_string(_path)
	var good: String = _good_file()
	for excess: String in [
			content.replace("upgrade_repair=0", "upgrade_repair=1").replace("unlocked=false", "unlocked=true"),
			good.replace("upgrade_blast=0", "upgrade_blast=1")] as Array[String]:
		_write(excess.to_utf8_buffer())
		data = _loaded()
		check(data.is_endless_unlocked, "still unlocked: %s" % excess)
		check(not data.has_progress(), "no progress: %s" % excess)
		check(not data.resume(campaign, upgrades), "nothing to resume")
		check_eq(upgrades.levels(), UpgradeModel.new().levels(), "nor upgrades to keep")
	_remove()


func test_an_unknown_step_only_loses_the_progress() -> void:
	var good: String = _good_file()
	var campaign: CampaignModel = CampaignModel.new()
	var step: String = "\"%s\"" % campaign.current()["id"]
	_advance(campaign)
	for other: String in ["nowhere", campaign.current()["id"]] as Array[String]:
		_write(good.replace(step, "\"%s\"" % other).replace("upgrade_blast=0", "upgrade_blast=1").to_utf8_buffer())
		var data: CampaignData = _loaded()
		check(data.is_endless_unlocked, "still unlocked")
		check(not data.has_progress(), "no progress")
		check(not data.resume(CampaignModel.new(), UpgradeModel.new()), "nothing to resume")
	_remove()


func test_a_save_that_does_not_fit_keeps_the_previous_one() -> void:
	var good: String = _good_file()
	for fits: int in [0, 20, good.length() - 1] as Array[int]:
		var data: FullDisk = FullDisk.new()
		data.fits = fits
		data.path = _path
		data.load_file()
		var campaign: CampaignModel = CampaignModel.new()
		while campaign.current()["type"] != &"combat":
			_advance(campaign)
		# It warns, as it should.
		Engine.print_error_messages = false
		data.record(campaign, UpgradeModel.new())
		Engine.print_error_messages = true
		check_eq(FileAccess.get_file_as_string(_path), good, "the old save after %d bytes" % fits)
		check(not FileAccess.file_exists(_path + ".tmp"), "nothing left behind")
	_remove()


## The engine's own parser would build whatever object the file asks for.
func test_an_object_in_the_file_is_never_built() -> void:
	var data: CampaignData = CampaignData.new()
	data.path = _path
	var nodes: int = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	_write((_good_file() + "extra=Object(Node,\"name\",\"x\")\n").to_utf8_buffer())
	data.load_file()
	_check_empty(data, "object")
	check_eq(Performance.get_monitor(Performance.OBJECT_NODE_COUNT), nodes)
	_remove()


func test_a_broken_file_does_not_stop_a_new_game_from_being_saved() -> void:
	_write("[campaign]\nversion=9".to_utf8_buffer())
	var data: CampaignData = _loaded()
	data.record(CampaignModel.new(), UpgradeModel.new())
	check(_loaded().has_progress(), "saved over it")
	_remove()


func _check_resumes_without_upgrades(at: StringName) -> void:
	var campaign: CampaignModel = CampaignModel.new()
	var upgrades: UpgradeModel = UpgradeModel.new()
	check(_loaded().resume(campaign, upgrades), "resumed")
	check_eq(campaign.current()["id"], at)
	check_eq(upgrades.levels(), UpgradeModel.new().levels())


func _check_empty(data: CampaignData, msg: String) -> void:
	check(not data.has_progress(), "nothing to continue: %s" % msg)
	check(not data.is_endless_unlocked, "locked: %s" % msg)
	check_eq(data.ending, &"", msg)
	var campaign: CampaignModel = CampaignModel.new()
	_advance(campaign)
	var upgrades: UpgradeModel = UpgradeModel.new()
	upgrades.take(&"blast")
	check(not data.resume(campaign, upgrades), "nothing to resume: %s" % msg)
	check_eq(campaign.step, 0, msg)
	check_eq(upgrades.levels(), UpgradeModel.new().levels(), msg)


## With the first checkpoint, no upgrades and the endless mode unlocked.
func _good_file() -> String:
	var data: CampaignData = CampaignData.new()
	data.path = _path
	data.is_endless_unlocked = true
	data.record(CampaignModel.new(), UpgradeModel.new())
	return FileAccess.get_file_as_string(_path)


func _loaded() -> CampaignData:
	var data: CampaignData = CampaignData.new()
	data.path = _path
	data.load_file()
	return data


func _write(content: PackedByteArray) -> void:
	var file: FileAccess = FileAccess.open(_path, FileAccess.WRITE)
	file.store_buffer(content)
	file.close()


func _remove() -> void:
	for file: String in [_path, _path + ".old"] as Array[String]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)


## Takes the first option of everything, except for the ending.
func _advance(campaign: CampaignModel, ending: StringName = &"close") -> void:
	if campaign.is_finished:
		return
	if campaign.current()["type"] == &"choice":
		campaign.choose(ending)
	elif campaign.questions().has(campaign.current()["id"]):
		campaign.answer(campaign.questions()[campaign.current()["id"]][0])
	else:
		campaign.advance()


func test_the_places_that_they_have_been_to_are_not_forgotten() -> void:
	_remove()
	var data: CampaignData = _loaded()
	var campaign: CampaignModel = CampaignModel.new()
	while not data.has_progress():
		_advance(campaign)
		data.record(campaign, UpgradeModel.new())
	var before: String = FileAccess.get_file_as_string(_path)
	check(not before.contains("visited"), "nothing is written about places that are no secret")
	data.visit(&"garden")
	data.visit(&"garden")
	var saved: CampaignData = _loaded()
	check_eq(saved.visited, [&"garden"] as Array[StringName])
	check(saved.has_progress(), "with the rest as it was")
	saved.record(CampaignModel.new(), UpgradeModel.new())
	check_eq(_loaded().visited, [&"garden"] as Array[StringName], "nor with a new game")
	_remove()


## Only what weighs holds them back: walking slowly for a while feels like a fault.
func test_nothing_but_a_load_slows_the_player() -> void:
	for language: String in Texts.LANGUAGES:
		var story: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign_%s.json" % language))
		for chapter: Dictionary in story["chapters"]:
			for step: Dictionary in chapter["steps"]:
				if step.has("speed"):
					check_eq(step["type"], "tow", "%s: %s" % [language, step["id"]])
					check(step["speed"] >= 5.0, "%s: %s at %.1f" % [language, step["id"], step["speed"]])

class_name CampaignData
extends RefCounted
## The saved campaign: the latest checkpoint, with the upgrades the player had there and
## what they had answered, what has been unlocked and the ending reached.
##
## The file cannot be trusted: see LineFile. Anything unexpected in it counts as if there was
## no file, except for a step that is no longer in the story, or more upgrades than it had
## given by then, which only lose the progress, and an unknown ending or answer, which only
## loses that. The answers and the chosen ending may be missing: in 0.2.0 there were none.
## A file that counts as none, or whose progress is lost, is kept apart before the first save:
## see SafeFile.keep().

const PATH: String = "user://campaign.cfg"
const VERSION: int = 1
const HEADER: String = "[campaign]"
const UPGRADE_PREFIX: String = "upgrade_"
const ANSWER_PREFIX: String = "answer_"
const VISITED_PREFIX: String = "visited_"

var path: String = PATH
## Once the story has been finished; a new game does not lock it again.
var is_endless_unlocked: bool = false
## The last one that was seen to the end, for the next game; empty if none was.
var ending: StringName = &""
## The places of the story that they have been to, of those that would spoil it before. A new
## game does not forget them. See visit().
var visited: Array[StringName] = []

## {} if there is nothing to continue.
var _checkpoint: Dictionary = {}
var _levels: Dictionary = {}
## The ending that the checkpoint belongs to, until it has been seen. Empty before the choice.
var _chosen: StringName = &""
## At the checkpoint or, once the story is over, all of them: they are for the next game too.
var _answers: Dictionary[StringName, StringName] = {}
## What is on the disk was understood, with its progress, or written here, so it can be
## written over.
var _is_file_known: bool = false


func has_progress() -> bool:
	return not _checkpoint.is_empty()


## Call it after every step, and at the start of a new game. It saves at the
## checkpoints and on reaching the credits, which finish the campaign, although what comes
## after them is still there to continue until it has been seen. Only the first time at
## each checkpoint: an upgrade taken there must not count if it is offered again.
func record(campaign: CampaignModel, upgrades: UpgradeModel) -> void:
	if campaign.is_finished or campaign.current()["type"] == &"credits":
		is_endless_unlocked = true
		ending = campaign.ending
		_chosen = &""
		_checkpoint = campaign.checkpoint()
		_levels = upgrades.levels() if has_progress() else {}
		_answers = campaign.answers.duplicate()
	elif campaign.is_at_checkpoint() and campaign.checkpoint() != _checkpoint:
		_checkpoint = campaign.checkpoint()
		_levels = upgrades.levels()
		_answers = campaign.answers.duplicate()
		_chosen = campaign.ending
	else:
		return
	save_file()


## Puts both back at the latest checkpoint, or at the start if there is none (false).
func resume(campaign: CampaignModel, upgrades: UpgradeModel) -> bool:
	var is_valid: bool = campaign.restore(_checkpoint, _reached(), _answers)
	return upgrades.restore(_levels if is_valid else {}) and is_valid


## They have been there. Saved at once: the next checkpoint may be far.
func visit(place: StringName) -> void:
	if place not in visited:
		visited.append(place)
		save_file()


func load_file() -> void:
	is_endless_unlocked = false
	ending = &""
	visited.clear()
	_chosen = &""
	_checkpoint = {}
	_levels = {}
	_answers = {}
	var values: Dictionary = _read(SafeFile.find(path))
	_is_file_known = false
	if values.is_empty():
		return
	var campaign: CampaignModel = CampaignModel.new()
	var questions: Dictionary[StringName, Array] = campaign.questions()
	var levels: Dictionary = _levels_in(values)
	# A StringName, like the checkpoints of the model: record() compares them.
	var checkpoint: Dictionary = {"step": StringName(values["step"] as String)}
	is_endless_unlocked = values["endless_unlocked"]
	visited.assign(_places_in(values))
	if StringName(values["ending"] as String) in campaign.endings():
		ending = StringName(values["ending"] as String)
	if values.get("chosen") is String and StringName(values["chosen"] as String) in campaign.endings():
		_chosen = StringName(values["chosen"] as String)
	for question: StringName in questions:
		var answer: Variant = values.get(ANSWER_PREFIX + question)
		if answer is String and StringName(answer as String) in questions[question]:
			_answers[question] = StringName(answer as String)
	var taken: int = 0
	for amount: int in levels.values():
		taken += amount
	if campaign.restore(checkpoint, _reached()) and taken <= campaign.upgrades_before():
		_checkpoint = checkpoint
		_levels = levels
	_is_file_known = has_progress() or values["step"] == ""


## The ending that the game to continue is in, or comes after.
func _reached() -> StringName:
	return ending if _chosen.is_empty() else _chosen


func save_file() -> void:
	var lines: PackedStringArray = [HEADER, "version=%d" % VERSION,
			"endless_unlocked=%s" % is_endless_unlocked, "ending=\"%s\"" % ending,
			"step=\"%s\"" % _checkpoint.get("step", "")]
	for id: StringName in UpgradeModel.IDS:
		lines.append("%s%s=%d" % [UPGRADE_PREFIX, id, _levels.get(id, 0)])
	if not _chosen.is_empty():
		lines.append("chosen=\"%s\"" % _chosen)
	for question: StringName in _answers:
		lines.append("%s%s=\"%s\"" % [ANSWER_PREFIX, question, _answers[question]])
	for place: StringName in visited:
		lines.append("%s%s=true" % [VISITED_PREFIX, place])
	var text: String = "\n".join(lines) + "\n"
	var error: Error = OK if _is_file_known else SafeFile.keep(path, _is_understood)
	if error == OK:
		error = SafeFile.save(path, text, _store)
		_is_file_known = _is_file_known or error == OK
	if error != OK:
		push_warning("Could not save the campaign: %s" % error_string(error))


## Apart, so that the tests can make it fail.
func _store(to: String, text: String) -> Error:
	return SafeFile.store(to, text)


## From each version of the file, what turns its values into those of the next one: see
## LineFile.migrate(). There has only been one. Apart, so that the tests can invent some.
func _migrations() -> Dictionary[int, Callable]:
	return {}


## The values of a file as they are now; {} if it is not one of these.
func _read(file: String) -> Dictionary:
	var values: Dictionary = LineFile.migrate(LineFile.read(file, HEADER, ANSWER_PREFIX), VERSION, _migrations())
	if values.get("endless_unlocked") is not bool or values.get("step") is not String \
			or values.get("ending") is not String or not UpgradeModel.new().restore(_levels_in(values)):
		return {}
	var known: int = 4 + UpgradeModel.IDS.size() + _places_in(values).size() + (1 if values.has("chosen") else 0)
	for question: StringName in CampaignModel.new().questions():
		known += 1 if values.has(ANSWER_PREFIX + question) else 0
	return values if values.size() == known else {}


func _is_understood(file: String) -> bool:
	var other: CampaignData = (get_script() as GDScript).new()
	other.path = file
	other.load_file()
	return other._is_file_known


func _levels_in(values: Dictionary) -> Dictionary:
	var levels: Dictionary = {}
	for id: StringName in UpgradeModel.IDS:
		levels[id] = values.get(UPGRADE_PREFIX + id)
	return levels


func _places_in(values: Dictionary) -> Array[StringName]:
	var places: Array[StringName] = []
	for key: String in values:
		if key.begins_with(VISITED_PREFIX) and values[key] is bool:
			places.append(StringName(key.trim_prefix(VISITED_PREFIX)))
	return places

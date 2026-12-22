class_name CampaignData
extends RefCounted
## The saved campaign: the latest checkpoint, with the upgrades the player had there,
## what has been unlocked and the ending reached.
##
## The file has the look of a ConfigFile, but it is read here line by line: ConfigFile
## would build any object written in it, and the file cannot be trusted. Anything
## unexpected in it counts as if there was no file, except for a step that is no longer
## in the story, or more upgrades than it had given by then, which only lose the
## progress, and an unknown ending, which only loses the ending.

const PATH: String = "user://campaign.cfg"
const VERSION: int = 1
const HEADER: String = "[campaign]"
const UPGRADE_PREFIX: String = "upgrade_"
const MAX_BYTES: int = 4096
const MAX_DIGITS: int = 9

var path: String = PATH
## Once the story has been finished; a new game does not lock it again.
var is_endless_unlocked: bool = false
## Of the last story that was finished, for the next game; empty if none was.
var ending: StringName = &""

## {} if there is nothing to continue.
var _checkpoint: Dictionary = {}
var _levels: Dictionary = {}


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
		_checkpoint = campaign.checkpoint()
		_levels = upgrades.levels() if has_progress() else {}
	elif campaign.is_at_checkpoint() and campaign.checkpoint() != _checkpoint:
		_checkpoint = campaign.checkpoint()
		_levels = upgrades.levels()
	else:
		return
	save_file()


## Puts both back at the latest checkpoint, or at the start if there is none (false).
func resume(campaign: CampaignModel, upgrades: UpgradeModel) -> bool:
	var is_valid: bool = campaign.restore(_checkpoint, ending)
	return upgrades.restore(_levels if is_valid else {}) and is_valid


func load_file() -> void:
	is_endless_unlocked = false
	ending = &""
	_checkpoint = {}
	_levels = {}
	var values: Dictionary = _read()
	if values.get("version") is not int or values["version"] != VERSION \
			or values.get("endless_unlocked") is not bool or values.get("step") is not String \
			or values.get("ending") is not String:
		return
	var levels: Dictionary = {}
	for id: StringName in UpgradeModel.IDS:
		levels[id] = values.get(UPGRADE_PREFIX + id)
	if values.size() != 4 + levels.size() or not UpgradeModel.new().restore(levels):
		return
	# A StringName, like the checkpoints of the model: record() compares them.
	var checkpoint: Dictionary = {"step": StringName(values["step"] as String)}
	var campaign: CampaignModel = CampaignModel.new()
	is_endless_unlocked = values["endless_unlocked"]
	if StringName(values["ending"] as String) in campaign.endings():
		ending = StringName(values["ending"] as String)
	var taken: int = 0
	for amount: int in levels.values():
		taken += amount
	if campaign.restore(checkpoint, ending) and taken <= campaign.upgrades_before():
		_checkpoint = checkpoint
		_levels = levels


func save_file() -> void:
	var lines: PackedStringArray = [HEADER, "version=%d" % VERSION,
			"endless_unlocked=%s" % is_endless_unlocked, "ending=\"%s\"" % ending,
			"step=\"%s\"" % _checkpoint.get("step", "")]
	for id: StringName in UpgradeModel.IDS:
		lines.append("%s%s=%d" % [UPGRADE_PREFIX, id, _levels.get(id, 0)])
	var text: String = "\n".join(lines) + "\n"
	# Android may close the app halfway, so the old file stays until the new one is whole.
	var unfinished: String = path + ".tmp"
	var error: Error = _store(unfinished, text)
	# On a full disk every call succeeds, and the file is cut short.
	if error == OK and FileAccess.get_file_as_string(unfinished) != text:
		error = ERR_FILE_CANT_WRITE
	if error == OK:
		error = DirAccess.rename_absolute(unfinished, path)
	if error != OK:
		if FileAccess.file_exists(unfinished):
			DirAccess.remove_absolute(unfinished)
		push_warning("Could not save the campaign: %s" % error_string(error))


## Apart, so that the tests can make it fail.
func _store(to: String, text: String) -> Error:
	var file: FileAccess = FileAccess.open(to, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(text)
	file.close()
	return OK


## The values of the file, only numbers, booleans and plain names; {} if there is
## anything else in it.
func _read() -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		return {}
	var bytes: PackedByteArray = file.get_buffer(file.get_length())
	for byte: int in bytes:
		if byte >= 127 or (byte < 32 and byte != 10 and byte != 13):
			return {}
	var lines: PackedStringArray = bytes.get_string_from_ascii().replace("\r", "").split("\n", false)
	if lines.is_empty() or lines[0] != HEADER:
		return {}
	var values: Dictionary = {}
	for line: String in lines.slice(1):
		var key: String = line.get_slice("=", 0)
		var value: Variant = _scalar(line.trim_prefix(key + "="))
		if value == null or values.has(key):
			return {}
		values[key] = value
	return values


## null if it is not a number, a boolean or a plain name in quotes.
func _scalar(text: String) -> Variant:
	if text == "true" or text == "false":
		return text == "true"
	if text.is_valid_int() and text.length() <= MAX_DIGITS:
		return text.to_int()
	var inside: String = text.trim_prefix("\"").trim_suffix("\"")
	if text == "\"%s\"" % inside and (inside.is_empty() or inside.is_valid_ascii_identifier()):
		return inside
	return null

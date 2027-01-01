class_name CompanionMemory
extends RefCounted
## What the companion remembers from one game to the next: how often each thing has happened, and the bond.
##
## The file cannot be trusted: see LineFile. Anything unexpected in it counts as if there was no file, and then it is kept
## apart before the first save: see SafeFile.keep().

const PATH: String = "user://companion.cfg"
const VERSION: int = 1
const HEADER: String = "[companion]"
## down: a kind of enemy, or rain or overload, ended a run. visited: a place. heeded and alone: they did what there is to
## show in a place, after it showed it or without it. told: its name, and they had the time to read it.
const COUNTED: Array[StringName] = [&"down", &"visited", &"heeded", &"alone", &"told"]
## What ends a run besides the kinds that the rules of the companion know.
const OTHER_ENDS: Array[StringName] = [&"guardian", &"rain", &"overload"]
## Of each thing that is counted.
const MOST: int = 99
## The bond is written as a whole number, from 0 to this.
const WHOLE_BOND: int = 10000

var path: String = PATH
var runs: int = 0
## From 0 to 1.
var bond: float = 0.0

## By "what_id", as in the file.
var _counts: Dictionary[StringName, int] = {}
## There is something that is not on the disk yet.
var _is_new: bool = false
## What is on the disk was understood or written here, so it can be written over.
var _is_file_known: bool = false


func note_run() -> void:
	runs = mini(runs + 1, MOST)
	_is_new = true


## One more. Ignores a name that could not be read back.
func note(what: StringName, id: StringName) -> void:
	if what in COUNTED and String(id).is_valid_ascii_identifier():
		_counts[_key(what, id)] = mini(count(what, id) + 1, MOST)
		_is_new = true


func count(what: StringName, id: StringName) -> int:
	return _counts.get(_key(what, id), 0)


## The bond, which never goes down.
func grow(amount: float) -> void:
	if amount > 0.0 and is_finite(amount):
		bond = minf(bond + amount, 1.0)
		_is_new = true


func load_file() -> void:
	var values: Dictionary = _read(SafeFile.find(path))
	_is_file_known = not values.is_empty()
	_is_new = false
	runs = values.get("runs", 0)
	bond = float(values.get("bond", 0)) / WHOLE_BOND
	_counts.clear()
	for key: String in values:
		var what: StringName = _what(key)
		if what.is_empty():
			continue
		if _is_known(what, StringName(key.trim_prefix("%s_" % what))):
			_counts[StringName(key)] = values[key]
		else:
			# With many of them, what it would write could not be read back.
			_is_new = true


## Only if there is something new.
func save_file() -> void:
	if not _is_new:
		return
	_is_new = false
	var lines: PackedStringArray = [HEADER, "version=%d" % VERSION, "runs=%d" % runs, "bond=%d" % roundi(bond * WHOLE_BOND)]
	for key: StringName in _counts:
		lines.append("%s=%d" % [key, _counts[key]])
	var text: String = "\n".join(lines) + "\n"
	# One that is too long would not be read again.
	var error: Error = OK if text.length() <= LineFile.MAX_BYTES else ERR_FILE_CANT_WRITE
	if error == OK and not _is_file_known:
		error = SafeFile.keep(path, _is_understood)
	if error == OK:
		error = SafeFile.save(path, text)
		_is_file_known = _is_file_known or error == OK
	if error != OK:
		push_warning("Could not save the companion: %s" % error_string(error))


static func _key(what: StringName, id: StringName) -> StringName:
	return StringName("%s_%s" % [what, id])


## If there is such a thing in the game. Only of what is read: see Companion for what is noted.
static func _is_known(what: StringName, id: StringName) -> bool:
	match what:
		&"down":
			return CompanionRules.FIELDS["kinds"].has(String(id)) or id in OTHER_ENDS
		&"told":
			return id == Companion.NAME
	return Place.resolve(id) == id or id == Companion.DOOR


## Which of COUNTED a key of the file is of; empty if of none.
static func _what(key: String) -> StringName:
	for what: StringName in COUNTED:
		if key.begins_with("%s_" % what) and key.trim_prefix("%s_" % what).is_valid_ascii_identifier():
			return what
	return &""


## The values of a file; {} if it is not one of these.
static func _read(file: String) -> Dictionary:
	var values: Dictionary = LineFile.read(file, HEADER)
	if values.get("version") is not int or values["version"] != VERSION:
		return {}
	for key: String in values:
		if key == "version":
			continue
		var most: int = WHOLE_BOND if key == "bond" else MOST if key == "runs" or not _what(key).is_empty() else -1
		if values[key] is not int or values[key] < 0 or values[key] > most:
			return {}
	return values


static func _is_understood(file: String) -> bool:
	return not _read(file).is_empty()

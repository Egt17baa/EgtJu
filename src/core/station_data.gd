class_name StationData
extends RefCounted
## What the station remembers from one game to the next: how many times each place has been
## powered. It is only to be seen, never an advantage.
##
## The file cannot be trusted: see LineFile. Anything unexpected in it counts as if there was
## no file, and then it is kept apart before the first save: see SafeFile.keep().

const PATH: String = "user://station.cfg"
const VERSION: int = 1
const HEADER: String = "[station]"
const RESTORED_PREFIX: String = "restored_"
const MOST_RESTORED: int = 3

var path: String = PATH

## Of the places that have been powered.
var _restored: Dictionary[StringName, int] = {}
## What is on the disk was understood or written here, so it can be written over.
var _is_file_known: bool = false


## From 0 to MOST_RESTORED.
func restored(place: StringName) -> int:
	return _restored.get(place, 0)


## Saved at once. Ignores a name that could not be read back.
func note_powered(place: StringName) -> void:
	if String(place).is_valid_ascii_identifier() and restored(place) < MOST_RESTORED:
		_restored[place] = restored(place) + 1
		_save_file()


func load_file() -> void:
	_restored.clear()
	var values: Dictionary = _read(SafeFile.find(path))
	_is_file_known = not values.is_empty()
	values.erase("version")
	for key: String in values:
		_restored[StringName(key.trim_prefix(RESTORED_PREFIX))] = values[key]


func _save_file() -> void:
	var lines: PackedStringArray = [HEADER, "version=%d" % VERSION]
	for place: StringName in _restored:
		lines.append("%s%s=%d" % [RESTORED_PREFIX, place, _restored[place]])
	var text: String = "\n".join(lines) + "\n"
	# One that is too long would not be read again.
	var error: Error = OK if text.length() <= LineFile.MAX_BYTES else ERR_FILE_CANT_WRITE
	if error == OK and not _is_file_known:
		error = SafeFile.keep(path, _is_understood)
	if error == OK:
		error = SafeFile.save(path, text)
		_is_file_known = _is_file_known or error == OK
	if error != OK:
		push_warning("Could not save the station: %s" % error_string(error))


## The values of a file; {} if it is not one of these.
func _read(file: String) -> Dictionary:
	var values: Dictionary = LineFile.read(file, HEADER)
	if values.get("version") is not int or values["version"] != VERSION:
		return {}
	for key: String in values:
		if key == "version":
			continue
		if not key.begins_with(RESTORED_PREFIX) or not key.trim_prefix(RESTORED_PREFIX).is_valid_ascii_identifier() \
				or values[key] is not int or values[key] < 0 or values[key] > MOST_RESTORED:
			return {}
	return values


func _is_understood(file: String) -> bool:
	return not _read(file).is_empty()

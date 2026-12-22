class_name SafeFile
extends RefCounted
## Files that a player could lose or somebody could change: a save that fails leaves the
## previous one, and reading one never runs anything.


## store writes the text; another one lets the tests make it fail.
static func save(path: String, text: String, write: Callable = store) -> Error:
	# Android may close the app halfway, so the old file stays until the new one is whole.
	var unfinished: String = path + ".tmp"
	var error: Error = write.call(unfinished, text)
	# On a full disk every call succeeds, and the file is cut short.
	if error == OK and FileAccess.get_file_as_string(unfinished) != text:
		error = ERR_FILE_CANT_WRITE
	if error == OK:
		error = DirAccess.rename_absolute(unfinished, path)
	if error != OK and FileAccess.file_exists(unfinished):
		DirAccess.remove_absolute(unfinished)
	return error


static func store(to: String, text: String) -> Error:
	var file: FileAccess = FileAccess.open(to, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(text)
	file.close()
	return OK


## Empty if it is missing or broken. ConfigFile builds whatever object the text asks for,
## with its code, and all the ways to ask need a parenthesis: numbers and booleans do not.
static func read_config(path: String) -> ConfigFile:
	var config: ConfigFile = ConfigFile.new()
	if FileAccess.file_exists(path):
		var text: String = FileAccess.get_file_as_string(path)
		if text.contains("(") or config.parse(text) != OK:
			config.clear()
	return config

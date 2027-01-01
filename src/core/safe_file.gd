class_name SafeFile
extends RefCounted
## Files that a player could lose or somebody could change: a save that fails leaves the
## previous one, and reading one never runs anything.


## store writes the text and move puts it in its place; others let the tests make them fail.
static func save(path: String, text: String, write: Callable = store,
		move: Callable = DirAccess.rename_absolute) -> Error:
	# Android may close the app halfway, so the old file stays until the new one is whole.
	var unfinished: String = path + ".tmp"
	if not FileAccess.file_exists(path) and FileAccess.file_exists(unfinished):
		# The only copy, from a move that failed: not to be written over.
		DirAccess.rename_absolute(unfinished, path)
	var error: Error = write.call(unfinished, text)
	# On a full disk every call succeeds, and the file is cut short.
	if error == OK and FileAccess.get_file_as_string(unfinished) != text:
		error = ERR_FILE_CANT_WRITE
	if error == OK:
		error = move.call(unfinished, path)
		# Windows removes the old one first: then this is the only copy left.
		if error != OK and not FileAccess.file_exists(path):
			return error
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


## To call before writing over a file that may be of a newer version, or broken: it stays
## as path.old. One there that is understood is never written over. is_understood takes the
## path of a file. If it cannot be kept it says so, and then it must not be written over.
static func keep(path: String, is_understood: Callable) -> Error:
	var copy: String = find(path)
	var kept: String = path + ".old"
	if not FileAccess.file_exists(copy) or is_understood.call(copy) \
			or (FileAccess.file_exists(kept) and is_understood.call(kept)):
		return OK
	# Not moved: if the save after this fails, the file is still where it was.
	var error: Error = DirAccess.copy_absolute(copy, kept)
	if error == OK and FileAccess.get_md5(kept) != FileAccess.get_md5(copy):
		error = ERR_FILE_CANT_WRITE
	return error


## Where the latest whole copy is.
static func find(path: String) -> String:
	return path if FileAccess.file_exists(path) else path + ".tmp"


## Empty if it is missing or broken. ConfigFile builds whatever object the text asks for,
## with its code, and all the ways to ask need a parenthesis: numbers and booleans do not.
static func read_config(path: String) -> ConfigFile:
	var config: ConfigFile = ConfigFile.new()
	var copy: String = find(path)
	if FileAccess.file_exists(copy):
		var text: String = FileAccess.get_file_as_string(copy)
		if text.contains("(") or config.parse(text) != OK:
			config.clear()
	return config

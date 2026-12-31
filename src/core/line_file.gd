class_name LineFile
extends RefCounted
## Reads the files that say how a game goes: a header and then a key=value on each line.
##
## They have the look of a ConfigFile, but are read here line by line: ConfigFile would
## build any object written in them, and they cannot be trusted.

const MAX_BYTES: int = 4096
const MAX_DIGITS: int = 9


## The values of the file, only numbers, booleans and plain names; {} if there is
## anything else in it. A value that is none of them, in a key that starts with loose, is
## false: it only loses itself.
static func read(path: String, header: String, loose: String = "") -> Dictionary:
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
	if lines.is_empty() or lines[0] != header:
		return {}
	var values: Dictionary = {}
	for line: String in lines.slice(1):
		var key: String = line.get_slice("=", 0)
		var value: Variant = _scalar(line.trim_prefix(key + "="))
		if value == null and not loose.is_empty() and key.begins_with(loose):
			value = false
		if value == null or values.has(key):
			return {}
		values[key] = value
	return values


## The values as the given version writes them; {} if there is no way to it. Each of the
## migrations takes the values of its version and returns those of the next one.
static func migrate(values: Dictionary, version: int, migrations: Dictionary[int, Callable]) -> Dictionary:
	if values.get("version") is not int:
		return {}
	var at: int = values["version"]
	while at < version:
		if not migrations.has(at):
			return {}
		values = migrations[at].call(values)
		at += 1
		values["version"] = at
	return values if at == version else {}


## null if it is not a number, a boolean or a plain name in quotes.
static func _scalar(text: String) -> Variant:
	if text == "true" or text == "false":
		return text == "true"
	if text.is_valid_int() and text.length() <= MAX_DIGITS:
		return text.to_int()
	var inside: String = text.trim_prefix("\"").trim_suffix("\"")
	if text == "\"%s\"" % inside and (inside.is_empty() or inside.is_valid_ascii_identifier()):
		return inside
	return null

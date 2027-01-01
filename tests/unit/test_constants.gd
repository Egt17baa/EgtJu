extends TestCase
## In a constant, Godot 4.8 leaves the packed lists that are inside another one as plain arrays, and
## whoever asks for one element of them reads whatever is in the memory there: see HangarWorks._spots.

const FOLDERS: PackedStringArray = ["res://src", "res://tools"]


func test_no_constant_has_packed_lists_inside() -> void:
	var wrong: RegEx = RegEx.create_from_string("(?m)^\\s*const\\s+\\w+\\s*:\\s*(Array|Dictionary)\\[[^=\\n]*Packed\\w+Array")
	check(wrong.search("const A: Array[PackedVector3Array] = []") != null, "the search does not find a list")
	check(wrong.search("const A: Dictionary[int, PackedFloat32Array] = {}") != null, "the search does not find a dictionary")
	check(wrong.search("const A: PackedFloat32Array = []") == null, "the search finds what is right")
	var read: int = 0
	for folder: String in FOLDERS:
		read += _search(folder, wrong)
	check(read > 50, "only %d files were read" % read)


func _search(folder: String, wrong: RegEx) -> int:
	var read: int = 0
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension() != "gd":
			continue
		read += 1
		var found: RegExMatch = wrong.search(FileAccess.get_file_as_string(folder.path_join(file)))
		check(found == null, "%s: %s" % [file, found.get_string() if found != null else ""])
	for inner: String in DirAccess.get_directories_at(folder):
		read += _search(folder.path_join(inner), wrong)
	return read

extends TestCase
## The credits of the game and THIRD_PARTY_LICENSES.txt against what is in assets/.

const ASSETS: String = "res://assets"
const OWN: String = "vortice"
## What each folder holds, with the name that its authors gave it.
const NAMES: Dictionary[String, Array] = {
	"godot_tps_demo": ["Juan Linietsky", "Fernando Miguel Calabró", "Christian Fernando Perucchi", "GameTextures.com", "CC-BY 3.0"],
	"polyhaven": ["Mateusz Sadek", "Michał Wiśniewski", "Galo Benivegna", "Jorge Camacho", "Serhii Khromov", "Ulan Cabanilla",
			"James Ray Cock", "Riley Queen", "Greg Zaal", "Rico Cilliers", "Jenelle van Heerden", "Dario Barresi", "CC0 1.0"],
	"ambientcg": ["Lennart Demes", "CC0 1.0"],
	"chakra_petch": ["Chakra Petch", "Cadson Demak", "SIL Open Font License 1.1"],
	"quaternius": ["Quaternius", "Modular SciFi MegaKit", "CC0 1.0"],
}


func test_every_folder_of_others_is_credited() -> void:
	var shown: String = _shown()
	var notices: String = FileAccess.get_file_as_string("res://THIRD_PARTY_LICENSES.txt")
	var folders: PackedStringArray = DirAccess.get_directories_at(ASSETS)
	check(folders.size() >= 2, "there are folders")
	for folder: String in folders:
		if folder == OWN:
			continue
		check(NAMES.has(folder), "%s: a new folder needs its credits" % folder)
		var source: String = _read(folder, "SOURCE.txt")
		for text: String in NAMES.get(folder, []) as Array:
			check(shown.contains(text), "%s: %s in the credits" % [folder, text])
			check(source.replace("\n", " ").contains(text.replace("CC-BY 3.0", "creativecommons.org/licenses/by/3.0")), "%s: %s in its source" % [folder, text])
		check(shown.contains(_origin(source)), "%s: where it comes from" % folder)
		for file: String in ["SOURCE.txt", "LICENSE"] as Array[String]:
			var text: String = _read(folder, file)
			check(not text.is_empty() and notices.contains(text), "%s/%s in the notices: run tools/third_party_licenses.gd" % [folder, file])


## Nothing is credited that is not in the game.
func test_every_origin_in_the_credits_is_in_the_assets() -> void:
	var origins: PackedStringArray = []
	for folder: String in DirAccess.get_directories_at(ASSETS):
		origins.append(_origin(_read(folder, "SOURCE.txt")))
	var found: int = 0
	for line: String in _shown().split("\n"):
		if line.begins_with("Origen: "):
			found += 1
			check(line.trim_prefix("Origen: ") in origins, line)
	check(found >= 2, "the origins are shown")
	check(not _shown().contains("Essentials"), "that kit is not used")


func _shown() -> String:
	var lines: PackedStringArray = []
	for section: Array in Credits.SECTIONS:
		lines.append_array(PackedStringArray(section))
	return "\n".join(lines)


## "From https://..., commit ..." in a SOURCE.txt.
func _origin(source: String) -> String:
	for line: String in source.split("\n"):
		if line.begins_with("From https://"):
			return line.trim_prefix("From ").get_slice(",", 0).strip_edges().trim_suffix(".")
	return "nowhere"


func _read(folder: String, file: String) -> String:
	return FileAccess.get_file_as_string(ASSETS.path_join(folder).path_join(file)).strip_edges()

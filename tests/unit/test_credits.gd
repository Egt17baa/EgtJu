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
	"voices": ["ElevenLabs", "Maite - Bubbly and Impish", "Itziar - Husky and Easygoing", "Martin Osborne - Polished and Intense",
			"Vera - Cultura Guide", "Juanjo - Warm & Elegant Ads", "Manu", "Daniel - Young & Incredibly Natural",
			"Gaspar - Raspy, Grumpy Spanish Man", "Engracia - Sassy and Theatrical", "Almudena - Warm, Calm Storyteller",
			"Kaito Renji - Anime Hero", "Jessica - Playful, Bright, Warm", "Ann Hawes - Genuine, Clean, Stately",
			"Vincent - Cinematic Documentary", "Alice - Clear, Engaging Educator", "Daniel - The Gruff Old British Wizard",
			"Poom - Neutral, Warm, Calm", "Max - Nerd", "Joseph Ortman - Deep and Raspy", "Dolly - Southern Hospitality",
			"Jasmine Midnight - Tender Storyteller", "Sheldon - Quirky, Clever, Enthusiastic"],
	"quaternius": ["Quaternius", "Modular SciFi MegaKit", "CC0 1.0"],
}


func test_every_folder_of_others_is_credited() -> void:
	var notices: String = FileAccess.get_file_as_string("res://THIRD_PARTY_LICENSES.txt")
	var folders: PackedStringArray = DirAccess.get_directories_at(ASSETS)
	check(folders.size() >= 2, "there are folders")
	for folder: String in folders:
		if folder == OWN:
			continue
		check(NAMES.has(folder), "%s: a new folder needs its credits" % folder)
		var source: String = _read(folder, "SOURCE.txt")
		for language: String in Texts.LANGUAGES:
			var shown: String = _shown(language)
			for text: String in NAMES.get(folder, []) as Array:
				check(shown.contains(text), "%s: %s in the credits, %s" % [folder, text, language])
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
	for language: String in Texts.LANGUAGES:
		var found: int = 0
		var word: String = "Origen: " if language == "es" else "Source: "
		for line: String in _shown(language).split("\n"):
			if line.begins_with(word):
				found += 1
				check(line.trim_prefix(word) in origins, line)
		check(found >= 2, "the origins are shown")
		check(not _shown(language).contains("Essentials"), "that kit is not used")


func test_the_voices_say_how_they_were_made() -> void:
	check(_shown("es").contains("Voces hechas con IA de ElevenLabs"), "in Spanish")
	check(_shown("en").contains("Voices made with AI by ElevenLabs"), "in English")
	check(_read("voices", "LICENSE").contains("not under the GNU AGPL-3.0"), "and that they are not as the code")


func _shown(language: String) -> String:
	var texts: Dictionary = Texts.read(Texts.PATH % language)
	var lines: PackedStringArray = []
	for section: String in Credits.SECTIONS:
		lines.append(texts["credits.%s" % section])
		lines.append(texts["credits.%s_text" % section])
	return "\n".join(lines)


## "From https://..., commit ..." in a SOURCE.txt.
func _origin(source: String) -> String:
	for line: String in source.split("\n"):
		if line.begins_with("From https://"):
			return line.trim_prefix("From ").get_slice(",", 0).strip_edges().trim_suffix(".")
	return "nowhere"


func _read(folder: String, file: String) -> String:
	return FileAccess.get_file_as_string(ASSETS.path_join(folder).path_join(file)).strip_edges()

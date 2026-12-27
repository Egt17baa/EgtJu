extends TestCase
## The texts in both languages, and that none is written in the code.

const SOURCES: String = "res://src"
## Words that a text would have, and that are none in English.
const SPANISH: String = "\\b(el|los|las|una|del|que|con|por|para|está|tu|sus|al|es|muy|pero|sin|más|esta|este|solo|nueva|" \
		+ "oleada|volver|salir|sí|modo|siguiente|cerrar|abrir|jugar|partida|nivel|manos|mejora|vida|puerta|enemigos?)\\b"
## Where a text is for whoever makes the game: nobody who plays sees it.
const FOR_US: Array[String] = ["push_error(", "push_warning(", "print(", "printerr(", "assert("]
const ONLY_FOR_US: Array[String] = ["res://src/core/story_check.gd", "res://src/levels/showcase.gd"]
## None of them is to be read: the vowels that Speech looks for, and the names of a language, two fonts and a key.
const NOT_TEXTS: Array[String] = ["á", "é", "í", "ó", "ú", "es", "Consolas", "Courier New", "Tab"]
## Ready for the places of the endless mode and for the plate of the rock, which other branches bring. Once they are in,
## this goes.
const TO_COME: Array[String] = ["endless.way", "endless.next_zone", "place.reactor", "place.cargo_deck", "place.hangar", "place.plate"]


func test_both_files_have_the_same_keys_and_the_same_names_to_fill_in() -> void:
	var spanish: Dictionary = Texts.read(Texts.PATH % "es")
	var english: Dictionary = Texts.read(Texts.PATH % "en")
	check(spanish.size() > 150, "there are texts")
	for missing: Array in [[spanish, english, "en"], [english, spanish, "es"]] as Array[Array]:
		for key: String in missing[0]:
			check((missing[1] as Dictionary).has(key), "%s is not in %s" % [key, missing[2]])
	for key: String in spanish:
		if english.has(key):
			check(not (spanish[key] as String).strip_edges().is_empty() and not (english[key] as String).strip_edges().is_empty(), "%s is empty" % key)
			check_eq(_names(english[key]), _names(spanish[key]), key)
			check_eq((english[key] as String).count("\n"), (spanish[key] as String).count("\n"), "%s: lines" % key)


func test_nothing_is_left_in_spanish() -> void:
	var english: Dictionary = Texts.read(Texts.PATH % "en")
	var spanish: RegEx = RegEx.create_from_string("(?i)[áéíúñ¿¡«»]|%s" % SPANISH)
	for key: String in english:
		if key in ["language.setting", "language.es", "hud.delete_key"] or key.begins_with("credits."):
			continue
		check(spanish.search(english[key]) == null, "%s: %s" % [key, english[key]])


## The English story has the shape of the Spanish one, and the same phrase is always the same phrase.
func test_the_english_story_only_changes_the_texts() -> void:
	var said: Dictionary[String, String] = {}
	_compare(Texts.read(Texts.STORY_PATH % "es"), Texts.read(Texts.STORY_PATH % "en"), "", said)
	check(said.size() > 450, "%d texts" % said.size())


## If something of another branch brings a text of its own, this says where it is: it goes to
## data/texts_es.json and data/texts_en.json, and only its key stays in the code.
func test_the_code_has_no_texts() -> void:
	var found: PackedStringArray = []
	var files: PackedStringArray = _files(SOURCES)
	check(files.size() > 100, "it reads the code")
	for path: String in files:
		if path not in ONLY_FOR_US:
			_look_for_texts(path, FileAccess.get_file_as_string(path), found)
	check(found.is_empty(), "written in the code:\n%s" % "\n".join(found))


func test_that_search_finds_them() -> void:
	for line: String in ["add_button(\"Volver\", go)", "x.text = \"¡Doble!\"", "present(\"Un texto\", \"OLEADA %d\" % 3)", "const A: String = \"Elige tu camino\"",
			"text = \"Get out of the way\"", "return \"SIN LÍMITE\"", "say(\"abre la puerta\")", "x.text = \"Vida: %d\" % 3"] as Array[String]:
		var found: PackedStringArray = []
		_look_for_texts("x", line, found)
		check(not found.is_empty(), line)
	for line: String in ["## Se llama \"Volver\"", "add_button(\"common.back\", go) # Volver", "push_error(\"Could not do it\")", "x.name = \"Solids\"",
			"play(&\"door\")", "get_node(^\"UI/Hud\")", "\"%s · %s\" % [a, b]"] as Array[String]:
		var found: PackedStringArray = []
		_look_for_texts("x", line, found)
		check(found.is_empty(), "%s: %s" % [line, found])


## Every key that the code names is there, and every one that is there is used.
func test_the_keys_of_the_code_exist() -> void:
	var texts: Dictionary = Texts.read(Texts.PATH % "es")
	var code: String = ""
	for path: String in _files(SOURCES):
		code += FileAccess.get_file_as_string(path)
	var groups: Dictionary[String, bool] = {}
	for key: String in texts:
		groups[key.get_slice(".", 0)] = true
	for one: RegExMatch in RegEx.create_from_string("\"((%s)\\.[a-z_]+)\"" % "|".join(groups.keys())).search_all(code):
		check(texts.has(one.get_string(1)), "%s is in no file" % one.get_string(1))
	# These are put together: "upgrade.%s", "credits.%s_text", "language.%s", "%s_note".
	for key: String in texts:
		check(code.contains("\"%s\"" % key) or key.get_slice(".", 0) in ["upgrade", "credits", "language"]
				or code.contains("\"%s\"" % key.trim_suffix("_note")) or key in TO_COME, "nobody uses %s" % key)


func test_the_fonts_have_every_letter() -> void:
	var letters: Dictionary[String, bool] = {}
	for language: String in Texts.LANGUAGES:
		for path: String in [Texts.PATH, Texts.STORY_PATH] as Array[String]:
			for letter: String in _all_of(Texts.read(path % language)):
				letters[letter] = true
				letters[letter.to_upper()] = true
	letters.erase("\n")
	for letter: String in ["ñ", "¿", "¡", "Á", "\"", "'", "—", "…"] as Array[String]:
		check(letters.has(letter), "%s is among them" % letter)
	for letter: String in letters:
		for font: Font in [NeonTheme.MEDIUM, NeonTheme.SEMIBOLD, NeonTheme.BOLD] as Array[Font]:
			# The arrow is only in the numbers of the upgrades, and comes from the other font.
			var has_it: bool = font.has_char(letter.unicode_at(0)) or letter == "→" and NeonTheme.get_theme().default_font.has_char(letter.unicode_at(0))
			check(has_it, "'%s' is not in %s" % [letter, font.resource_path.get_file()])


func test_the_language_of_the_settings() -> void:
	check_eq(SettingsData.new().language, "es", "Spanish, whatever the system speaks")
	check_eq(SettingsData.from_dict({"volume": 0.3}).language, "es", "with a file of before")
	for odd: Variant in ["fr", "", 3, null, true]:
		check_eq(SettingsData.from_dict({"language": odd}).language, "es", str(odd))
	var data: SettingsData = SettingsData.new()
	data.language = "en"
	check_eq(SettingsData.from_dict(data.to_dict()).language, "en")


func test_it_speaks_both() -> void:
	var before: SettingsData = Settings.data
	Settings.data = SettingsData.new()
	Settings.apply()
	var label: Label = Label.new()
	tree.root.add_child(label)
	label.text = "common.back"
	var story: DialogueScript = DialogueScript.load_default()
	var greeting: String = "Buenos días, VEGA-7. Soy ECO. Digamos que soy la asistente de la estación."
	var width: float = label.get_minimum_size().x
	check_eq(Texts.of("common.back"), "Volver")
	check_eq(Texts.of(story.chapter_title(1)), "Despertar")
	check_eq(Texts.of("menu.endless_record", {"level": "Medio", "points": 7}), "Récord en Medio: 7")
	check_eq(UpgradeText.numbers(&"wide_magnet", 0), "Imán 10 m → 12,5 m")
	Settings.data.language = "en"
	Settings.apply()
	check_eq(Texts.of("common.back"), "Back")
	check(label.get_minimum_size().x < width, "what is on the screen changes by itself")
	check(Texts.of(greeting).begins_with("Good morning, VEGA-7."), "the story too")
	check_eq(Texts.of(story.speaker_name(&"sentinel")), "SENTINEL")
	check_eq(UpgradeText.numbers(&"wide_magnet", 0), "Magnet 10 m → 12.5 m")
	check_eq(Score.motif_for(&"eco", greeting), &"motif", "it is still that greeting")
	label.free()
	Settings.data = before
	Settings.apply()


func _names(text: String) -> PackedStringArray:
	var names: PackedStringArray = []
	for one: RegExMatch in RegEx.create_from_string("\\{[^}]*\\}|%[a-z]").search_all(text):
		names.append(one.get_string())
	names.sort()
	return names


func _all_of(value: Variant) -> String:
	if value is Dictionary:
		return "".join(PackedStringArray((value as Dictionary).values().map(_all_of)))
	if value is Array:
		return "".join(PackedStringArray((value as Array).map(_all_of)))
	return value if value is String else ""


func _compare(one: Variant, other: Variant, place: String, said: Dictionary[String, String]) -> void:
	if typeof(one) != typeof(other):
		check(false, "%s: is something else" % place)
	elif one is Dictionary:
		check_eq((other as Dictionary).keys(), (one as Dictionary).keys(), place)
		for key: String in one as Dictionary:
			if (other as Dictionary).has(key):
				_compare(one[key], other[key], "%s/%s" % [place, key], said)
	elif one is Array:
		check_eq((other as Array).size(), (one as Array).size(), place)
		for i: int in mini((one as Array).size(), (other as Array).size()):
			var its: String = str(i)
			if one[i] is Dictionary:
				its = (one[i] as Dictionary).get("id", its)
			_compare(one[i], other[i], "%s/%s" % [place, its], said)
	elif one is String and _is_read(place):
		check_eq(other, said.get(one, other), "%s: «%s» is said in two ways" % [place, one])
		check(not (other as String).is_empty(), "%s is empty" % place)
		said[one] = other
	else:
		check_eq(other, one, place)


## The rest are names: of steps, shots, places and moments.
func _is_read(place: String) -> bool:
	return place.begins_with("/speakers/") or place.get_file() in ["text", "touch", "desktop", "touch_swapped", "one_finger", "one_hand", "keys_left",
			"keys_right", "done", "intro", "hint", "prompt", "title", "back_text", "back_hint", "home_text", "home_hint", "name", "endless"]


func _files(dir: String) -> PackedStringArray:
	var files: PackedStringArray = []
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".gd"):
			files.append(dir.path_join(file))
	for inside: String in DirAccess.get_directories_at(dir):
		files.append_array(_files(dir.path_join(inside)))
	return files


## What is to be read has letters that English has not, words in Spanish, more than one word, a word next to a
## number, or is a word with a capital given to something that shows it.
func _look_for_texts(path: String, code: String, found: PackedStringArray) -> void:
	var strings: RegEx = RegEx.create_from_string("([&^$]?)\"((?:[^\"\\\\]|\\\\.)*)\"|#.*")
	var foreign: RegEx = RegEx.create_from_string("(?i)[áéíóúüñ¿¡«]|%s" % SPANISH)
	var phrase: RegEx = RegEx.create_from_string("[A-Za-z]{2,}[,.:]? [a-zA-Z]|^\\s*[A-Z][a-z]+[:!?.]|^[A-Z][A-Za-z]* ?[%{]")
	var one_word: RegEx = RegEx.create_from_string("^[A-Z][A-Za-z]+$")
	var takes_text: RegEx = RegEx.create_from_string("(\\.text = |label\\(|title\\(|add_text\\(|add_button\\(|set_note\\(|announce\\(|present\\(|NeonButton\\.new\\()[^\"]*$")
	var number: int = 0
	for line: String in code.split("\n"):
		number += 1
		if FOR_US.any(func(call: String) -> bool: return line.contains(call)):
			continue
		for one: RegExMatch in strings.search_all(line):
			var text: String = one.get_string(2)
			if text.is_empty() or not one.get_string(1).is_empty() or text in NOT_TEXTS or text.begins_with("res://") or text.begins_with("user://") \
					or text.begins_with("#define ") or text.begins_with("unshaded, "):
				continue
			if foreign.search(text) != null or phrase.search(text) != null \
					or (one_word.search(text) != null and takes_text.search(line.left(one.get_start())) != null):
				found.append("%s:%d: \"%s\"" % [path, number, text])

extends SceneTree
## Writes THIRD_PARTY_LICENSES.txt from the notices that the engine carries.
## Run it again when the version of Godot changes:
##   godot --headless --path . -s res://tools/third_party_licenses.gd

const OUT: String = "res://THIRD_PARTY_LICENSES.txt"
const RULE: String = "\n\n================================================================================\n"
## Added by the Android export template, so the engine does not list them.
const ANDROID_LIBRARIES: String = """The Android package also includes these libraries, under the Apache License 2.0
(its text is at the end, as "Apache-2.0"):

- AndroidX (https://developer.android.com/jetpack/androidx)
  Copyright The Android Open Source Project
- Kotlin standard library and kotlinx.coroutines (https://kotlinlang.org)
  Copyright JetBrains s.r.o. and Kotlin Programming Language contributors"""


func _initialize() -> void:
	var parts: PackedStringArray = []
	parts.append("Third-party software in Vórtice\n\nVórtice itself is under the GNU AGPL-3.0, see LICENSE."
			+ "\nIt runs on Godot Engine %s (https://godotengine.org)," % Engine.get_version_info()["string"]
			+ "\nunder the license that follows. After it come the components of the engine and"
			+ "\nthe full text of their licenses. Not every component is in every package.")
	parts.append("Godot Engine\n\n" + Engine.get_license_text().strip_edges())
	parts.append(ANDROID_LIBRARIES)
	var components: PackedStringArray = ["Components of the engine"]
	for component: Dictionary in Engine.get_copyright_info():
		var text: String = component["name"]
		for part: Dictionary in component["parts"]:
			text += "\n  Files: %s" % ", ".join(PackedStringArray(part["files"]))
			for owner: String in part["copyright"]:
				text += "\n  Copyright %s" % owner
			text += "\n  License: %s" % part["license"]
		components.append(text)
	parts.append("\n\n".join(components))
	var licenses: Dictionary = Engine.get_license_info()
	for id: String in licenses:
		parts.append("License: %s\n\n%s" % [id, (licenses[id] as String).strip_edges()])

	var file: FileAccess = FileAccess.open(OUT, FileAccess.WRITE)
	if file == null:
		push_error("Could not write %s: %s" % [OUT, error_string(FileAccess.get_open_error())])
		quit(1)
		return
	file.store_string(RULE.join(parts) + "\n")
	file.close()
	quit()

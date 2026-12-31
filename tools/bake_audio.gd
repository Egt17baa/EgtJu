extends SceneTree
## Writes the sounds that Synth makes to assets/vortice/audio, where the game takes them
## from. Run it by hand when something in tools/synth changes, and import afterwards:
##   godot --headless --path . -s res://tools/bake_audio.gd
##   godot --headless --path . --import

const OUT: String = "res://assets/vortice/audio"
## QOA, a fifth of the size. The usual end of a loop, -1, would leave the last sample out.
## With the right one, Godot 4.8 plays the sample that comes after it once per turn, which
## is heard as a click: so the file of a loop goes on with a bit of its beginning.
const IMPORT: String = """[remap]

importer="wav"
type="AudioStreamWAV"

[params]

edit/loop_mode=%d
edit/loop_begin=%d
edit/loop_end=%d
compress/mode=2
"""
## In bytes.
const EXTRA: int = 64
## The compression starts from nothing, and gets the first samples of a pure sound wrong:
## these begin with a bit of their end, which is not repeated. In samples.
const LEAD: int = 100
const PURE: Array[StringName] = [&"pad_echo", &"pad_home", &"bed_air", &"swell_air", &"bed_glass", &"swell_glass",
		&"bed_magnet", &"swell_magnet", &"mach_hum", &"mach_pipe"]
const NO_LOOP: int = 1
const FORWARD: int = 2


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	for file: String in DirAccess.get_files_at(OUT):
		if not Synth.SECONDS.has(StringName(file.get_slice(".", 0))):
			DirAccess.remove_absolute(OUT.path_join(file))
	for kind: StringName in Synth.SECONDS:
		var path: String = OUT.path_join(kind + ".wav")
		var wav: AudioStreamWAV = Synth.render(kind)
		var lead: int = LEAD if kind in PURE else 0
		if kind in Synth.LOOPS:
			wav.data = wav.data.slice(wav.data.size() - lead * 2) + wav.data + wav.data.slice(0, EXTRA)
		var error: Error = wav.save_to_wav(path)
		if error != OK:
			push_error("Could not write %s: %s" % [path, error_string(error)])
			quit(1)
			return
		_write_import(path + ".import", IMPORT % ([FORWARD, lead, lead + wav.loop_end] if kind in Synth.LOOPS else [NO_LOOP, 0, -1]))
	quit()


## Keeps the identifier of the one that is there.
func _write_import(path: String, text: String) -> void:
	var old: ConfigFile = ConfigFile.new()
	if old.load(path) == OK:
		text = text.replace("[params]", "uid=\"%s\"\n\n[params]" % old.get_value("remap", "uid")).replace("\n\nuid", "\nuid")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)

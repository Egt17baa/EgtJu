extends TestCase
## How the textures of what is solid come into the game. One whose settings get lost (a file that changes its name without its .import is enough)
## looks the same in a picture that is taken near, but it shimmers from far away and takes four times the memory of the graphics card.

const FOLDER: String = "res://assets"
const BAKED: PackedStringArray = ["res://assets/vortice/characters", "res://assets/vortice/places", "res://assets/vortice/props"]
const KINDS: PackedStringArray = ["png", "jpg", "jpeg", "webp", "hdr", "exr", "tga"]
## Painted as they are, and seen always large: the compression would leave steps in them. They still need their smaller copies.
const PLAIN: PackedStringArray = ["floor_flow*", "floor_light*", "story_floor_flow*", "story_floor_light*", "surroundings*"]
## Some colors side by side: a smaller copy would mix them.
const PALETTES: String = "palette_*"
const PALETTE_HEIGHT: int = 8
const COMPRESSED: int = 2
const NORMAL_MAP: int = 1


func test_the_textures_are_compressed_and_have_their_smaller_copies() -> void:
	var files: PackedStringArray = _textures_in(FOLDER)
	check(files.size() > 150, "they are found: %d" % files.size())
	for path: String in files:
		var title: String = path.get_file()
		if title.match(PALETTES):
			check((load(path) as Texture2D).get_height() <= PALETTE_HEIGHT, "%s is only a palette" % path)
			continue
		var settings: ConfigFile = _settings_of(path)
		check(settings.get_value("params", "mipmaps/generate", false), "%s has its smaller copies" % path)
		if not Array(PLAIN).any(func(plain: String) -> bool: return title.match(plain)):
			check_eq(settings.get_value("params", "compress/mode", 0), COMPRESSED, "%s is compressed" % path)


func test_the_reliefs_come_in_as_reliefs_and_nothing_else_does() -> void:
	for path: String in _textures_in(FOLDER):
		var is_relief: bool = path.get_basename().ends_with("_normal")
		check_eq(_settings_of(path).get_value("params", "compress/normal_map", 0) == NORMAL_MAP, is_relief, "%s: a relief" % path)


## The alpha of what we bake says something else than how clear they are, and Godot would paint over the color where it is zero.
func test_nothing_is_painted_over_where_the_alpha_is_zero() -> void:
	for folder: String in BAKED:
		for path: String in _textures_in(folder):
			check(not _settings_of(path).get_value("params", "process/fix_alpha_border", true), "%s stays as it was made" % path)


func _settings_of(path: String) -> ConfigFile:
	var settings: ConfigFile = ConfigFile.new()
	check_eq(settings.load(path + ".import"), OK, "%s has its settings" % path)
	return settings


func _textures_in(folder: String) -> PackedStringArray:
	var found: PackedStringArray = []
	for title: String in DirAccess.get_files_at(folder):
		if title.get_extension().to_lower() in KINDS:
			found.append(folder.path_join(title))
	for inner: String in DirAccess.get_directories_at(folder):
		found.append_array(_textures_in(folder.path_join(inner)))
	return found

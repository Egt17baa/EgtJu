class_name LanguageButton
extends NeonButton
## The language, with both in sight, each one written in itself: whoever cannot read the menu
## finds theirs. Wherever it is pressed, it changes to the other one.

const UNCHOSEN: Color = Color(NeonTheme.DIM_TEXT, 0.7)
const GAP: int = 26

var _names: Dictionary[String, Label] = {}
var _row: HBoxContainer = HBoxContainer.new()


## title: what it is, to the left of them, if it does not go alone.
func _init(title: String = "", kind: StringName = &"") -> void:
	super("", kind)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override(&"separation", GAP)
	add_child(_row)
	_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_row.offset_left = SIDE
	_row.offset_right = -SIDE
	if not title.is_empty():
		var label: Label = NeonTheme.label(title, 28)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_add(label)
	for language: String in Texts.LANGUAGES:
		_names[language] = NeonTheme.title("language.%s" % language, 24)
		_add(_names[language])


func _ready() -> void:
	custom_minimum_size.x = _row.get_combined_minimum_size().x + SIDE * 2.0
	pressed.connect(_change)
	Settings.changed.connect(_show_language)
	_show_language()


func _change() -> void:
	Settings.data.language = Texts.LANGUAGES[(Texts.LANGUAGES.find(Settings.data.language) + 1) % Texts.LANGUAGES.size()]
	Settings.apply()


func _show_language() -> void:
	for language: String in _names:
		_names[language].add_theme_color_override(&"font_color",
				NeonTheme.CYAN if language == Settings.data.language else UNCHOSEN)


func _add(label: Label) -> void:
	label.size_flags_vertical = Control.SIZE_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_row.add_child(label)

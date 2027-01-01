class_name ComfortMenu
extends OptionsMenu
## What makes the game easier on the eyes and on the stomach, inside the settings.

var mode_button: NeonButton
var flashes_button: NeonButton
var view_button: NeonButton
var breaks_button: NeonButton
var read_button: NeonButton
var notice: NoticeMenu = NoticeMenu.new()

var _mode_text: Label
var _flashes_text: Label
var _view_text: Label
var _breaks_text: Label


func _ready() -> void:
	super()
	add_title("settings.comfort", 40)
	mode_button = add_button("", _toggle_mode)
	_mode_text = _name_row(mode_button, "comfort.mode")
	add_text("comfort.help", 22, NeonTheme.DIM_TEXT)
	var pair: HBoxContainer = _add_pair()
	flashes_button = _add_half(pair, _toggle_flashes)
	_flashes_text = _name_row(flashes_button, "settings.flashes")
	view_button = _add_half(pair, _next_view)
	_view_text = _name_row(view_button, "comfort.view")
	_share_row(flashes_button, view_button)
	breaks_button = add_button("", _next_break)
	_breaks_text = _name_row(breaks_button, "comfort.breaks")
	var last: HBoxContainer = _add_pair()
	read_button = _add_half(last, func() -> void: open_submenu(notice))
	_name_row(read_button, "comfort.read").text = "»"
	notice.only_reads = true
	add_submenu(notice, read_button)
	var back: NeonButton = _add_half(last, go_back)
	back.theme_type_variation = NeonButton.PRIMARY
	back.text = "common.back"
	_share_row(read_button, back)
	for whole: NeonButton in [mode_button, breaks_button] as Array[NeonButton]:
		# As wide as the rows of two.
		whole.size_flags_horizontal = Control.SIZE_FILL
	_show_values()


func _show_values() -> void:
	var data: SettingsData = Settings.data
	_mode_text.text = _yes(data.comfort)
	_flashes_text.text = _yes(data.reduce_flashes)
	_view_text.text = Texts.of("comfort.degrees", {"amount": data.view_degrees})
	_breaks_text.text = Texts.of("comfort.minutes", {"amount": data.break_minutes}) if data.break_minutes > 0 else "comfort.never"


func _toggle_mode() -> void:
	Settings.data.set_comfort(not Settings.data.comfort)
	_apply()


func _toggle_flashes() -> void:
	Settings.data.reduce_flashes = not Settings.data.reduce_flashes
	_apply()


func _next_view() -> void:
	Settings.data.view_degrees = _after(SettingsData.VIEWS, Settings.data.view_degrees)
	_apply()


func _next_break() -> void:
	Settings.data.break_minutes = _after(SettingsData.BREAKS, Settings.data.break_minutes)
	_apply()


static func _after(values: Array[int], value: int) -> int:
	return values[(values.find(value) + 1) % values.size()]

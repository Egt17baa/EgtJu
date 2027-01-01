class_name ScreenMenu
extends OptionsMenu
## The settings about the screen and how hard the device works, inside the others.

const FRAMES_NOTES: Array[String] = ["settings.frames_30", "settings.frames_60", "settings.frames_120"]

## These two, only on a computer.
var full_button: NeonButton
var limit_button: NeonButton
## Only on a phone, instead of them.
var frames_button: NeonButton
var resolution_button: NeonButton

var _full_text: Label
var _limit_text: Label
var _frames_text: Label
var _resolution_text: Label


func _ready() -> void:
	super()
	add_title("settings.screen", 40)
	if Settings.is_pc:
		full_button = add_button("", _toggle_full)
		_full_text = _name_row(full_button, "screen.full")
		limit_button = add_button("", _next_limit)
		_limit_text = _name_row(limit_button, "screen.frame_limit")
	else:
		frames_button = add_button("", _next_frames)
		_frames_text = _name_row(frames_button, "")
	resolution_button = add_button("", _toggle_resolution)
	_resolution_text = _name_row(resolution_button, "screen.auto_resolution")
	add_text("screen.help" if Settings.is_pc else "screen.help_phone", 22, NeonTheme.DIM_TEXT)
	add_button("common.back", go_back, NeonButton.PRIMARY)
	_show_values()
	# F11 changes it too.
	Settings.changed.connect(_show_values)


func _show_values() -> void:
	var data: SettingsData = Settings.data
	_resolution_text.text = _yes(data.auto_resolution if Settings.is_pc else data.phone_resolution)
	if frames_button != null:
		_show_frames()
		return
	_full_text.text = _yes(data.full_screen)
	_limit_text.text = str(data.frame_limit) if data.frame_limit > 0 else "screen.no_limit"


## Never one that the screen of this phone does not have.
func _show_frames() -> void:
	var frames: int = _frames()
	var note: String = FRAMES_NOTES[FramePace.PHONE_LIMITS.find(frames)]
	if frames == FramePace.DEFAULT and not Settings.phone.is_fast():
		note = Texts.of("settings.frames_screen", {"amount": Settings.phone.peak()})
	elif Settings.is_slowed_down():
		note = "settings.frames_slowed"
	frames_button.set_note("settings.frames", note)
	_frames_text.text = str(frames)


func _frames() -> int:
	var frames: int = Settings.data.frame_limit
	return frames if frames in _frame_limits() else FramePace.DEFAULT


func _frame_limits() -> Array[int]:
	return FramePace.PHONE_LIMITS.slice(0, 3 if Settings.phone.is_fast() else 2)


func _next_frames() -> void:
	var limits: Array[int] = _frame_limits()
	Settings.data.frame_limit = limits[(limits.find(_frames()) + 1) % limits.size()]
	_apply()


func _toggle_full() -> void:
	Settings.data.full_screen = not Settings.data.full_screen
	_apply()


func _next_limit() -> void:
	Settings.data.frame_limit = FramePace.LIMITS[(FramePace.LIMITS.find(Settings.data.frame_limit) + 1) % FramePace.LIMITS.size()]
	_apply()


func _toggle_resolution() -> void:
	if Settings.is_pc:
		Settings.data.auto_resolution = not Settings.data.auto_resolution
	else:
		Settings.data.phone_resolution = not Settings.data.phone_resolution
	_apply()

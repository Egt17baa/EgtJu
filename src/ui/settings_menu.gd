class_name SettingsMenu
extends OptionsMenu
## The settings, opened from another menu.

const QUALITIES: Array[String] = ["settings.quality_low", "settings.quality_medium", "settings.quality_high"]
const FRAMES_NOTES: Array[String] = ["settings.frames_30", "settings.frames_60", "settings.frames_120"]
const HALF_NAME_WIDTH: float = 128.0
## While the volume moves, the sample starts again this often.
const SAMPLE_SECONDS: float = 0.15

## The run of the endless mode that is going on keeps the level with which it began.
static var is_level_fixed: bool = false

var language_button: LanguageButton
var difficulty_button: NeonButton
var quality_button: NeonButton
## Only on a computer, where it shares the row of the quality.
var screen_menu: ScreenMenu
var screen_button: NeonButton
## Only on a phone, in the same place.
var frames_button: NeonButton
var flashes_button: NeonButton
var controls_menu: ControlsMenu = ControlsMenu.new()
var controls_button: NeonButton
var meter_menu: MeterMenu = MeterMenu.new()
## Next to the one that goes back: there is no height left for rows of their own.
var meter_button: NeonButton
var companion_button: NeonButton
var volume_slider: NeonSlider
var music_slider: NeonSlider
var voice_slider: NeonSlider

var _difficulty_text: Label
var _quality_text: Label
var _frames_text: Label
var _flashes_text: Label
var _companion_text: Label
var _volume_text: Label
## Lets the volume be heard, also when the game is paused.
var _sample: AudioStreamPlayer = AudioStreamPlayer.new()


func _ready() -> void:
	super()
	_add_language()
	difficulty_button = add_button("", _next_difficulty)
	_difficulty_text = _name_row(difficulty_button, "")
	# The row of the language is wider than the others.
	difficulty_button.size_flags_horizontal = Control.SIZE_FILL
	if Settings.is_pc:
		_add_screen()
	else:
		_add_frames()
	_quality_text = _name_row(quality_button, "settings.quality")
	var pair: HBoxContainer = _add_pair()
	flashes_button = _add_half(pair, _toggle_flashes)
	_flashes_text = _name_row(flashes_button, "settings.flashes")
	controls_button = _add_half(pair, func() -> void: open_submenu(controls_menu))
	_name_row(controls_button, "settings.controls").text = "»"
	_share_row(flashes_button, controls_button)
	_share_row(quality_button, screen_button if screen_button != null else frames_button)
	add_submenu(controls_menu, controls_button)
	volume_slider = NeonSlider.new()
	_volume_text = _add_slider(volume_slider, "settings.volume")
	var row: HBoxContainer = HBoxContainer.new()
	row.custom_minimum_size = Vector2(ROW_WIDTH, NeonTheme.TOUCH_SIZE)
	column.add_child(row)
	music_slider = _add_half_slider(row, "settings.music")
	voice_slider = _add_half_slider(row, "settings.voices")
	var last: HBoxContainer = _add_pair()
	meter_button = _add_half(last, func() -> void: open_submenu(meter_menu))
	_name_row(meter_button, "settings.meter").text = "»"
	add_submenu(meter_menu, meter_button)
	companion_button = _add_half(last, _toggle_companion)
	_companion_text = _name_row(companion_button, "settings.companion")
	var back: NeonButton = _add_half(last, go_back)
	back.theme_type_variation = NeonButton.PRIMARY
	back.text = "common.back"
	_share_row(meter_button, companion_button)
	_share_row(companion_button, back)
	_sample.volume_db = -8.0
	add_child(_sample)
	_show_values()
	volume_slider.value_changed.connect(_on_volume_changed)
	music_slider.value_changed.connect(_on_music_changed)
	voice_slider.value_changed.connect(_on_voice_changed)


## First of all, next to the title: there is no height left for a row of its own.
func _add_language() -> void:
	var pair: HBoxContainer = _add_pair()
	pair.add_theme_constant_override(&"separation", GAP_OF_ROWS * 3)
	var title: Label = add_title("common.settings", 34)
	title.reparent(pair)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	language_button = LanguageButton.new("language.setting")
	pair.add_child(language_button)
	register(language_button, _show_values)


## Side by side, or the screen would not be tall enough.
func _add_pair() -> HBoxContainer:
	var pair: HBoxContainer = HBoxContainer.new()
	pair.add_theme_constant_override(&"separation", GAP_OF_ROWS)
	column.add_child(pair)
	return pair


func _share_row(left: NeonButton, right: NeonButton) -> void:
	left.custom_minimum_size.x = 0.0
	right.custom_minimum_size.x = 0.0
	left.focus_neighbor_right = left.get_path_to(right)
	right.focus_neighbor_left = right.get_path_to(left)


func _add_screen() -> void:
	var pair: HBoxContainer = _add_pair()
	quality_button = _add_half(pair, _next_quality)
	screen_menu = ScreenMenu.new()
	screen_button = _add_half(pair, func() -> void: open_submenu(screen_menu))
	_name_row(screen_button, "settings.screen").text = "»"
	add_submenu(screen_menu, screen_button)


func _add_frames() -> void:
	var pair: HBoxContainer = _add_pair()
	quality_button = _add_half(pair, _next_quality)
	frames_button = _add_half(pair, _next_frames)
	_frames_text = _name_row(frames_button, "")


## Two of them share a row, without a number: all of it has to fit on a phone.
func _add_half_slider(row: HBoxContainer, text: String) -> NeonSlider:
	row.add_child(_slider_name(text, HALF_NAME_WIDTH))
	var slider: NeonSlider = NeonSlider.new()
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)
	return slider


func _show_values() -> void:
	var data: SettingsData = Settings.data
	difficulty_button.set_note("settings.difficulty", "settings.difficulty_fixed" if is_level_fixed
			else "settings.difficulty_when")
	difficulty_button.set_locked(is_level_fixed)
	_difficulty_text.text = Difficulty.NAMES[data.difficulty]
	_difficulty_text.modulate.a = 0.6 if is_level_fixed else 1.0
	_quality_text.text = QUALITIES[data.quality]
	_flashes_text.text = _yes(data.reduce_flashes)
	_companion_text.text = _yes(data.companion)
	if frames_button != null:
		_show_frames()
	_volume_text.text = _percent(data.volume)
	volume_slider.set_value_no_signal(data.volume)
	music_slider.set_value_no_signal(data.music_volume)
	voice_slider.set_value_no_signal(data.voice_volume)


## The difficulty is above, but one press too many would change it.
func open() -> void:
	super()
	_focus(quality_button)


func _next_difficulty() -> void:
	Settings.data.difficulty = (Settings.data.difficulty + 1) % Difficulty.NAMES.size()
	_apply()


func _next_quality() -> void:
	Settings.data.quality = (Settings.data.quality + 1) % QUALITIES.size()
	_apply()


## Never one that the screen of this phone does not have.
func _show_frames() -> void:
	var frames: int = _frames()
	var is_all: bool = frames == FramePace.DEFAULT and not Settings.phone.is_fast()
	frames_button.set_note("settings.frames", Texts.of("settings.frames_screen", {"amount": Settings.phone.peak()}) if is_all
			else FRAMES_NOTES[FramePace.PHONE_LIMITS.find(frames)])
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


func _toggle_flashes() -> void:
	Settings.data.reduce_flashes = not Settings.data.reduce_flashes
	_apply()


func _toggle_companion() -> void:
	Settings.data.companion = not Settings.data.companion
	_apply()


func _on_volume_changed(value: float) -> void:
	Settings.data.volume = value
	_apply()
	_play_sample(&"absorb", &"Master")


func _on_music_changed(value: float) -> void:
	Settings.data.music_volume = value
	_apply()
	_play_sample(&"motif", AudioMix.MUSIC)


func _on_voice_changed(value: float) -> void:
	Settings.data.voice_volume = value
	_apply()
	_play_sample(&"voice_eco", AudioMix.VOICE)


func _play_sample(kind: StringName, bus: StringName) -> void:
	if not _sample.playing or _sample.get_playback_position() > SAMPLE_SECONDS:
		_sample.stream = AudioDirector.sound(kind)
		_sample.bus = bus
		_sample.play()

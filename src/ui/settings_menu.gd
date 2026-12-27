class_name SettingsMenu
extends OptionsMenu
## The settings, opened from another menu.

const QUALITIES: Array[String] = ["Baja", "Media", "Alta"]
const HALF_NAME_WIDTH: float = 128.0
## While the volume moves, the sample starts again this often.
const SAMPLE_SECONDS: float = 0.15

## The run of the endless mode that is going on keeps the level with which it began.
static var is_level_fixed: bool = false

var difficulty_button: NeonButton
var quality_button: NeonButton
## Only on a computer, where it shares the row of the quality.
var screen_menu: ScreenMenu
var screen_button: NeonButton
var flashes_button: NeonButton
var controls_menu: ControlsMenu = ControlsMenu.new()
var controls_button: NeonButton
var volume_slider: NeonSlider
var music_slider: NeonSlider
var voice_slider: NeonSlider

var _difficulty_text: Label
var _quality_text: Label
var _flashes_text: Label
var _volume_text: Label
## Lets the volume be heard, also when the game is paused.
var _sample: AudioStreamPlayer = AudioStreamPlayer.new()


func _ready() -> void:
	super()
	add_title("Ajustes", 40)
	difficulty_button = add_button("", _next_difficulty)
	_difficulty_text = _name_row(difficulty_button, "")
	if Settings.is_pc:
		_add_screen()
	else:
		quality_button = add_button("", _next_quality)
	_quality_text = _name_row(quality_button, "Calidad gráfica")
	var pair: HBoxContainer = _add_pair()
	flashes_button = _add_half(pair, _toggle_flashes)
	_flashes_text = _name_row(flashes_button, "Reducir destellos")
	controls_button = _add_half(pair, func() -> void: open_submenu(controls_menu))
	_name_row(controls_button, "Controles").text = "»"
	_share_row(flashes_button, controls_button)
	if screen_button != null:
		_share_row(quality_button, screen_button)
	add_submenu(controls_menu, controls_button)
	volume_slider = NeonSlider.new()
	_volume_text = _add_slider(volume_slider, "Volumen")
	var row: HBoxContainer = HBoxContainer.new()
	row.custom_minimum_size = Vector2(ROW_WIDTH, NeonTheme.TOUCH_SIZE)
	column.add_child(row)
	music_slider = _add_half_slider(row, "Música")
	voice_slider = _add_half_slider(row, "Voces")
	add_button("Volver", go_back, NeonButton.PRIMARY)
	_sample.volume_db = -8.0
	add_child(_sample)
	_show_values()
	volume_slider.value_changed.connect(_on_volume_changed)
	music_slider.value_changed.connect(_on_music_changed)
	voice_slider.value_changed.connect(_on_voice_changed)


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
	_name_row(screen_button, "Pantalla").text = "»"
	add_submenu(screen_menu, screen_button)


## Two of them share a row, without a number: all of it has to fit on a phone.
func _add_half_slider(row: HBoxContainer, text: String) -> NeonSlider:
	var title: Label = NeonTheme.label("   " + text, 28)
	title.custom_minimum_size.x = HALF_NAME_WIDTH
	row.add_child(title)
	var slider: NeonSlider = NeonSlider.new()
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)
	return slider


func _show_values() -> void:
	var data: SettingsData = Settings.data
	difficulty_button.set_note("Dificultad", "No cambia hasta que acabe la partida" if is_level_fixed
			else "Desde el próximo combate o intento")
	difficulty_button.set_locked(is_level_fixed)
	_difficulty_text.text = Difficulty.NAMES[data.difficulty].to_upper()
	_difficulty_text.modulate.a = 0.6 if is_level_fixed else 1.0
	_quality_text.text = QUALITIES[data.quality].to_upper()
	_flashes_text.text = _yes(data.reduce_flashes)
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


func _toggle_flashes() -> void:
	Settings.data.reduce_flashes = not Settings.data.reduce_flashes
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

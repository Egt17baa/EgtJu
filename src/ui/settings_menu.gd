class_name SettingsMenu
extends Menu
## The settings, opened from another menu. Everything takes effect at once, with
## the game in view behind.

signal closed

const QUALITIES: Array[String] = ["Baja", "Media", "Alta"]
const ROW_WIDTH: float = 720.0
const NAME_WIDTH: float = 250.0
const VALUE_WIDTH: float = 100.0
const HALF_NAME_WIDTH: float = 128.0
## While the volume moves, the sample starts again this often.
const SAMPLE_SECONDS: float = 0.15

var quality_button: NeonButton
var flashes_button: NeonButton
var sensitivity_slider: NeonSlider
var volume_slider: NeonSlider
var music_slider: NeonSlider
var voice_slider: NeonSlider

var _quality_text: Label
var _flashes_text: Label
var _sensitivity_text: Label
var _volume_text: Label
## Lets the volume be heard, also when the game is paused.
var _sample: AudioStreamPlayer = AudioStreamPlayer.new()


func _ready() -> void:
	super()
	closes_with_b = true
	column.add_theme_constant_override(&"separation", 8)
	add_title("Ajustes", 40)
	quality_button = add_button("", _next_quality)
	_quality_text = _name_row(quality_button, "Calidad gráfica")
	flashes_button = add_button("", _toggle_flashes)
	_flashes_text = _name_row(flashes_button, "Reducir destellos")
	sensitivity_slider = NeonSlider.new(SettingsData.MIN_SENSITIVITY, SettingsData.MAX_SENSITIVITY)
	_sensitivity_text = _add_slider(sensitivity_slider, "Sensibilidad")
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
	sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	volume_slider.value_changed.connect(_on_volume_changed)
	music_slider.value_changed.connect(_on_music_changed)
	voice_slider.value_changed.connect(_on_voice_changed)


## The menu below has already darkened the game.
func _draw() -> void:
	pass


func open() -> void:
	_show_values()
	super()


func go_back() -> void:
	close()
	closed.emit()


## The name to the left and the value, which is returned, to the right.
func _name_row(button: NeonButton, text: String) -> Label:
	button.custom_minimum_size.x = ROW_WIDTH
	var value: Label = NeonTheme.title("", 26, NeonTheme.CYAN)
	for label: Label in [NeonTheme.label(text, 28), value] as Array[Label]:
		button.add_child(label)
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		label.offset_left = NeonButton.SIDE
		label.offset_right = -NeonButton.SIDE
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return value


func _add_slider(slider: NeonSlider, text: String) -> Label:
	var row: HBoxContainer = HBoxContainer.new()
	row.custom_minimum_size = Vector2(ROW_WIDTH, NeonTheme.TOUCH_SIZE)
	column.add_child(row)
	var title: Label = NeonTheme.label("   " + text, 28)
	title.custom_minimum_size.x = NAME_WIDTH
	row.add_child(title)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)
	var value: Label = NeonTheme.title("", 26, NeonTheme.CYAN)
	value.custom_minimum_size.x = VALUE_WIDTH
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	return value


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
	_quality_text.text = QUALITIES[data.quality].to_upper()
	_flashes_text.text = "SÍ" if data.reduce_flashes else "NO"
	_sensitivity_text.text = "%d %%" % roundi(data.sensitivity * 100.0)
	_volume_text.text = "%d %%" % roundi(data.volume * 100.0)
	sensitivity_slider.set_value_no_signal(data.sensitivity)
	volume_slider.set_value_no_signal(data.volume)
	music_slider.set_value_no_signal(data.music_volume)
	voice_slider.set_value_no_signal(data.voice_volume)


func _next_quality() -> void:
	Settings.data.quality = (Settings.data.quality + 1) % QUALITIES.size()
	_apply()


func _toggle_flashes() -> void:
	Settings.data.reduce_flashes = not Settings.data.reduce_flashes
	_apply()


func _on_sensitivity_changed(value: float) -> void:
	Settings.data.sensitivity = value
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


func _apply() -> void:
	Settings.apply()
	_show_values()

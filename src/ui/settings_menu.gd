class_name SettingsMenu
extends Menu
## The settings, opened from another menu. Everything takes effect at once, with
## the game in view behind.

signal closed

const QUALITIES: Array[String] = ["Baja", "Media", "Alta"]
const ROW_WIDTH: float = 520.0
## While the volume moves, the sample starts again this often.
const SAMPLE_SECONDS: float = 0.15

var quality_button: NeonButton
var flashes_button: NeonButton
var sensitivity_slider: NeonSlider
var volume_slider: NeonSlider

var _sensitivity_text: Label
var _volume_text: Label
## Lets the volume be heard, also when the game is paused.
var _sample: AudioStreamPlayer = AudioStreamPlayer.new()


func _ready() -> void:
	super()
	column.add_theme_constant_override(&"separation", 10)
	add_text("AJUSTES", 50, NeonTheme.CYAN)
	quality_button = add_button("", _next_quality)
	flashes_button = add_button("", _toggle_flashes)
	for button: NeonButton in buttons:
		button.custom_minimum_size.x = ROW_WIDTH
	_sensitivity_text = add_text("", 26)
	sensitivity_slider = _add_slider(SettingsData.MIN_SENSITIVITY, SettingsData.MAX_SENSITIVITY)
	_volume_text = add_text("", 26)
	volume_slider = _add_slider(0.0, 1.0)
	add_button("Volver", go_back)
	_sample.volume_db = -8.0
	add_child(_sample)
	_show_values()
	sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	volume_slider.value_changed.connect(_on_volume_changed)


## The menu below has already darkened the game.
func _draw() -> void:
	pass


func _input(event: InputEvent) -> void:
	# The B button of a gamepad. Esc and the back button of Android come from Main.
	if is_visible_in_tree() and event.is_action_pressed(&"ui_cancel") and not event.is_action(&"pause"):
		get_viewport().set_input_as_handled()
		go_back()


func open() -> void:
	_show_values()
	super()


func go_back() -> void:
	close()
	closed.emit()


func _add_slider(least: float, most: float) -> NeonSlider:
	var slider: NeonSlider = NeonSlider.new(least, most, 0.1)
	slider.custom_minimum_size.x = ROW_WIDTH
	column.add_child(slider)
	return slider


func _show_values() -> void:
	var data: SettingsData = Settings.data
	quality_button.text = "Calidad: %s" % QUALITIES[data.quality]
	flashes_button.text = "Reducir destellos: %s" % ("Sí" if data.reduce_flashes else "No")
	_sensitivity_text.text = "Sensibilidad: %d %%" % roundi(data.sensitivity * 100.0)
	_volume_text.text = "Volumen: %d %%" % roundi(data.volume * 100.0)
	sensitivity_slider.set_value_no_signal(data.sensitivity)
	volume_slider.set_value_no_signal(data.volume)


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
	if not _sample.playing or _sample.get_playback_position() > SAMPLE_SECONDS:
		_sample.stream = AudioDirector.sound(&"absorb")
		_sample.play()


func _apply() -> void:
	Settings.apply()
	_show_values()

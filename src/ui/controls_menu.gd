class_name ControlsMenu
extends OptionsMenu
## The settings about the controls, inside the others. It only shows what makes a
## difference with what the player has in their hands.

## By SettingsData.Hands: on the screen, and with keys.
const HANDS: Array[String] = ["Dos manos", "Solo izquierda", "Solo derecha", "Un dedo"]
const HANDS_WITH_KEYS: Array[String] = ["Con ratón", "Solo izquierda", "Solo derecha", "Solo teclado"]
const TOUCH_TEXT: String = "Arrastra un dedo para moverte y da un toque corto para lanzar.\n"
const LEFT_TEXT: String = "WASD para moverte y espacio para lanzar. Esc es la pausa.\n"
const RIGHT_TEXT: String = "Flechas para moverte e Intro para lanzar. Retroceso es la pausa.\n"
const KEYS_TEXT: String = "WASD o flechas para moverte y espacio o Intro para lanzar. Esc es la pausa.\n"
const SAMPLE_MILLISECONDS: int = 60
const REST_TEXT: String = "La vista gira y el guante absorbe por sí solos."

## If the game is played on the screen: then there are buttons on it.
static var has_touch: bool = false
## Of the phone, for so many milliseconds.
static var vibrate: Callable = func(milliseconds: int) -> void: Input.vibrate_handheld(milliseconds)

var hands_button: NeonButton
var auto_button: NeonButton
var size_slider: NeonSlider = NeonSlider.new(SettingsData.MIN_BUTTON_SCALE, SettingsData.MAX_BUTTON_SCALE)
var sides_button: NeonButton
var vibration_button: NeonButton
var sensitivity_slider: NeonSlider = NeonSlider.new(SettingsData.MIN_SENSITIVITY, SettingsData.MAX_SENSITIVITY)

var _hands_text: Label
var _auto_text: Label
var _size_text: Label
var _sides_text: Label
var _vibration_text: Label
var _sensitivity_text: Label
var _help: Label


func _ready() -> void:
	super()
	add_title("Controles", 40)
	hands_button = add_button("", _next_hands)
	_hands_text = _name_row(hands_button, "Manos")
	auto_button = add_button("", _toggle_auto)
	_auto_text = _name_row(auto_button, "Lanzamiento automático")
	_size_text = _add_slider(size_slider, "Botones")
	# Side by side, or the screen would not be tall enough.
	var pair: HBoxContainer = HBoxContainer.new()
	pair.add_theme_constant_override(&"separation", GAP_OF_ROWS)
	column.add_child(pair)
	sides_button = _add_half(pair, _toggle_sides)
	_sides_text = _name_row(sides_button, "Cambiar lados")
	vibration_button = _add_half(pair, _toggle_vibration)
	_vibration_text = _name_row(vibration_button, "Vibración")
	for half: NeonButton in [sides_button, vibration_button] as Array[NeonButton]:
		half.custom_minimum_size.x = 0.0
	_sensitivity_text = _add_slider(sensitivity_slider, "Sensibilidad")
	_help = add_text("", 22, NeonTheme.DIM_TEXT)
	add_button("Volver", go_back, NeonButton.PRIMARY)
	_show_values()
	size_slider.value_changed.connect(_on_size_changed)
	sensitivity_slider.value_changed.connect(_on_sensitivity_changed)


func _show_values() -> void:
	var data: SettingsData = Settings.data
	var has_both: bool = not data.is_one_handed()
	_hands_text.text = (HANDS if has_touch else HANDS_WITH_KEYS)[data.hands].to_upper()
	_auto_text.text = _yes(data.auto_launch)
	_size_text.text = _percent(data.button_scale)
	_sides_text.text = _yes(data.swap_sides)
	_vibration_text.text = _yes(data.vibration)
	_sensitivity_text.text = _percent(data.sensitivity)
	size_slider.set_value_no_signal(data.button_scale)
	sensitivity_slider.set_value_no_signal(data.sensitivity)
	(size_slider.get_parent() as Control).visible = has_touch and has_both
	sides_button.visible = has_touch and has_both
	vibration_button.visible = has_touch
	(vibration_button.get_parent() as Control).visible = has_touch
	(sensitivity_slider.get_parent() as Control).visible = has_both
	_help.visible = not has_both
	if has_both:
		return
	if has_touch:
		_help.text = TOUCH_TEXT + REST_TEXT
	else:
		_help.text = {SettingsData.Hands.LEFT: LEFT_TEXT, SettingsData.Hands.RIGHT: RIGHT_TEXT,
				SettingsData.Hands.KEYS: KEYS_TEXT}[data.hands] + REST_TEXT


## Turning it on gives a sample of it.
static func switch_vibration() -> void:
	Settings.data.vibration = not Settings.data.vibration
	Settings.apply()
	if Settings.data.vibration:
		vibrate.call(SAMPLE_MILLISECONDS)


func _next_hands() -> void:
	# Two hands on the keys are nothing on a screen.
	Settings.data.hands = (Settings.data.hands + 1) % (SettingsData.Hands.KEYS if has_touch else HANDS.size())
	Settings.data.hands_asked = true
	_apply()


func _toggle_auto() -> void:
	Settings.data.auto_launch = not Settings.data.auto_launch
	_apply()


func _toggle_sides() -> void:
	Settings.data.swap_sides = not Settings.data.swap_sides
	_apply()


func _toggle_vibration() -> void:
	switch_vibration()
	_show_values()


func _on_size_changed(value: float) -> void:
	Settings.data.button_scale = value
	_apply()


func _on_sensitivity_changed(value: float) -> void:
	Settings.data.sensitivity = value
	_apply()

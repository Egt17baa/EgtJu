class_name ControlsMenu
extends OptionsMenu
## The settings about the controls, inside the others. It only shows what makes a
## difference with what the player has in their hands.

const HANDS: Array[String] = ["Dos manos", "Solo izquierda", "Solo derecha"]
const TOUCH_TEXT: String = "Arrastra un dedo para moverte y da un toque corto para lanzar.\n"
const LEFT_TEXT: String = "WASD para moverte y espacio para lanzar. Esc es la pausa.\n"
const RIGHT_TEXT: String = "Flechas para moverte e Intro para lanzar. Retroceso es la pausa.\n"
const REST_TEXT: String = "La vista gira y el guante absorbe por sí solos."

## If the game is played on the screen: then there are buttons on it.
static var has_touch: bool = false

var hands_button: NeonButton
var auto_button: NeonButton
var size_slider: NeonSlider = NeonSlider.new(SettingsData.MIN_BUTTON_SCALE, SettingsData.MAX_BUTTON_SCALE)
var sides_button: NeonButton
var sensitivity_slider: NeonSlider = NeonSlider.new(SettingsData.MIN_SENSITIVITY, SettingsData.MAX_SENSITIVITY)

var _hands_text: Label
var _auto_text: Label
var _size_text: Label
var _sides_text: Label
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
	sides_button = add_button("", _toggle_sides)
	_sides_text = _name_row(sides_button, "Intercambiar los lados")
	_sensitivity_text = _add_slider(sensitivity_slider, "Sensibilidad")
	_help = add_text("", 24, NeonTheme.DIM_TEXT)
	add_button("Volver", go_back, NeonButton.PRIMARY)
	_show_values()
	size_slider.value_changed.connect(_on_size_changed)
	sensitivity_slider.value_changed.connect(_on_sensitivity_changed)


func _show_values() -> void:
	var data: SettingsData = Settings.data
	var has_both: bool = not data.is_one_handed()
	_hands_text.text = HANDS[data.hands].to_upper()
	_auto_text.text = _yes(data.auto_launch)
	_size_text.text = _percent(data.button_scale)
	_sides_text.text = _yes(data.swap_sides)
	_sensitivity_text.text = _percent(data.sensitivity)
	size_slider.set_value_no_signal(data.button_scale)
	sensitivity_slider.set_value_no_signal(data.sensitivity)
	(size_slider.get_parent() as Control).visible = has_touch and has_both
	sides_button.visible = has_touch and has_both
	(sensitivity_slider.get_parent() as Control).visible = has_both
	_help.visible = not has_both
	_help.text = (TOUCH_TEXT if has_touch else LEFT_TEXT if data.hands == SettingsData.Hands.LEFT else RIGHT_TEXT) \
			+ REST_TEXT


func _next_hands() -> void:
	Settings.data.hands = (Settings.data.hands + 1) % HANDS.size()
	Settings.data.hands_asked = true
	_apply()


func _toggle_auto() -> void:
	Settings.data.auto_launch = not Settings.data.auto_launch
	_apply()


func _toggle_sides() -> void:
	Settings.data.swap_sides = not Settings.data.swap_sides
	_apply()


func _on_size_changed(value: float) -> void:
	Settings.data.button_scale = value
	_apply()


func _on_sensitivity_changed(value: float) -> void:
	Settings.data.sensitivity = value
	_apply()

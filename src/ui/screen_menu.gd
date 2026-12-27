class_name ScreenMenu
extends OptionsMenu
## The settings about the screen of a computer and how hard it works, inside the others.

var full_button: NeonButton
var limit_button: NeonButton
var resolution_button: NeonButton

var _full_text: Label
var _limit_text: Label
var _resolution_text: Label


func _ready() -> void:
	super()
	add_title("Pantalla", 40)
	full_button = add_button("", _toggle_full)
	_full_text = _name_row(full_button, "Pantalla completa")
	limit_button = add_button("", _next_limit)
	_limit_text = _name_row(limit_button, "Límite de fotogramas")
	resolution_button = add_button("", _toggle_resolution)
	_resolution_text = _name_row(resolution_button, "Resolución automática")
	add_text("Menos fotogramas: menos calor y más batería.\nLa resolución solo baja si el juego va lento.", 22, NeonTheme.DIM_TEXT)
	add_button("Volver", go_back, NeonButton.PRIMARY)
	_show_values()
	# F11 changes it too.
	Settings.changed.connect(_show_values)


func _show_values() -> void:
	_full_text.text = _yes(Settings.data.full_screen)
	var limit: int = Settings.data.frame_limit
	_limit_text.text = str(limit) if limit > 0 else "SIN LÍMITE"
	_resolution_text.text = _yes(Settings.data.auto_resolution)


func _toggle_full() -> void:
	Settings.data.full_screen = not Settings.data.full_screen
	_apply()


func _next_limit() -> void:
	Settings.data.frame_limit = FramePace.LIMITS[(FramePace.LIMITS.find(Settings.data.frame_limit) + 1) % FramePace.LIMITS.size()]
	_apply()


func _toggle_resolution() -> void:
	Settings.data.auto_resolution = not Settings.data.auto_resolution
	_apply()

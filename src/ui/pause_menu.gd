class_name PauseMenu
extends HubMenu
## Opens and closes with the pause of the session.

## Another go: the whole endless game, or from the last checkpoint of the campaign.
signal retry_pressed
signal menu_pressed
signal skip_pressed

@export var session: GameSession

var _title: Label
var _retry: NeonButton
var _skip: NeonButton


func _ready() -> void:
	super()
	_title = add_title("Pausa")
	add_button("Continuar", session.set_paused.bind(false), NeonButton.PRIMARY)
	_retry = add_button("Reiniciar", retry_pressed.emit)
	_skip = add_button("Saltar el entrenamiento", skip_pressed.emit)
	add_settings_button()
	add_button("Menú principal", menu_pressed.emit)
	for button: NeonButton in buttons:
		button.custom_minimum_size.x = 520.0
	if not OS.has_feature("mobile"):
		add_text("WASD mover  ·  Clic derecho absorber  ·  Clic izquierdo lanzar\n"
				+ "Mando: sticks, LT absorber y RT lanzar", 20, NeonTheme.DIM_TEXT)
	session.pause_changed.connect(_on_pause_changed)


## What can be done depends on what is going on.
func describe(place: String, can_retry: bool, can_skip: bool) -> void:
	_title.text = place.to_upper()
	_retry.text = "Reiniciar" if session.is_endless else "Volver al último punto"
	_retry.visible = can_retry
	_skip.visible = can_skip


func go_back() -> void:
	if has_submenu():
		super()
	else:
		session.set_paused(false)


func _on_pause_changed(paused: bool) -> void:
	if paused:
		open()
	else:
		close()

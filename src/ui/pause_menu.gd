class_name PauseMenu
extends HubMenu
## Opens and closes with the pause of the session.

@export var session: GameSession


func _ready() -> void:
	super()
	add_text("PAUSA", 64, NeonTheme.CYAN)
	add_button("Continuar", session.set_paused.bind(false))
	add_button("Reiniciar", session.restart)
	add_settings_button()
	add_button("Salir", AppExit.quit.bind(get_tree()))
	if not OS.has_feature("mobile"):
		add_text("WASD: moverte   ·   Clic derecho: absorber   ·   Clic izquierdo: lanzar\n"
				+ "Mando: sticks, LT absorbe y RT lanza", 20, NeonTheme.DIM_TEXT)
	session.pause_changed.connect(_on_pause_changed)


func go_back() -> void:
	if settings_menu.visible:
		super()
	else:
		session.set_paused(false)


func _on_pause_changed(paused: bool) -> void:
	if paused:
		open()
	else:
		close()

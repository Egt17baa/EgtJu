class_name PauseMenu
extends Menu
## Opens and closes with the pause of the session.

@export var session: GameSession


func _ready() -> void:
	super()
	add_text("PAUSA", 64, NeonTheme.CYAN)
	add_button("Continuar", session.set_paused.bind(false))
	add_button("Reiniciar", session.restart)
	add_button("Salir", get_tree().quit)
	if not OS.has_feature("mobile"):
		add_text("WASD: moverte   ·   Clic derecho: absorber   ·   Clic izquierdo: lanzar\n"
				+ "Mando: sticks, LT absorbe y RT lanza", 20, NeonTheme.DIM_TEXT)
	session.pause_changed.connect(_on_pause_changed)


## Whatever opens on top of this menu has to be closed here first.
func go_back() -> void:
	session.set_paused(false)


func _on_pause_changed(paused: bool) -> void:
	if paused:
		open()
	else:
		close()

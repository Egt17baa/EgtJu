class_name GameOver
extends HubMenu
## The end of a game: what beat you, the score and another go.

@export var session: GameSession

## The screen lets the player's end be seen first. The buttons work long before.
const CURTAIN_DELAY: float = 0.45
const CURTAIN_SECONDS: float = 0.5

var _cause: Label
var _score: Label
var _best: Label
var _curtain: Tween


func _ready() -> void:
	super()
	add_text("FIN DE LA PARTIDA", 54, NeonTheme.VIOLET)
	_cause = add_text("", 26, NeonTheme.DANGER)
	_score = add_text("0", 96)
	_best = add_text("", 30, NeonTheme.DIM_TEXT)
	add_button("Otra partida", session.restart)
	add_settings_button()
	add_button("Salir", AppExit.quit.bind(get_tree()))
	session.game_over.connect(_on_game_over)
	session.restarted.connect(close)


func _on_game_over(score: int, best: int) -> void:
	_cause.text = "Tu vórtice estalló por sobrecarga" \
			if session.hurt_cause == GameSession.HurtCause.OVERLOAD else "Te alcanzó el disparo de un dron"
	_score.text = str(score)
	var is_record: bool = session.is_new_record
	_best.text = "¡NUEVO RÉCORD!" if is_record else "Récord: %d" % best
	_best.add_theme_color_override(&"font_color", NeonTheme.GOLD if is_record else NeonTheme.DIM_TEXT)
	open()
	_raise_curtain()


func _raise_curtain() -> void:
	modulate.a = 0.0
	if _curtain != null:
		_curtain.kill()
	# In real time: the end is in slow motion.
	_curtain = create_tween().set_ignore_time_scale(true)
	_curtain.tween_property(self, ^"modulate:a", 1.0, CURTAIN_SECONDS).set_delay(CURTAIN_DELAY)

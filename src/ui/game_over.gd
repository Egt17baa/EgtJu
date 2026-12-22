class_name GameOver
extends Menu
## The end of a game: what beat you, the score and another go.

@export var session: GameSession

var _cause: Label
var _score: Label
var _best: Label


func _ready() -> void:
	super()
	add_text("FIN DE LA PARTIDA", 54, NeonTheme.VIOLET)
	_cause = add_text("", 26, NeonTheme.DANGER)
	_score = add_text("0", 96)
	_best = add_text("", 30, NeonTheme.DIM_TEXT)
	add_button("Otra partida", session.restart)
	add_button("Salir", get_tree().quit)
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

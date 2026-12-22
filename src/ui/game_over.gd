class_name GameOver
extends HubMenu
## The end of a game: what beat you, the score and another go.

signal retry_pressed
signal menu_pressed

const CAUSES: Dictionary[GameSession.HurtCause, String] = {
	GameSession.HurtCause.SHOT: "Te alcanzó un disparo",
	GameSession.HurtCause.STRIKE: "Te alcanzó un círculo rojo",
	GameSession.HurtCause.OVERLOAD: "Tu vórtice estalló por sobrecarga",
}

@export var session: GameSession

## The screen lets the player's end be seen first. The buttons work long before.
const CURTAIN_DELAY: float = 0.45
const CURTAIN_SECONDS: float = 0.5

var _title: Label
var _cause: Label
var _score: Label
var _best: Label
var _retry: NeonButton
var _curtain: Tween


func _ready() -> void:
	super()
	_title = add_title("", 44)
	_cause = add_text("", 26, NeonTheme.DIM_TEXT)
	_score = add_title("0", 92)
	_best = add_text("", 28, NeonTheme.DIM_TEXT)
	_retry = add_button("", retry_pressed.emit, NeonButton.PRIMARY)
	add_settings_button()
	add_button("Menú principal", menu_pressed.emit)
	session.game_over.connect(_on_game_over)
	session.restarted.connect(close)


func _on_game_over(score: int, best: int) -> void:
	var is_endless: bool = session.is_endless
	_title.text = "FIN DE LA PARTIDA" if is_endless else "UNIDAD CAÍDA"
	_retry.text = "Otra partida" if is_endless else "Repetir el combate"
	_cause.text = CAUSES.get(session.hurt_cause, "")
	# The campaign does not count points.
	_score.visible = is_endless
	_score.text = str(score)
	var is_record: bool = is_endless and session.is_new_record
	_best.text = "¡Nuevo récord!" if is_record else "Récord: %d" % best
	if not is_endless:
		_best.text = "Vuelves al principio de este combate."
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

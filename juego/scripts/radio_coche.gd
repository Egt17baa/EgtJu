# SPDX-License-Identifier: AGPL-3.0-or-later
class_name RadioCoche extends AudioStreamPlayer
## La radio de los coches: tres emisoras con música propia (herramientas/musica_radio.py), que bajan el volumen cuando alguien habla.

const EMISORAS := [["", "Radio apagada"], ["pop", "Pop FM"], ["regueton", "La Dembow"], ["hiphop", "Sótano Hip-Hop"]]
const TEMAS := 2

var jugador: Jugador
var emisora := 1
var tema := 1
var fuerza := .7
var _nivel := 0.0


static func suena_en(c: Coche) -> bool:
	return c != null and not c is Barco and not c is Aeronave


func _ready() -> void:
	emisora = clampi(int(Juego.ajuste("emisora", 1)), 0, EMISORAS.size() - 1)
	fuerza = clampf(float(Juego.ajuste("radio", .7)), 0.0, 1.0)
	Juego.ajuste_guardado.connect(func(n: String, v: Variant) -> void:
		if n == "radio":
			fuerza = float(v))
	finished.connect(func() -> void:
		tema = tema % TEMAS + 1
		if emisora > 0:
			_poner())


func _process(dt: float) -> void:
	var dentro := is_instance_valid(jugador.coche) and suena_en(jugador.coche) and jugador.coche.dano < 1.0
	if dentro and Input.is_action_just_pressed("radio") and not Juego.bloqueado:
		cambiar()
	if not dentro or emisora == 0:
		_nivel = move_toward(_nivel, 0.0, dt * 4.0)
		if _nivel <= 0.0 and playing:
			stop()
	else:
		if not playing:
			_poner()
		_nivel = move_toward(_nivel, .3 if Sonido.habla.playing else 1.0, dt * 2.5)
	volume_db = linear_to_db(maxf(_nivel * fuerza * .5, .0001))


func cambiar() -> void:
	emisora = (emisora + 1) % EMISORAS.size()
	Juego.guardar_ajuste("emisora", emisora)
	tema = randi() % TEMAS + 1
	if emisora > 0:
		_poner()
	UI.aviso("♪ " + EMISORAS[emisora][1] if emisora > 0 else EMISORAS[0][1])


func _poner() -> void:
	stream = Sonido.pista("radio_%s_%d" % [EMISORAS[emisora][0], tema])
	play()

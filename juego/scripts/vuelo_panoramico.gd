# SPDX-License-Identifier: AGPL-3.0-or-later
class_name VueloPanoramico extends Node3D
## Volar de pasajero: una vuelta completa a la ciudad mirando por la ventanilla. ACCIÓN abre el menú del vuelo.

const DURA := 72.0
## De la cabecera de la pista a la ciudad, el valle, el puente y Puerto Claro, y otra vez a la pista.
const VUELTA := [Vector3(-200, 0, 458), Vector3(-60, 0, 458), Vector3(120, 12, 458), Vector3(330, 60, 440), Vector3(560, 105, 300), Vector3(860, 120, 120), Vector3(840, 120, -160), Vector3(560, 115, -250),
	Vector3(250, 125, -210), Vector3(-60, 135, -260), Vector3(-380, 140, -180), Vector3(-620, 140, 40), Vector3(-560, 110, 330), Vector3(-380, 60, 458), Vector3(-205, 4, 458), Vector3(-120, 0, 458), Vector3(60, 0, 458), Vector3(180, 0, 458)]

var nivel: Ciudad
var dato: Dictionary
var avion: Node3D
var curva := Curve3D.new()
var t := 0.0
var ventana := true
var giro := 0.0
var alza := -.12
var motor := AudioStreamPlayer.new()
var acaba := false
var _ladeo := 0.0
var _menu := false


static func salir(n: Ciudad, d: Dictionary) -> void:
	Juego.bloqueado = true
	await UI.fundir(1.0, .3)
	if not is_instance_valid(n) or not n.is_inside_tree():
		return
	Interior.despegar(n)
	var v := VueloPanoramico.new()
	v.nivel = n
	v.dato = d
	n.add_child(v)
	Juego.bloqueado = false
	UI.aviso("ACCIÓN: cambiar de asiento o aterrizar. Mira alrededor como siempre.")
	UI.fundir(0.0, .6)


static var en_vuelo := false      ## La ciudad no acorta entonces la vista.


func _ready() -> void:
	avion = Recursos.modelo("avion", {"pintura": Color(.08, .32, .4)})
	add_child(avion)
	for k in VUELTA.size():
		var a: Vector3 = VUELTA[maxi(k - 1, 0)]
		var b: Vector3 = VUELTA[mini(k + 1, VUELTA.size() - 1)]
		var s := (b - a) / 6.0
		curva.add_point(VUELTA[k], -s, s)
	en_vuelo = true
	var j := nivel.jugador
	j.figura.visible = false
	j.forma.disabled = true
	j.set_process(false)
	j.set_physics_process(false)
	j.camara.far = [500.0, 800.0, 1100.0, 1700.0][Clima.calidad()]
	motor.stream = Sonido.pista("reactor", true)
	motor.volume_db = -14.0
	add_child(motor)
	motor.play()
	_mover(0.0)


## Despacio al rodar y al frenar, a ritmo constante en el aire.
static func avance(x: float) -> float:
	return clampf(x * x * (1.0 / (2.0 * .08)) / .92 if x < .08 else ((x - .04) / .92 if x < .92 else 1.0 - (1.0 - x) * (1.0 - x) / (2.0 * .08) / .92), 0.0, 1.0)


func _mover(dt: float) -> void:
	var l := curva.get_baked_length()
	var d := avance(t / DURA) * l
	var p := curva.sample_baked(d, true)
	var q := curva.sample_baked(minf(d + 6.0, l), true)
	var r := curva.sample_baked(minf(d + 40.0, l), true)
	if p.distance_to(q) < 1.0:
		q = p + Vector3(1, 0, 0)
		r = q
	avion.look_at_from_position(p, q)
	var vira := angle_difference(atan2(-(q - p).x, -(q - p).z), atan2(-(r - p).x, -(r - p).z))
	_ladeo = lerpf(_ladeo, clampf(vira * 1.6, -.5, .5) * clampf(p.y / 20.0, 0.0, 1.0), minf(dt * 1.2, 1.0))
	avion.rotate_object_local(Vector3.BACK, _ladeo)
	nivel.jugador.global_position = p
	nivel.jugador.reset_physics_interpolation()


func _process(dt: float) -> void:
	var j := nivel.jugador
	if acaba or not is_instance_valid(j):
		return
	if not Juego.bloqueado:
		t += dt
		giro -= Juego.girar.x * Juego.sensibilidad
		alza = clampf(alza - Juego.girar.y * Juego.sensibilidad, -1.1, .5)
	Juego.girar = Vector2.ZERO
	_mover(dt)
	if ventana:      # pegado al cristal, en el lado por el que se ve la ciudad
		j.brazo.spring_length = 0.0
		giro = clampf(giro, -1.1, 1.1)
		j.brazo.global_transform = avion.global_transform * Transform3D(Basis(Vector3.UP, PI / 2 + giro) * Basis(Vector3.RIGHT, alza), Vector3(-1.95, 2.9, -9.0))
	else:
		j.brazo.spring_length = 26.0
		j.brazo.global_transform = Transform3D(Basis.from_euler(Vector3(minf(alza, .05), avion.global_rotation.y + giro, 0)), avion.global_position + Vector3(0, 3.5, 0))
	motor.pitch_scale = .7 + .4 * clampf(avion.global_position.y / 100.0, 0.0, 1.0)
	if t >= DURA:
		_llegar()
	elif Input.is_action_just_pressed("accion") and not Juego.bloqueado and not _menu:
		_menu = true
		var i := await UI.elegir("Vuelo panorámico", ["Seguir mirando", "Ver el avión desde fuera" if ventana else "Volver a la ventanilla", "Aterrizar ya"])
		_menu = false
		if not is_inside_tree():
			return
		if i == 1:
			ventana = not ventana
			giro = 0.0
			alza = -.12
		elif i == 2:
			_llegar()


func _llegar() -> void:
	acaba = true
	Juego.bloqueado = true
	await UI.fundir(1.0, .5)
	if not is_inside_tree():
		return
	Juego.pasar(.5)
	Juego.bloqueado = false
	Terminal.llega = "puerta"
	Interior.entrar(nivel, dato, "terminal", Aeropuerto.TERMINAL + Vector3(-24, 0, -11), Vector3.INF, false, true)
	while nivel.dentro == null:
		await get_tree().process_frame
	queue_free()
	UI.aviso("En tierra. Gracias por volar con nosotros.")


func _exit_tree() -> void:
	en_vuelo = false
	var j := nivel.jugador if is_instance_valid(nivel) else null
	if is_instance_valid(j):
		j.figura.visible = true
		j.forma.disabled = false
		j.set_process(true)
		j.set_physics_process(true)

# SPDX-License-Identifier: AGPL-3.0-or-later
class_name AvionLinea extends AnimatableBody3D
## El vuelo regular: rueda, despega hacia el mar, da la vuelta lejos y vuelve a aterrizar. Cede el paso si hay alguien en medio.

enum {ESPERA, ENTRA, CARRERA, SUBE, LEJOS, APROXIMA, FRENA, SALE, RUEDA}
const Z := Aeropuerto.PISTA_Z
const R := Aeropuerto.RODAJE_Z
const CABEZA := Vector3(-222, 0, Z)

var nivel: Ciudad
var modelo: Node3D
var motor := AudioStreamPlayer3D.new()
var fase := ESPERA
var t := 18.0
var v := 0.0
var _camino: Array[Vector3] = []
var _cabeceo := 0.0
var _mirar := 0.0
var _libre := true


func _ready() -> void:
	modelo = Recursos.modelo("avion", {"pintura": Color(.62, .3, .03)})
	add_child(modelo)
	for c: Array in Aeronave.TIPOS.avion[8]:
		var f := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = c[1]
		f.shape = s
		f.position = c[0]
		add_child(f)
	collision_layer = 2
	collision_mask = 0
	sync_to_physics = false
	motor.stream = Sonido.pista("reactor", true)
	motor.unit_size = 26.0
	motor.max_distance = 480.0
	motor.volume_db = -6.0
	add_child(motor)
	motor.play()
	position = Vector3(-223, 0, R + 10.0)
	rotation.y = PI


func _hay_alguien(r: Rect2) -> bool:
	var j := nivel.jugador
	if r.has_point(Vector2(j.global_position.x, j.global_position.z)) and j.global_position.y < 60.0:
		return true
	for c: Node3D in get_tree().get_nodes_in_group("coches"):
		if c.global_position.y < 12.0 and r.has_point(Vector2(c.global_position.x, c.global_position.z)):
			return true
	return false


func _pista_ocupada() -> bool:
	return _hay_alguien(Rect2(Aeropuerto.PISTA_A - 30, Z - 24, 520, 48))


## ¿Hay algo justo delante del morro mientras rueda?
func _paso_libre(dt: float) -> bool:
	_mirar -= dt
	if _mirar > 0.0:
		return _libre
	_mirar = .25
	var inv := global_transform.affine_inverse()
	_libre = true
	var todos: Array = get_tree().get_nodes_in_group("coches")
	todos.append(nivel.jugador)
	for c: Node3D in todos:
		var l := inv * c.global_position
		if l.z < -12.0 and l.z > -42.0 and absf(l.x) < 17.0 and l.y < 8.0:
			_libre = false
	return _libre


func _rodar(dt: float, tope: float) -> bool:
	v = move_toward(v, tope if _paso_libre(dt) else 0.0, (2.5 if v < tope else 5.0) * dt)
	var p := _camino[0] - position
	p.y = 0.0
	if p.length() < 5.0:
		_camino.pop_front()
		return _camino.is_empty()
	var g := angle_difference(rotation.y, atan2(-p.x, -p.z))
	rotation.y += clampf(g, -.5 * dt, .5 * dt) * clampf(v / 3.0, 0.0, 1.0)
	position -= global_basis.z * v * (.45 if absf(g) > .5 else 1.0) * dt
	return false


func _physics_process(dt: float) -> void:
	if Juego.bloqueado or nivel == null or nivel.jugador == null:
		return
	t -= dt
	var cab := 0.0
	match fase:
		ESPERA:
			v = move_toward(v, 0.0, 4.0 * dt)
			if t <= 0.0 and not _pista_ocupada():
				fase = ENTRA
				_camino = [Vector3(-223, 0, Z - 16), Vector3(-214, 0, Z - 2), Vector3(-196, 0, Z)]
		ENTRA:
			if _rodar(dt, 5.0):
				fase = CARRERA
		CARRERA:
			rotation.y = rotate_toward(rotation.y, -PI / 2, dt * .6)
			position.z = move_toward(position.z, Z, dt * 2.0)
			v += 8.0 * dt
			position.x += v * dt
			if v > 54.0:
				cab = .16
				position.y += (v - 54.0) * .5 * dt
				if v > 64.0:
					fase = SUBE
		SUBE:
			cab = .2
			v = move_toward(v, 95.0, 4.0 * dt)
			position += Vector3(v, 14.0, 0) * dt
			if position.x > 1900.0:
				fase = LEJOS
				t = 55.0
				modelo.visible = false
		LEJOS:
			if t <= 0.0:
				fase = APROXIMA
				modelo.visible = true
				rotation.y = -PI / 2
				v = 62.0
				position = Vector3(-1900, 150, Z)
				reset_physics_interpolation()
		APROXIMA:
			# senda de bajada hasta el umbral; si la pista no está libre, pasa de largo
			var falta := -190.0 - position.x
			var senda := maxf(falta * .088, 0.0)
			if falta < 420.0 and falta > 60.0 and _pista_ocupada():
				fase = SUBE
			position.x += v * dt
			position.y = move_toward(position.y, senda, 9.0 * dt)
			v = move_toward(v, 52.0, 1.5 * dt)
			cab = .03 if falta > 90.0 else .09
			if position.y <= .02:
				position.y = 0.0
				fase = FRENA
				if nivel.jugador.global_position.distance_to(position) < 300.0:
					Sonido.tocar("rueda_pista", -6.0, .7)
		FRENA:
			v = move_toward(v, 7.0, 6.2 * dt)
			position.x += v * dt
			if position.x > 196.0 or (v <= 7.5 and position.x > 30.0):
				fase = SALE
				var x := 49.0 if position.x < 40.0 else 223.0
				_camino = [Vector3(x - 8.0, 0, Z), Vector3(x, 0, Z - 14.0), Vector3(x, 0, R + 14.0), Vector3(x - 12.0, 0, R), Vector3(-205, 0, R), Vector3(-223, 0, R + 8.0), Vector3(-223, 0, R + 16.0)]
		SALE:
			if _rodar(dt, 9.0):
				fase = ESPERA
				t = 40.0
	_cabeceo = lerpf(_cabeceo, cab, minf(dt * 1.5, 1.0))
	modelo.rotation.x = _cabeceo
	var fuerza := {ESPERA: .1, ENTRA: .2, CARRERA: 1.0, SUBE: 1.0, LEJOS: 0.0, APROXIMA: .45, FRENA: .7, SALE: .2}[fase] as float
	motor.pitch_scale = lerpf(motor.pitch_scale, .55 + fuerza * .6, minf(dt, 1.0))
	motor.volume_db = lerpf(motor.volume_db, -60.0 if fase == LEJOS else -18.0 + fuerza * 14.0, minf(dt, 1.0))

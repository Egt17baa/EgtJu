# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Npc extends Node3D
## Personaje no jugable: pasea, vigila, persigue o huye. Se mueve sobre la rejilla del nivel, sin física.

var nivel: Nivel
var nombre := ""
var figura := Figura.new()
var ruta: Array[Vector3] = []
var i_ruta := 0
var vel := 1.4
var vel_carrera := 5.3
var espera := 0.0
var pausa_ruta := 0.0          ## Segundos parado en cada punto de la ruta.

var vigila := false
var alcance := 14.0
var angulo := 0.6
var alerta := 0.0
var rapidez := 1.0             ## Velocidad a la que se llena la alerta.
var persigue := false
var huye := false
var investiga := Vector3.INF
var t_investiga := 0.0
var sin_ver := 0.0
var muerto := false
var quieto := false

var camino := PackedVector3Array()
var i_camino := 0
var recalcular := 0.0
var cono: Cono
var aviso := Label3D.new()
var velocidad_real := 0.0


static func crear(n: Nivel, ropa: String, pos: Vector3, semilla: int) -> Npc:
	var x := Npc.new()
	x.nivel = n
	x.add_child(x.figura)
	x.figura.vestir(ropa, semilla)
	x.position = pos
	x.aviso.position.y = 2.25
	x.aviso.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	x.aviso.font_size = 96
	x.aviso.outline_size = 20
	x.aviso.pixel_size = 0.006
	x.aviso.no_depth_test = true
	x.add_child(x.aviso)
	x.add_to_group("npcs")
	n.add_child(x)
	return x


func vigilar(alc: float, ang: float, rap: float) -> Npc:
	vigila = true
	alcance = alc
	angulo = ang
	rapidez = rap
	cono = Cono.new()
	add_child(cono)
	add_to_group("vigilantes")
	return self


## Deja de contar como vigilante: ni cono, ni sospechas pendientes.
func dejar_de_vigilar() -> void:
	vigila = false
	alerta = 0.0
	investiga = Vector3.INF
	aviso.text = ""
	remove_from_group("vigilantes")
	if cono:
		cono.queue_free()
		cono = null


func frente() -> Vector3:
	return -global_basis.z


func morir() -> void:
	muerto = true
	persigue = false
	aviso.text = ""
	if cono:
		cono.queue_free()
		cono = null
	remove_from_group("vigilantes")
	figura.animar(0.0, 0.0)
	figura.tumbar()


func investigar(pos: Vector3) -> void:
	if not muerto and not persigue:
		if investiga == Vector3.INF:
			t_investiga = 0.0
			recalcular = 0.0
		investiga = pos


func _physics_process(dt: float) -> void:
	if muerto:
		return
	var jug := nivel.jugador
	if Juego.bloqueado or jug == null:
		figura.animar(dt, 0.0)
		return
	var d := global_position.distance_to(jug.global_position)
	if vigila:
		_mirar(dt, jug, d)
	var antes := global_position
	if persigue:
		_ir_a(jug.global_position, vel_carrera, dt, 0.35)
		if d < 1.5 and (jug.coche == null or absf(jug.coche.rapidez) < 3.0):
			nivel.pillado(self)
	elif huye:
		if i_camino >= camino.size():
			camino = nivel.camino(global_position, nivel.punto_lejano(jug.global_position))
			i_camino = 0
		_seguir(vel_carrera, dt)
	elif investiga != Vector3.INF:
		_ir_a(investiga, 3.2, dt, 1.0)
		t_investiga += dt
		var sin_paso := i_camino >= camino.size() and not nivel.paso_directo(global_position, investiga)
		if global_position.distance_to(investiga) < 2.0 or t_investiga > 14.0 or sin_paso:
			investiga = Vector3.INF
			recalcular = 0.0
			espera = 2.5
	elif espera > 0.0:
		espera -= dt
		if vigila:
			rotate_y(sin(espera * 2.0) * dt * 0.9)
	elif not ruta.is_empty() and not quieto:
		# un vigilante que se ha salido de su ronda vuelve por la calle, no a través de los edificios
		if vigila and not nivel.paso_directo(global_position, ruta[i_ruta]):
			_ir_a(ruta[i_ruta], vel, dt, 1.0)
		elif _hacia(ruta[i_ruta], vel, dt):
			i_ruta = (i_ruta + 1) % ruta.size()
			espera = pausa_ruta
	_apartarse(jug, dt)
	velocidad_real = lerpf(velocidad_real, antes.distance_to(global_position) / maxf(dt, 0.001), 0.3)
	figura.visible = d < 110.0
	if figura.visible:
		figura.position.y = move_toward(figura.position.y, nivel.altura(global_position), dt * .6)
		figura.animar(dt, velocidad_real)
	if cono:
		cono.visible = d < 45.0
		if cono.visible:
			cono.actualizar(dt, global_position, frente(), alcance, angulo, 1.0 if persigue else alerta)


func _mirar(dt: float, jug: Jugador, d: float) -> void:
	var visto := 0.0
	if d < alcance + 1.0 and nivel.es_sospechoso(self):
		visto = nivel.visibilidad(global_position + Vector3.UP * 1.6, frente(), alcance, angulo)
		if visto == 0.0 and d < 5.0 and jug.hace_ruido:
			visto = 0.6
	if persigue:
		if visto > 0.0 or (d < 10.0 and nivel.linea_libre(global_position + Vector3.UP * 1.5)):
			sin_ver = 0.0
		else:
			sin_ver += dt
			if sin_ver > nivel.segundos_despiste:
				persigue = false
				alerta = 0.5
				espera = 2.0
				recalcular = 0.0
				investiga = Vector3.INF
	elif visto > 0.0:
		alerta = minf(alerta + visto * rapidez * dt, 1.0)
		if alerta > 0.45 and not huye and not quieto:
			investigar(jug.global_position)
		if alerta >= 1.0:
			nivel.alertado(self)
	else:
		alerta = maxf(alerta - dt * 0.22, 0.0)
	aviso.text = "!" if persigue or alerta >= 1.0 else ("?" if alerta > 0.12 else "")
	aviso.modulate = Color(1, .2, .15) if persigue else Color(1, .85, .3).lerp(Color(1, .3, .1), alerta)


func _ir_a(destino: Vector3, v: float, dt: float, cada: float) -> void:
	recalcular -= dt
	if recalcular <= 0.0:
		recalcular = cada
		camino = nivel.camino(global_position, destino)
		i_camino = 1 if camino.size() > 1 else 0
	if global_position.distance_to(destino) < 3.5 and nivel.paso_directo(global_position, destino):
		_hacia(destino, v, dt)
	else:
		_seguir(v, dt)


func _seguir(v: float, dt: float) -> void:
	if i_camino < camino.size() and _hacia(camino[i_camino], v, dt):
		i_camino += 1


func _hacia(p: Vector3, v: float, dt: float) -> bool:
	var dif := p - global_position
	dif.y = 0.0
	var l := dif.length()
	if l < 0.25:
		return true
	var dir := dif / l
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(dt * 8.0, 1.0))
	global_position += dir * minf(v * dt, l)
	return false


## Los peatones saltan fuera de la trayectoria de los coches.
func _apartarse(jug: Jugador, dt: float) -> void:
	if jug.coche == null or absf(jug.coche.rapidez) < 2.0:
		return
	var dif := global_position - jug.coche.global_position
	dif.y = 0.0
	if dif.length() < 3.4:
		var lado := jug.coche.global_basis.x * (1.0 if dif.dot(jug.coche.global_basis.x) > 0.0 else -1.0)
		var destino := global_position + lado * 9.0 * dt
		if nivel.libre(destino):
			global_position = destino

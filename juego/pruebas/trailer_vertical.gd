# SPDX-License-Identifier: AGPL-3.0-or-later
extends "res://pruebas/trailer.gd"
## Planos en vertical (1080 x 1920) para TikTok, Reels y Shorts. Sin la traición ni los finales.
## Uso: RES=1080x1920 … --fixed-fps 24 pruebas/trailer_vertical.tscn -- <carpeta> v_plano...


## De cerca, en la acera, con una patrulla encendida detrás.
func _v_placa() -> void:
	var n: Nivel = await _nivel("dia", "despejado", 60)
	var j := n.jugador
	var c := Ciudad.centro(Ciudad.COMISARIA)
	j.global_position = c + Vector3(-9, 0, -19.4)
	j.figura.rotation.y = PI * .25
	await _espera(20)
	await _rodar("v_placa", 4.5, func(t: float, x: float) -> void:
		var p := _donde(j)
		var f := -Basis(Vector3.UP, j.figura.rotation.y).z
		var l := f.cross(Vector3.UP)
		_camara(p + f * (1.9 - x * .6) + l * .25 + Vector3(0, 1.5, 0), p + Vector3(0, 1.5 + x * .08, 0), 42, 3.5))


func _v_persecucion() -> void:
	var n: Nivel = await _nivel("dia", "despejado", 60)
	var j := n.jugador
	var c := Ciudad.centro(Vector2i(2, 5)) + Vector3(-20, 0, -25.0)
	_despejar(c + Vector3(60, 0, 0), Vector3(110, 9, 6.5))
	var mio := Coche.crear(n, c, -PI / 2, 0, true)
	var malo := Coche.crear(n, c + Vector3(9.5, 0, .5), -PI / 2, 2)
	malo.ruta = [c + Vector3(400, 0, 0)] as Array[Vector3]
	j.global_position = c + Vector3(0, 0, 2.2)
	await _espera(3)
	j._subir_cercano()
	mio.sirena(true)
	await _rodar("v_persecucion", 2.4, func(t: float, x: float) -> void:
		Juego.mover = Vector2(sin(t * 3.0) * .06, -1)
		mio.rapidez = 16.4
		malo.crucero = 15.6
		malo.rapidez = 15.6
		var p := _donde(malo)
		_camara(p + Vector3(6.2, 1.15 + x * .5, 2.3 - x * 1.3), p + Vector3(-3.0, 1.0, .1), 52))
	Juego.mover = Vector2.ZERO


func _v_capucha() -> void:
	var n: Nivel = await _nivel("titulo", "tormenta", 40)
	n.set_process(false)
	var caras: Array = n.caras
	caras[0].visible = false
	caras[1].visible = true
	var s: Vector3 = n.SITIO
	var hecho := [false]
	await _rodar("v_capucha", 2.4, func(t: float, x: float) -> void:
		n.tick.emit()
		for f: Figura in caras:
			f.animar(1.0 / FPS, 0.0)
		if not hecho[0]:
			hecho[0] = true
			n.clima.destello = 1.0
		_camara(s + Vector3(.2 - x * .15, 1.5, 1.95 - x * .6), s + Vector3(0, 1.52, 0), 42, 4.0))


func _v_acecho() -> void:
	var n := await _noche("lluvia")
	var j := n.jugador
	var o := n.objetivo_npc
	var c := Ciudad.centro(Vector2i(3, 4)) + Vector3(-15, 0, 19.6)
	o.global_position = c
	o.rotation.y = -PI / 2
	o.quieto = false
	o.vigila = false
	o.fuera_de_ruta = false
	o.ruta = [c + Vector3(60, 0, 0)] as Array[Vector3]
	o.i_ruta = 0
	o.vel = 1.6
	j.global_position = c + Vector3(-4.0, 0, .5)
	j.guinada = -PI / 2
	j.camina = true
	o.reset_physics_interpolation()
	j.reset_physics_interpolation()
	Juego.mover = Vector2(0, -1)
	await _espera(20)
	await _rodar("v_acecho", 2.6, func(t: float, x: float) -> void:
		Juego.mover = Vector2(0, -1)
		var p := _donde(o)
		_camara(p + Vector3(2.4 + x * .2, 1.5, .55 - x * .35), p + Vector3(-1.6, 1.25, .12), 50))
	Juego.mover = Vector2.ZERO


func _v_choque() -> void:
	var n := await _noche("lluvia")
	var j := n.jugador
	var p := Ciudad.centro(Vector2i(5, 5)) + Vector3(10, 0, -25)
	_despejar(p, Vector3(50, 9, 9))
	var mio := Coche.crear(n, p, PI / 2, 3)
	var rival := Coche.crear(n, p + Vector3(-17, 0, .5), PI / 2 + 1.1, 2)
	j.global_position = p + Vector3(0, 0, 2.2)
	await _espera(3)
	j._subir_cercano()
	var dado := [false]
	await _rodar("v_choque", 2.6, func(t: float, x: float) -> void:
		if not dado[0] and not rival.golpes.is_empty():
			dado[0] = true
			FileAccess.open(carpeta + "/v_choque/golpe.txt", FileAccess.WRITE).store_string("%.3f" % t)
		Engine.time_scale = 1.0 if t < .62 else .4
		if rival.golpes.is_empty():
			mio.rapidez = 18.0
		var m := _donde(rival)
		_camara(p + Vector3(-25.5, 1.3, 2.6), Vector3(lerpf(p.x - 14.0, m.x, .5), 1.1, lerpf(p.z, m.z, .5)), 58))
	Engine.time_scale = 1.0


func _v_huida() -> void:
	var n := await _noche("lluvia")
	var j := n.jugador
	var c := Ciudad.centro(Vector2i(3, 4)) + Vector3(-20, 0, 25.0)
	_despejar(c + Vector3(20, 0, 0), Vector3(60, 9, 9))
	j.global_position = c
	j.guinada = -PI / 2
	var polis: Array[Npc] = []
	for k in 2:
		var a := Npc.crear(n, "policia", c + Vector3(-3.2 - k * 1.2, 0, -.8 + k * 1.7), 50 + k)
		a.vel_carrera = 6.4
		a.persigue = true
		polis.append(a)
	var coche := Coche.crear(n, c + Vector3(-11, 0, .2), -PI / 2, 0, true)
	coche.ruta = [c + Vector3(300, 0, 0)] as Array[Vector3]
	coche.sirena(true)
	Juego.mover = Vector2(0, -1)
	Input.action_press("correr")
	await _espera(18)
	await _rodar("v_huida", 2.6, func(t: float, x: float) -> void:
		j.aguante = 1.0
		for a in polis:
			a.persigue = true
			a.sin_ver = 0.0
		coche.crucero = 6.3
		coche.rapidez = 6.3
		Juego.mover = Vector2(0, -1)
		var p := _donde(j)
		_camara(p + Vector3(2.9, .8 + x * .3, .9 - x * .5), p + Vector3(-1.8, 1.15, .1), 56))
	Juego.mover = Vector2.ZERO
	Input.action_release("correr")


## Sobre los tejados, en helicóptero.
func _v_helicoptero() -> void:
	var n: Nivel = await _nivel("dia", "despejado", 60)
	var j := n.jugador
	var a: Aeronave = get_tree().get_nodes_in_group("aeronaves").filter(func(x: Aeronave) -> bool: return x.tipo == "helicoptero")[0]
	Juego.aeronaves = ["helicoptero"]
	j.trasladar(a.global_position + a.global_basis.x * 2.6)
	await _espera(3)
	j._subir_cercano()
	a.vueltas = 1.0
	a.en_tierra = false
	a.global_position = Ciudad.centro(Vector2i(2, 4)) + Vector3(0, 48, 27)
	a.rotation.y = -PI / 2
	j.guinada = -PI / 2
	a.reset_physics_interpolation()
	Juego.mover = Vector2(0, -1)
	await _espera(50)
	await _rodar("v_helicoptero", 2.6, func(t: float, x: float) -> void:
		Juego.mover = Vector2(0, -1)
		var p := _donde(a)
		_camara(p + Vector3(-9.5 + x * 3.0, 4.2 - x * 1.2, 7.5 - x * 2.0), p + Vector3(3.0, -1.6, -1.0), 62))
	Juego.mover = Vector2.ZERO


func _v_lancha() -> void:
	var n: Nivel = await _nivel("dia", "despejado", 60)
	var j := n.jugador
	Juego.barcos = ["lancha"]
	for c: Coche in get_tree().get_nodes_in_group("coches"):
		if c is Barco and c.get("tipo") == "lancha" and c.ruta.is_empty():
			j.coche = c
			j.figura.visible = false
			c.ocupar(j)
			j.forma.disabled = true
			c.global_position = Vector3(430, c.global_position.y, -60)
			c.rotation.y = 2.5
			c.reset_physics_interpolation()
			Juego.mover = Vector2(0, -1)
			await _espera(70)
			await _rodar("v_lancha", 2.4, func(t: float, x: float) -> void:
				Juego.mover = Vector2(.1, -1)
				var p := _donde(c)
				var b := Basis(Vector3.UP, c.rotation.y)
				_camara(p + b * Vector3(3.6 - x * 1.2, 2.3 - x * .5, -7.4), p + b * Vector3(.2, .8, 0), 54))
			break
	Juego.mover = Vector2.ZERO


func _sin_marcas(n: Nivel) -> void:
	for g: Npc in n.guardias:
		if g.cono:
			g.cono.layers = 1 << 10      # la cámara del tráiler no ve esa capa
	for q: Punto in n.find_children("*", "Punto", true, false):
		q.visible = false


## El módulo, a lo largo, con un guardia que pasa.
func _v_modulo() -> void:
	Juego.zona_prision = 0
	var n: Nivel = await _nivel("prision", "despejado", 60)
	n.reiniciando = true
	_sin_marcas(n)
	var g: Npc = n.guardias[0]
	g.global_position = Vector3(-29, 0, 9)
	g.i_ruta = 0
	g.pausa_ruta = 0.0
	g.reset_physics_interpolation()
	await _espera(25)
	await _rodar("v_modulo", 2.4, func(t: float, x: float) -> void:
		_sin_marcas(n)
		_camara(Vector3(-28.0, 1.5 + x * .5, 22.5 - x * 2.2), Vector3(-30.2, 2.2, 0), 62))


func _v_reja() -> void:
	Juego.zona_prision = 0
	var n: Nivel = await _nivel("prision", "despejado", 60)
	var j := n.jugador
	n.reiniciando = true
	j.trasladar(Vector3(-33.15, 0, 24.17), NAN, -PI / 2)
	j.figura.rotation.y = -PI / 2
	await _espera(20)
	await _rodar("v_reja", 2.2, func(t: float, x: float) -> void:
		_sin_marcas(n)
		_camara(Vector3(-30.9 - x * .3, .85, 24.3 - x * .13), Vector3(-33.15, 1.42, 24.17), 50))


func _v_final() -> void:
	var n: Nivel = await _nivel("titulo", "tormenta", 40)
	n.set_process(false)
	var caras: Array = n.caras
	var s: Vector3 = n.SITIO
	for k in 2:
		caras[k].visible = true
		caras[k].position = s + Vector3(-.36 + .72 * k, 0, -.12 * k)
		caras[k].rotation.y = PI + (-.3 if k == 0 else .3)
	var hecho := [false]
	await _rodar("v_final", 4.4, func(t: float, x: float) -> void:
		n.tick.emit()
		for f: Figura in caras:
			f.animar(1.0 / FPS, 0.0)
		if not hecho[0]:
			hecho[0] = true
			n.clima.destello = 1.0
		_camara(s + Vector3(0, 1.25, 3.0 - x * .35), s + Vector3(0, 1.05, 0), 46, 5.0))

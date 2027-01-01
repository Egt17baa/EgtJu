# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## Rueda los planos del tráiler con cámaras propias y guarda cada fotograma (24 por segundo).
## Uso: xvfb-run godot --path juego --fixed-fps 24 pruebas/trailer.tscn -- <carpeta> plano...
## Con PRUEBA=1 solo guarda el principio, la mitad y el final de cada plano.

const FPS := 24.0
var principal: Node
var cam := Camera3D.new()
var carpeta := ""
var prueba := OS.has_environment("PRUEBA")
var foco := CameraAttributesPractical.new()


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	carpeta = a[0]
	Juego.persistir = false
	UI.automatico = true
	Clima.calidad_forzada = int(OS.get_environment("CALIDAD")) if OS.has_environment("CALIDAD") else 2
	principal = load("res://main.tscn").instantiate()
	add_child(principal)
	add_child(cam)
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.far = 330
	cam.near = .05
	cam.attributes = foco
	cam.cull_mask &= ~(1 << 10)      # capa de los avisos sobre las cabezas
	UI.visible = false
	await _espera(6)
	for p in a.slice(1):
		await call("_" + p)
	get_tree().quit()


func _dibuja(si: bool) -> void:
	RenderingServer.render_loop_enabled = si
	get_viewport().disable_3d = not si


func _espera(n: int) -> void:
	_dibuja(false)
	for k in n:
		await get_tree().process_frame


func _nivel(fase: String, tiempo: String, espera := 30) -> Nivel:
	Clima.forzado = tiempo
	Juego.ir(fase)
	await _espera(espera)
	UI.visible = false
	var n: Nivel = principal.nivel
	if n.clima:
		n.clima.fijo = true
		n.clima.prox_rayo = 999.0
	return n


func _rodar(nombre: String, seg: float, paso: Callable) -> void:
	var d := carpeta + "/" + nombre
	DirAccess.make_dir_recursive_absolute(d)
	var n := int(seg * FPS)
	for o: Npc in get_tree().get_nodes_in_group("npcs"):
		o.aviso.layers = 1 << 10
	var ini := Time.get_ticks_msec()
	for i in n:
		var guarda := not prueba or i in [1, n / 2, n - 1]
		_dibuja(guarda or (prueba and i + 1 in [1, n / 2, n - 1]))
		paso.call(i / FPS, i / float(n))
		cam.make_current()
		await get_tree().process_frame
		if guarda:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(d + "/%04d.jpg" % i, .95)
	print("PLANO %s %d fotogramas en %.0f s" % [nombre, n, (Time.get_ticks_msec() - ini) / 1000.0])


func _camara(de: Vector3, a: Vector3, fov: float, nitido := 0.0) -> void:
	cam.position = de
	cam.look_at(a)
	cam.fov = fov
	foco.dof_blur_far_enabled = nitido > 0.0
	if nitido > 0.0:
		foco.dof_blur_far_distance = nitido
		foco.dof_blur_far_transition = nitido * 2.5
		foco.dof_blur_amount = .06


func _donde(n: Node3D) -> Vector3:
	return n.get_global_transform_interpolated().origin


func _despejar(p: Vector3, medio: Vector3) -> void:
	for o: Coche in get_tree().get_nodes_in_group("coches"):
		var d := (o.global_position - p).abs()
		if d.x < medio.x and d.z < medio.z:
			o.global_position.y = -60.0
			o.set_physics_process(false)


## Aparta a los peatones que se cruzarían por delante de la cámara.
func _sin_estorbos(p: Vector3, radio: float) -> void:
	for o: Node3D in get_tree().get_nodes_in_group("npcs"):
		if o.global_position.distance_to(p) < radio:
			o.global_position.y = -40.0


# --- De día ---
func _comisaria() -> void:
	var n: Nivel = await _nivel("dia", "despejado", 90)
	var j := n.jugador
	var c := Ciudad.centro(Ciudad.COMISARIA)
	j.global_position = c + Vector3(-17, 0, -19.9)
	j.guinada = -PI / 2
	j.camina = true
	Juego.mover = Vector2(0, -1)
	await _espera(20)
	await _rodar("comisaria", 4.3, func(t: float, x: float) -> void:
		Juego.mover = Vector2(0, -1)
		var p := _donde(j)
		_sin_estorbos(p + Vector3(2.2, 0, .8), 2.6)
		_camara(p + Vector3(3.3 - x * .5, 1.25 + x * .35, 1.5), p + Vector3(-.5, 1.25, -.6), 46))
	Juego.mover = Vector2.ZERO


func _persecucion() -> void:
	var n: Nivel = await _nivel("dia", "despejado", 60)
	var j := n.jugador
	var c := Ciudad.centro(Vector2i(2, 5)) + Vector3(-20, 0, -25.0)
	_despejar(c + Vector3(60, 0, 0), Vector3(110, 9, 6.5))
	var mio := Coche.crear(n, c, -PI / 2, 0, true)
	var malo := Coche.crear(n, c + Vector3(11, 0, .3), -PI / 2, 2)
	malo.ruta = [c + Vector3(400, 0, 0)] as Array[Vector3]
	j.global_position = c + Vector3(0, 0, 2.2)
	await _espera(3)
	j._subir_cercano()
	mio.sirena(true)
	await _rodar("persecucion", 3.2, func(t: float, x: float) -> void:
		Juego.mover = Vector2(sin(t * 3.0) * .06, -1)
		mio.rapidez = 16.0
		malo.crucero = 15.6
		malo.rapidez = 15.6
		var p := _donde(malo)
		_camara(p + Vector3(6.6 - x * .9, 1.0, 3.0 - x * 1.2), p + Vector3(-4.5, .9, -.1), 44))
	Juego.mover = Vector2.ZERO


func _rostro() -> void:
	var n: Nivel = await _nivel("dia", "despejado", 60)
	var j := n.jugador
	var c := Ciudad.centro(Ciudad.COMISARIA)
	j.global_position = c + Vector3(-9, 0, -19.4)
	j.figura.rotation.y = PI * .25
	await _espera(20)
	await _rodar("rostro", 6.0, func(t: float, x: float) -> void:
		var p := _donde(j)
		var f := -Basis(Vector3.UP, j.figura.rotation.y).z
		var l := f.cross(Vector3.UP)
		_camara(p + f * (1.75 - x * .55) + l * (.55 - x * .3) + Vector3(0, 1.62, 0), p + Vector3(0, 1.62, 0) + l * .16, 34, 3.0))


# --- El cambio ---
func _tormenta() -> void:
	var n: Nivel = await _nivel("titulo", "tormenta", 40)
	n.set_process(false)
	var caras: Array = n.caras
	caras[0].visible = true
	caras[1].visible = false
	var s: Vector3 = n.SITIO
	var hecho := [false, false]
	await _rodar("tormenta", 6.0, func(t: float, x: float) -> void:
		n.tick.emit()
		for f: Figura in caras:
			f.animar(1.0 / FPS, 0.0)
		if t > 2.3 and not hecho[0]:
			hecho[0] = true
			n.clima.destello = 1.0
		if t > 2.4 and not hecho[1]:
			hecho[1] = true
			n.clima.destello = 1.0
			caras[0].visible = false
			caras[1].visible = true
		_camara(s + Vector3(.25 - x * .2, 1.52, 2.5 - x * 1.15), s + Vector3(-.12 * (1.0 - x), 1.56, 0), 36, 4.0))


## Las dos caras en la misma calle, para el rótulo final.
func _final() -> void:
	var n: Nivel = await _nivel("titulo", "tormenta", 40)
	n.set_process(false)
	var caras: Array = n.caras
	var s: Vector3 = n.SITIO
	for k in 2:
		caras[k].visible = true
		caras[k].position = s + Vector3(-.62 + 1.24 * k, 0, 0)
		caras[k].rotation.y = PI + (-.45 if k == 0 else .45)
	var hecho := [false]
	await _rodar("final", 6.4, func(t: float, x: float) -> void:
		n.tick.emit()
		for f: Figura in caras:
			f.animar(1.0 / FPS, 0.0)
		if not hecho[0]:
			hecho[0] = true
			n.clima.destello = 1.0
		_camara(s + Vector3(.1, 1.3, 3.5 - x * .45), s + Vector3(0, 1.28, 0), 40, 5.0))


# --- De noche ---
func _noche(tiempo: String) -> Noche:
	Juego.dia = 3
	Juego.victimas = range(Noche.EXPEDIENTES.size()).filter(func(i: int) -> bool: return i != 0)
	var n: Noche = await _nivel("noche", tiempo, 60)
	n.terminado = true
	for v: Npc in get_tree().get_nodes_in_group("vigilantes"):
		v.alcance = 0.0
		if v.cono:
			v.cono.visible = false
	return n


func _acecho() -> void:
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
	j.global_position = c + Vector3(-4.6, 0, .25)
	j.guinada = -PI / 2
	j.camina = true
	o.reset_physics_interpolation()
	j.reset_physics_interpolation()
	Juego.mover = Vector2(0, -1)
	await _espera(20)
	await _rodar("acecho", 3.6, func(t: float, x: float) -> void:
		Juego.mover = Vector2(0, -1)
		var p := _donde(o)
		_camara(p + Vector3(2.5 + x * .3, 1.45, .95 - x * .5), p + Vector3(-1.6, 1.4, .1), 38))
	Juego.mover = Vector2.ZERO


## Un trabajo manual junto a la pared, filmado de [param de] a [param a] segundos.
func _gesto(nombre: String, tipo: String, dur: float, de: float, a: float, tiempo: String, pos: Vector3, mira: Vector3, fov: float) -> void:
	var n := await _noche(tiempo)
	var j := n.jugador
	j.global_position = Ciudad.centro(Vector2i(3, 4)) + Vector3(4, 0, 19.2)
	j.figura.rotation.y = 0.0
	await _espera(4)
	if tipo == "cables":
		n.cuadro(j.global_position + Vector3(0, 0, -.56), Vector3(0, 0, 1), true)
	var g := Gesto.crear(tipo, j.figura, n, dur)
	for k in int(de * FPS):
		g.avanzar(k / FPS / dur)
		await _espera(1)
	await _rodar(nombre, a - de, func(t: float, x: float) -> void:
		g.avanzar((de + t) / dur)
		var p := _donde(j) + Vector3(0, n.altura(j.global_position), 0)
		_camara(p + pos * (1.0 - x * .12), p + mira, fov))


func _quemar() -> void:
	await _gesto("quemar", "quemar", 5.0, 2.0, 4.0, "nublado", Vector3(.75, 1.75, -1.35), Vector3(0, 1.38, -.15), 44)


func _cables() -> void:
	await _gesto("cables", "cables", 4.5, .9, 2.9, "nublado", Vector3(.95, 1.55, .25), Vector3(-.05, 1.35, -.45), 46)


## Empieza un trabajo de verdad, lo deja avanzar hasta [param x] y devuelve cuando está listo para filmar.
func _trabajo(j: Jugador, x: float) -> void:
	await _espera(10)
	Input.action_press("accion")
	await _espera(4)
	Input.action_release("accion")
	for k in 1200:
		if j.progreso >= x:
			return
		await _espera(1)


func _muerto(n: Noche) -> void:
	n.muerto = true
	n.objetivo_npc.quieto = true
	n.objetivo_npc.morir()
	n._ir_a_verter()


func _maletero() -> void:
	var n := await _noche("lluvia")
	var j := n.jugador
	_muerto(n)
	var p := Ciudad.centro(Vector2i(5, 5)) + Vector3(-10, 0, -25)
	_despejar(p, Vector3(25, 9, 12))
	var c := Coche.crear(n, p, PI / 2, 2)
	j.coger(n.objetivo_npc)
	j.global_position = p + Vector3(3.0, 0, 0)
	await _trabajo(j, .22)
	await _rodar("maletero", 2.3, func(t: float, x: float) -> void:
		_camara(p + Vector3(4.6, 1.5 + x * .2, 2.3 - x * .5), p + Vector3(2.3, .95, 0), 42))


func _pala() -> void:
	var n := await _noche("niebla")
	var j := n.jugador
	_muerto(n)
	j.coger(n.objetivo_npc)
	var q := n.vertederos[1]
	j.global_position = q.global_position
	await _trabajo(j, .24)
	var p := q.global_position
	await _rodar("pala", 4.4, func(t: float, x: float) -> void:
		_camara(p + Vector3(-1.9 + x * .7, .55 + x * .15, -3.3), p + Vector3(.05, .9, -.5), 41))


func _puerto() -> void:
	var n := await _noche("nublado")
	var j := n.jugador
	_muerto(n)
	j.coger(n.objetivo_npc)
	var q := n.vertederos[0]
	j.global_position = q.global_position
	await _trabajo(j, .70)
	var p := q.global_position
	await _rodar("puerto", 2.4, func(t: float, x: float) -> void:
		_camara(p + Vector3(-1.5, 1.05, 3.1 - x * .3), p + Vector3(.75, .5, 0), 44))


func _huida() -> void:
	var n := await _noche("lluvia")
	var j := n.jugador
	var c := Ciudad.centro(Vector2i(3, 4)) + Vector3(-20, 0, 25.0)
	_despejar(c + Vector3(20, 0, 0), Vector3(60, 9, 9))
	j.global_position = c
	j.guinada = -PI / 2
	var polis: Array[Npc] = []
	for k in 2:
		var a := Npc.crear(n, "policia", c + Vector3(-3.3 - k * 1.1, 0, -1.5 + k * 2.7), 50 + k)
		a.vel_carrera = 6.4
		a.persigue = true
		polis.append(a)
	var coche := Coche.crear(n, c + Vector3(-11, 0, .2), -PI / 2, 0, true)
	coche.ruta = [c + Vector3(300, 0, 0)] as Array[Vector3]
	coche.sirena(true)
	Juego.mover = Vector2(0, -1)
	Input.action_press("correr")
	await _espera(18)
	await _rodar("huida", 3.0, func(t: float, x: float) -> void:
		j.aguante = 1.0
		for a in polis:
			a.persigue = true
			a.sin_ver = 0.0
		coche.crucero = 6.3
		coche.rapidez = 6.3
		Juego.mover = Vector2(0, -1)
		var p := _donde(j)
		_camara(p + Vector3(3.0, 1.0 + x * .25, 2.3 - x * .6), p + Vector3(-1.6, 1.1, -.35), 50))
	Juego.mover = Vector2.ZERO
	Input.action_release("correr")


func _choque() -> void:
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
	await _rodar("choque", 2.8, func(t: float, x: float) -> void:
		if not dado[0] and not rival.golpes.is_empty():
			dado[0] = true      # para sincronizar el sonido en el montaje
			FileAccess.open(carpeta + "/choque/golpe.txt", FileAccess.WRITE).store_string("%.3f" % t)
		Engine.time_scale = 1.0 if t < .62 else .45
		if rival.golpes.is_empty():
			mio.rapidez = 18.0
		var m := (_donde(mio) + _donde(rival)) / 2.0
		_camara(p + Vector3(-22.5, 1.1, 6.2), Vector3(clampf(m.x, p.x - 19.0, p.x - 9.0), .9, p.z), 42))
	Engine.time_scale = 1.0


# --- La caída ---
func _traicion() -> void:
	UI.automatico = false
	var n: Nivel = await _nivel("traicion", "lluvia", 40)
	n.cam.current = false
	await _rodar("traicion", 3.2, func(t: float, x: float) -> void:
		_camara(Vector3(.72 - x * .05, 1.74, 5.0 - x * .25), Vector3(.25, 1.5, -.2), 32))
	await _rodar("marcos", 2.6, func(t: float, x: float) -> void:
		_camara(Vector3(-.35 + x * .08, 1.66, 1.9 - x * .25), Vector3(.40, 1.60, -.2), 32, 3.0))
	UI.automatico = true


func _prision() -> void:
	Juego.zona_prision = 2
	var n: Nivel = await _nivel("prision", "despejado", 60)
	var j := n.jugador
	n.reiniciando = true
	for g: Npc in n.guardias:
		g.visible = false
		g.set_physics_process(false)
	for q: Punto in n.find_children("*", "Punto", true, false):
		q.visible = false
	j.global_position = Vector3(18.5, 0, 5.5)
	j.guinada = -PI / 2
	Juego.mover = Vector2(0, -1)
	Input.action_press("correr")
	for f: Dictionary in n.focos:
		f.disco.visible = false
		f.luz.visible = false
	var foco_v := SpotLight3D.new()
	foco_v.spot_range = 50.0
	foco_v.spot_angle = 7.5
	foco_v.spot_attenuation = .4
	foco_v.spot_angle_attenuation = .25
	foco_v.light_energy = 13.0
	foco_v.light_color = Color(1, .96, .86)
	foco_v.shadow_enabled = true
	n.add_child(foco_v)
	await _espera(12)
	await _rodar("patio", 3.0, func(t: float, x: float) -> void:
		var p := _donde(j)
		foco_v.look_at_from_position(Vector3(33, 11, -13), p + Vector3(lerpf(-2.5, 1.0, x), 0, lerpf(5.5, -2.2, x)))
		_camara(p + Vector3(3.3, 1.0 + x * .2, -1.3 + x * .6), p + Vector3(-.8, 1.25, 0), 48))
	Input.action_release("correr")
	Juego.mover = Vector2.ZERO
	foco_v.visible = false
	j.global_position = Vector3(39.97 - float(Gesto.DIST.get("cizallas", .9)), 0, 12)
	j.figura.rotation.y = -PI / 2
	var l := OmniLight3D.new()
	l.position = Vector3(37.8, 2.6, 14.2)
	l.light_color = Color(.75, .85, 1)
	l.light_energy = 2.2
	l.omni_range = 7.0
	n.add_child(l)
	await _espera(12)
	var g := Gesto.crear("cizallas", j.figura, n, 6.5)
	for k in 30:
		g.avanzar(k / FPS / 6.5)
		await _espera(1)
	await _rodar("valla", 2.6, func(t: float, x: float) -> void:
		g.avanzar((1.25 + t) / 6.5)
		_camara(Vector3(38.1, 1.5, 14.1 - x * .3), Vector3(39.35, 1.1, 12), 44))


func _granja() -> void:
	var n: Nivel = await _nivel("granja", "despejado", 40)
	var j := n.jugador
	for k in 5:
		for h in 4:
			var q := Recursos.modelo("planta")
			q.position = Vector3(-6 + k * 2.4, .12, -5.6 - h * 1.5)
			n.add_child(q)
	for q: Punto in n.find_children("*", "Punto", true, false):
		q.visible = false
	j.global_position = Vector3(-4.8, 0, -2.0)
	j.guinada = 0.0
	j.camina = true
	Juego.mover = Vector2(0, -1)
	await _espera(10)
	for q: Punto in n.find_children("*", "Punto", true, false):
		q.visible = false
	await _rodar("granja", 3.6, func(t: float, x: float) -> void:
		var p := _donde(j)
		_camara(p + Vector3(.9, 1.5 + x * .3, 3.6 + x * .6), p + Vector3(-.1, 1.45, -3), 48))
	Juego.mover = Vector2.ZERO

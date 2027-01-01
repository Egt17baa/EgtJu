# SPDX-License-Identifier: AGPL-3.0-or-later
extends Nivel
## Fuga en tres zonas. Un guardia que te reconoce te devuelve al inicio de la zona.

const INICIOS := [Vector3(-35.5, 0, 24), Vector3(-17, 0, 0), Vector3(9, 0, 27)]
var zona := 0
var intentos := 0
var guardias: Array[Npc] = []
var focos: Array[Dictionary] = []
var reiniciando := false
var acabado := false
var t := 0.0
var pared := Recursos.tex(Color(.38, .4, .37), "hormigon", 3.0)
var oscuro := Recursos.tex(Color(.2, .21, .22), "revoco", 2.0, .7)


func _ready() -> void:
	ambientar(true, 0.006)
	entorno.ambient_light_energy *= 1.5
	entorno.ambient_light_energy = 0.85
	preparar(44, 36)
	Sonido.poner_ambiente("ambiente_noche")
	caja(Vector3(0, -.1, 0), Vector3(200, .2, 200), Recursos.tex(Color(.15, .155, .15), "asfalto", 4.0))
	caja(Vector3(-22, .01, 0), Vector3(56, .02, 68), Recursos.tex(Color(.27, .27, .24), "losa", 3.0, .6))
	# muros exteriores y divisiones
	for w in [[0, -34, 80, 1], [0, 34, 80, 1], [-40, 0, 1, 68]]:
		muro(Vector3(w[0], 0, w[1]), w[2], w[3], 4.5, pared)
	_pared_puerta(-21, 0)
	_pared_puerta(5, 27)
	# bloque de celdas
	for k in 9:
		var z := -21.0 + k * 6.0
		muro(Vector3(-36, 0, z), 7, .6, 3.2, pared)
		if k < 8:
			var cama := Recursos.modelo("litera")
			cama.position = Vector3(-38.4, 0, z + 4)
			add_child(cama)
			if k != 7:
				_verja(Vector3(-32.5, 0, z + 3), true)
	for z in [-16.0, -4.0, 8.0, 20.0]:
		muro(Vector3(-26, 0, z), 2, 2, 3.4, oscuro)
	muro(Vector3(-29, 0, -24), 5, .6, 3.2, pared)   # caseta del guardia
	_mueble(Vector3(-31, 0, -31), 3, 1.4, 1)
	# taller: estanterías y mesas
	for x in [-15.0, -7.0, 1.0]:
		for z in [-24.0, -12.0, 8.0, 20.0]:
			_mueble(Vector3(x, 0, z), 2, 7, 2.3)
	for z in [-2.0, 28.0]:
		_mueble(Vector3(-3, 0, z), 5, 1.6, 1)
	# patio
	for p in [Vector3(15, 0, 18), Vector3(25, 0, 10), Vector3(14, 0, 2), Vector3(27, 0, -6), Vector3(16, 0, -14), Vector3(30, 0, 22), Vector3(33, 0, -18), Vector3(22, 0, -24)]:
		_mueble(p, 4, 2, 1.7)
	for z in [-30.0, 30.0]:
		var to := Recursos.modelo("torreta")
		to.position = Vector3(36, 0, z)
		add_child(to)
		obstaculo(to.position, 3, 3, 10)
	for k in 17:
		_verja(Vector3(40, 0, -32 + k * 4), true)
	for p in [Vector3(-27, 3.5, 24), Vector3(-27, 3.5, -8), Vector3(-7, 3.5, 14), Vector3(-7, 3.5, -18), Vector3(20, 6, 0)]:
		var l := OmniLight3D.new()
		l.position = p
		l.light_color = Color(.85, .95, 1)
		l.omni_range = 17
		l.light_energy = 1.6
		add_child(l)
	zona = Juego.zona_prision
	jugador = Jugador.crear(self, "preso", INICIOS[zona], -PI / 2)
	UI.mostrar_hud(self)
	_fuga.call_deferred()


var puertas := {}


func _pared_puerta(x: float, zp: float) -> void:
	var a := -34.0
	muro(Vector3(x, 0, (a + zp - 2) / 2), 1, zp - 2 - a, 4.5, pared)
	muro(Vector3(x, 0, (zp + 2 + 34) / 2), 1, 34 - zp - 2, 4.5, pared)
	puertas[x] = muro(Vector3(x, 0, zp), .5, 3.9, 3, Recursos.color(Color(.45, .12, .08)))


func _abrir(x: float) -> void:
	if not puertas.has(x):
		return
	var p: Array = puertas[x]
	marcar(p[0].position, .5, 3.9, false)
	p[0].queue_free()
	p[1].queue_free()
	puertas.erase(x)
	# las esquinas junto a la puerta siguen siendo pared
	for s in [-3.0, 3.0]:
		marcar(Vector3(x, 0, (0.0 if x < 0 else 27.0) + s), 1, 2, true, 0.0)
	Sonido.tocar("golpe", -8.0, 1.6)


func _verja(p: Vector3, solida: bool) -> void:
	var v := Recursos.modelo("verja")
	v.position = p
	v.rotation.y = PI / 2
	v.scale.x = 1.0 if absf(p.x) > 39.0 else 1.35
	add_child(v)
	if solida:
		# las rejas cortan el paso, también de un salto, pero no la vista
		marcar(p, .2, 4.0 if p.x > 0 else 5.4, true)
		colision(p + Vector3(0, 1.6, 0), Vector3(.25, 3.2, 4.0 if p.x > 0 else 5.4), mobiliario)


func _mueble(p: Vector3, w: float, d: float, h: float) -> void:
	muro(p, w, d, h, oscuro)


func _process(dt: float) -> void:
	super(dt)
	if Juego.bloqueado:
		return
	t += dt
	for f in focos:
		var c: Vector3 = f.centro + Vector3(sin(t * f.v + f.fase) * f.rx, 0, sin(t * f.v * 1.37 + f.fase) * f.rz)
		f.luz.look_at_from_position(f.origen, c)
		f.disco.position = c + Vector3(0, .06, 0)
		var dentro: bool = Vector2(jugador.global_position.x - c.x, jugador.global_position.z - c.z).length() < 3.4
		# a cubierto del foco si hay un obstáculo entre medias y vas agachado
		if dentro and jugador.agachado and not linea_libre(f.origen):
			dentro = false
		f.alerta = clampf(f.alerta + (dt * 1.5 if dentro else -dt), 0.0, 1.0)
		if f.alerta >= 1.0:
			pillado(null)


func alerta_maxima() -> float:
	var m := super()
	for f in focos:
		m = maxf(m, f.alerta)
	return m


func _guardia(ruta: Array, alc := 11.0, pausa := 1.2, v := 1.7) -> void:
	var g := Npc.crear(self, "guardia", ruta[0], guardias.size() + 5)
	g.ruta.assign(ruta)
	g.i_ruta = 1
	g.vel = v
	g.pausa_ruta = pausa
	g.vigilar(alc, 0.58, 1.15)
	guardias.append(g)


func _foco(origen: Vector3, centro_f: Vector3, rx: float, rz: float, v: float, fase: float) -> void:
	var l := SpotLight3D.new()
	l.spot_range = 60
	l.spot_angle = 9
	l.light_energy = 14
	add_child(l)
	var d := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 3.4
	c.bottom_radius = 3.4
	c.height = .02
	c.material = Recursos.brillo(Color(1, .95, .7), 1.0, .22)
	d.mesh = c
	add_child(d)
	focos.append({"luz": l, "disco": d, "origen": origen, "centro": centro_f, "rx": rx, "rz": rz, "v": v, "fase": fase, "alerta": 0.0})


func _vigilancia() -> void:
	t = 0.0
	for g in guardias:
		g.queue_free()
	guardias.clear()
	for f in focos:
		f.luz.queue_free()
		f.disco.queue_free()
	focos.clear()
	match zona:
		0:
			_guardia([Vector3(-29, 0, 31), Vector3(-29, 0, -21)], 12.0, 2.0, 2.0)
			_guardia([Vector3(-23.3, 0, -20), Vector3(-23.3, 0, 30)], 12.0, 2.5, 1.7)
			_guardia([Vector3(-25, 0, -27), Vector3(-25, 0, -31), Vector3(-29, 0, -28)], 7.0, 3.0, 1.0)
		1:
			_guardia([Vector3(-11, 0, -30), Vector3(-11, 0, 30)], 12.0, 1.5, 2.1)
			_guardia([Vector3(-3, 0, 24), Vector3(-3, 0, 4)], 11.0, 1.5, 1.8)
			_guardia([Vector3(-18, 0, -30), Vector3(3, 0, -30), Vector3(3, 0, -4), Vector3(-18, 0, -5)], 11.0, 1.0, 1.9)
			_guardia([Vector3(3.2, 0, 14), Vector3(-18, 0, 14)], 10.0, 2.5, 1.7)
		2:
			_guardia([Vector3(10, 0, 10), Vector3(36, 0, 14)], 12.0, 1.5, 2.0)
			_guardia([Vector3(36, 0, -10), Vector3(9, 0, -8)], 12.0, 1.5, 2.0)
			_guardia([Vector3(20, 0, -29), Vector3(29, 0, -20), Vector3(27, 0, -29)], 9.0, 2.5, 1.5)
			_foco(Vector3(36, 9.5, -30), Vector3(22, 0, -10), 11, 12, .42, 0.0)
			_foco(Vector3(36, 9.5, 30), Vector3(24, 0, 14), 10, 11, .5, 2.0)


func _fuga() -> void:
	await tick
	_vigilancia()
	if zona == 0:
		await UI.conversar([
			["", "Módulo de alta seguridad. Dicen que nadie ha salido de aquí andando."],
			["Tú", "(%s)" % ("Cuatro nombres. No pienso morirme antes que ellos." if Juego.ruta == "malo" else "No quiero vengarme de nadie. Solo quiero que se callen las voces. Y aquí dentro gritan.")]])
		var c := poner_punto(Punto.crear("Forzar la cerradura de la celda", 2.2, 4.5).en_pared("ganzua", Vector3(-32.5, 0, 24.5), Vector3(-1, 0, 0)), Vector3(-32.6, 0, 24.5))
		c.ilegal = true
		_verja_celda()
		fijar_objetivo("Fuerza la cerradura cuando no miren", c)
		await c.usado
		c.queue_free()
		_abrir_celda()
		var k := poner_punto(Punto.crear("Robar la tarjeta", 2.0, 1.8).en_pared("coger", Vector3(-31, 0, -30.3), Vector3(0, 0, 1)), Vector3(-31, 0, -29.4))
		k.ilegal = true
		fijar_objetivo("Roba la tarjeta de la caseta de guardia", k)
		await k.usado
		k.queue_free()
		UI.aviso("Tienes la tarjeta.")
		var p := poner_punto(Punto.crear("Abrir con la tarjeta", 2.4, 1.6).en_pared("tarjeta", Vector3(-21.25, 0, 0), Vector3(-1, 0, 0)), Vector3(-22.3, 0, 0))
		fijar_objetivo("Llega a la puerta del taller", p)
		await p.usado
		p.queue_free()
		_avanzar(1)
	if zona == 1:
		_abrir(-21)
		var a := poner_punto(Punto.crear("Coger las cizallas", 2.0, 1.8).hacer("coger"), Vector3(1, 0, -31))
		a.ilegal = true
		fijar_objetivo("Busca unas cizallas en el taller", a)
		await a.usado
		a.queue_free()
		var p := poner_punto(Punto.crear("Forzar la puerta del patio", 2.4, 5.0).en_pared("palanca", Vector3(4.75, 0, 27), Vector3(-1, 0, 0)), Vector3(3.7, 0, 27))
		p.ilegal = true
		fijar_objetivo("Fuerza la puerta del patio", p)
		await p.usado
		p.queue_free()
		_avanzar(2)
	_abrir(5)
	jugador.global_position.x = maxf(jugador.global_position.x, 7.0)
	cuadro(Vector3(12, 0, -30.6), Vector3(0, 0, 1), true)
	var e := poner_punto(Punto.crear("Cortar la corriente de la valla", 2.4, 5.0).en_pared("cables", Vector3(12, 0, -30.6), Vector3(0, 0, 1)), Vector3(12, 0, -30))
	e.ilegal = true
	fijar_objetivo("Corta la corriente de la valla", e)
	await e.usado
	e.queue_free()
	UI.aviso("La valla está muerta. Corre.")
	var v := poner_punto(Punto.crear("Cortar la valla", 2.6, 6.5).en_pared("cizallas", Vector3(39.97, 0, 12), Vector3(-1, 0, 0)), Vector3(38.2, 0, 12))
	v.ilegal = true
	fijar_objetivo("Corta la valla y escapa", v)
	await v.usado
	acabado = true
	Sonido.tocar("exito")
	await UI.conversar([["", "Al otro lado de la valla solo hay oscuridad y once kilómetros hasta la ciudad."], ["", "Corres hasta que dejas de oír los perros. Delante, dos carreteras: una vuelve a la ciudad."]])
	# el final lo decide quien juega, haya caído como haya caído
	var r := await UI.elegir("¿Qué camino tomas?", ["Volver a la ciudad\nVengarte de los cuatro policías que te detuvieron · final malo", "Irte lejos\nDejarlo todo atrás y empezar de cero · final bueno"], "Esta decisión elige el final.")
	Juego.ruta = "malo" if r == 0 else "bueno"
	await UI.decir("Tú", "(Rivas. Duarte. Salcedo. Marcos.)" if r == 0 else "(La otra no lleva a ninguna parte. Perfecto.)")
	Juego.ir(Juego.FINALES[Juego.ruta])


var celda_nodos: Array = []


func _verja_celda() -> void:
	var v := Recursos.modelo("verja")
	v.position = Vector3(-32.5, 0, 24)
	v.rotation.y = PI / 2
	v.scale.x = 1.35
	add_child(v)
	celda_nodos = [v, colision(Vector3(-32.5, 1.6, 24), Vector3(.25, 3.2, 5.4), mobiliario)]


func _abrir_celda() -> void:
	for n in celda_nodos:
		n.queue_free()
	celda_nodos.clear()
	Sonido.tocar("golpe", -12.0, 1.8)


func _avanzar(z: int) -> void:
	zona = z
	Juego.zona_prision = z
	Juego.guardar()
	Sonido.tocar("exito", -4.0)
	UI.aviso("Zona %d de 3. Progreso guardado." % (z + 1))
	_vigilancia()


func es_sospechoso(_n: Npc) -> bool:
	# dentro de la celda solo sospechan si te ven forzando la cerradura
	if not celda_nodos.is_empty():
		return jugador.ilegal
	return true


func alertado(n: Npc) -> void:
	pillado(n)


func pillado(_por: Node3D) -> void:
	if reiniciando or acabado:
		return
	reiniciando = true
	jugador.dejar_trabajo()
	intentos += 1
	Sonido.tocar("alerta")
	await UI.decir("Guardia", ["¿Adónde vas? De vuelta, y esta vez con recuerdo.", "¡Preso fuera de zona! ¡Al suelo!", "Otra vez tú. ¿No te cansas?"][intentos % 3])
	await UI.fundir(1.0, 0.25)
	jugador.global_position = INICIOS[zona]
	jugador.velocity = Vector3.ZERO
	jugador.agachado = false
	jugador.reset_physics_interpolation()
	_vigilancia()
	reiniciando = false
	UI.fundir(0.0, 0.4)

# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## Comprueba casos concretos que las partidas automáticas no cubren.
## Uso: godot --headless --fixed-fps 60 --path juego pruebas/reglas.tscn
## Usa el archivo de guardado real, así que lo aparta y lo repone al terminar.

var mal := 0
var m: Node


func _comprobar(que: String, ok: bool) -> void:
	print("  ", "ok   " if ok else "FALLO", " ", que)
	mal += 0 if ok else 1


func _f(n: int) -> void:
	for k in n:
		await get_tree().physics_frame


func _abrir(fase: String) -> Nivel:
	Juego.bloqueado = false
	Juego.ir(fase)
	await _f(40)
	return m.nivel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var copia := ""
	if FileAccess.file_exists(Juego.ARCHIVO):
		copia = FileAccess.get_file_as_string(Juego.ARCHIVO)
	UI.automatico = true
	m = load("res://main.tscn").instantiate()
	add_child(m)
	await _f(20)
	await _guardado()
	await _patrullas()
	await _vista()
	await _cuerpo()
	await _trabajos()
	await _choques()
	await _cualquier_coche()
	await _avisos()
	await _prision()
	await _voces()
	if copia != "":
		FileAccess.open(Juego.ARCHIVO, FileAccess.WRITE).store_string(copia)
	else:
		DirAccess.remove_absolute(Juego.ARCHIVO)
	print("RESULTADO reglas ", "OK" if mal == 0 else "FALLO")
	get_tree().quit(mal)


func _guardado() -> void:
	Juego.nueva()
	await _f(40)
	var n: Noche = await _abrir("noche")
	UI.automatico = false      # el diálogo de captura queda abierto, como si se cerrara la app ahí
	n.pillado(null)
	await _f(5)
	var d := Juego._leer()
	_comprobar("cerrar la app al ser capturado no devuelve la vida", int(d.vidas) == 2 and d.fase == "dia")
	UI.automatico = true
	while Juego.fase == "noche":
		UI.seguir.emit()
		await _f(2)
	await _f(40)
	Juego.vidas = 1
	n = await _abrir("noche")
	n.pillado(null)
	d = Juego._leer()
	_comprobar("la tercera captura guarda la traición", d.fase == "traicion" and int(d.vidas) == 0)
	await _f(60)
	Juego.terminar()
	await _f(20)
	_comprobar("tras un final no queda partida que continuar", not Juego.hay_partida())
	Juego.nueva()
	await _f(20)


## De noche la policía ve algo más de 180°, también por el rabillo del ojo, pero no por la espalda.
func _vista() -> void:
	Juego.nueva()
	Juego.victimas = range(Noche.EXPEDIENTES.size()).filter(func(i: int) -> bool: return i != 0)
	await _f(40)
	var n: Noche = await _abrir("noche")
	n.clima.fijo = true
	n.clima.a = {"nubes": 0.0, "lluvia": 0.0, "niebla": 0.0, "viento": 0.0}
	var polis := get_tree().get_nodes_in_group("vigilantes").filter(func(v: Npc) -> bool: return v.policial)
	_comprobar("los %d policías de noche ven 180° o más" % polis.size(), polis.size() > 3 and polis.all(func(v: Npc) -> bool: return v.angulo >= PI / 2 and v.alcance >= 15.0))
	var j := n.jugador
	j.global_position = Ciudad.centro(Vector2i(3, 4)) + Vector3(0, 0, 25)
	await _f(3)
	var ve := func(grados: float, lejos: float) -> float:
		var d := Vector3(1, 0, 0)
		return n.visibilidad(j.global_position - d * lejos + Vector3.UP * 1.6, d.rotated(Vector3.UP, deg_to_rad(grados)), 16.0, Noche.VISTA)
	_comprobar("ve de frente a 15 m", ve.call(0.0, 15.0) > 0.0)
	_comprobar("ve a 90° de lado, y tarda más en darse cuenta", ve.call(90.0, 8.0) > 0.0 and ve.call(90.0, 8.0) < ve.call(0.0, 8.0))
	_comprobar("no ve por la espalda ni más allá de su alcance", ve.call(130.0, 8.0) == 0.0 and ve.call(0.0, 17.0) == 0.0)
	Juego.victimas = []


func _patrullas() -> void:
	var n: Noche = await _abrir("noche")
	n.jugador.global_position = Vector3(0, 0, 250)
	var c := Ciudad.centro(Vector2i(6, 3))
	for v: Npc in get_tree().get_nodes_in_group("vigilantes"):
		v.alcance = 0.0
	var g := n.patrulla(Vector2i(6, 3), 0)
	g.vigilar(0.0, .5, 1.0)
	await _f(2)
	g.investigar(c + Vector3(19, 0, 19))
	var dentro := 0
	for k in 60 * 45:
		await get_tree().physics_frame
		for r in n.bloques:
			if r.grow(-0.4).has_point(Vector2(g.global_position.x, g.global_position.z)):
				dentro += 1
	_comprobar("la patrulla no atraviesa edificios (%d fotogramas)" % dentro, dentro == 0)
	_comprobar("la patrulla retoma la ronda", g.investiga == Vector3.INF and g.velocidad_real > 0.5 or g.espera > 0.0)
	g.investigar(c + Vector3(9.5, 0, 9.5))   # dentro de un edificio: inalcanzable
	# a partir de ahí puede volver a ponerse en marcha: cualquier vecino que se asuste en la calle avisa a la patrulla
	var desiste := false
	for k in 60 * 20:
		await get_tree().physics_frame
		desiste = desiste or g.investiga == Vector3.INF
	_comprobar("no se congela si no puede llegar", desiste)
	g.vigilar(14.0, .5, 1.0)
	n.jugador.global_position = c + Vector3(0, 0, 9)   # callejón
	g.global_position = c + Vector3(0, 0, 19)
	g.persigue = true
	var cerca := 99.0
	for k in 60 * 6:
		await get_tree().physics_frame
		if not is_instance_valid(g):
			break
		cerca = minf(cerca, g.global_position.distance_to(Vector3(c.x, 0, c.z + 9)))
	_comprobar("un callejón no es refugio (%.1f m)" % cerca, cerca < 2.0)
	await _f(60)


func _cuerpo() -> void:
	Juego.vidas = 3
	var n: Noche = await _abrir("noche")
	for v: Npc in get_tree().get_nodes_in_group("vigilantes"):
		v.alcance = 0.0
	var j := n.jugador
	n.objetivo_npc.quieto = true
	j.global_position = n.objetivo_npc.global_position + Vector3(1, 0, 0)
	for q in n.objetivo_npc.get_children():
		if q is Punto:
			q.usar()
	await _f(10)
	for q in n.objetivo_npc.get_children():
		if q is Punto and not q.is_queued_for_deletion():
			q.usar()
	await _f(5)
	_comprobar("se carga el cuerpo", j.carga == n.objetivo_npc and n.vertederos.size() == 3)
	j.soltar_cuerpo()
	await _f(5)
	_comprobar("se puede soltar e irse a casa", j.carga == null and n.casa.disponible(j) and n.objetivo_npc.global_position.distance_to(j.global_position) < 1.6)
	j.coger(n.objetivo_npc)
	n._ir_a_verter()
	_comprobar("volver a cargarlo no duplica los vertederos", n.vertederos.size() == 3)


## Cavar: se puede dejar a medias, el cuerpo se queda allí y se retoma; al acabar desaparece.
func _trabajos() -> void:
	Juego.vidas = 3
	var n: Noche = await _abrir("noche")
	for v: Npc in get_tree().get_nodes_in_group("vigilantes"):
		v.alcance = 0.0
	var j := n.jugador
	n.objetivo_npc.quieto = true
	j.global_position = n.objetivo_npc.global_position + Vector3(1, 0, 0)
	for q in n.objetivo_npc.get_children():
		if q is Punto:
			q.usar()
	await _f(10)
	j.coger(n.objetivo_npc)
	n._ir_a_verter()
	# agacharse mientras lo metes en el maletero: el cuerpo acaba en el suelo, no en el aire
	var c: Coche = get_tree().get_first_node_in_group("mio")
	j.global_position = c.global_transform * Vector3(0, 0, 3.0)
	await _f(5)
	Input.action_press("accion")
	await _f(4)
	Input.action_release("accion")
	await _f(70)
	var metiendo := j.trabajo == c.maletero and c.tapa != null
	Input.action_press("agachar")
	await _f(3)
	Input.action_release("agachar")
	_comprobar("soltarlo a medio maletero lo deja en el suelo (%.2f)" % n.objetivo_npc.global_position.y, metiendo and j.carga == null and j.gesto == null and n.objetivo_npc.visible and n.objetivo_npc.global_position.y < .4)
	j.coger(n.objetivo_npc)
	# arrepentirse nada más empezar: queda tendido y se puede volver a cargar
	var q: Punto = n.vertederos[1]
	j.global_position = q.global_position
	await _f(5)
	Input.action_press("accion")
	await _f(50)
	Input.action_release("accion")
	Juego.mover = Vector2(0, 1)
	await _f(20)
	Juego.mover = Vector2.ZERO
	var cadera: Vector3 = n.objetivo_npc.global_transform * Vector3(0, .93, 0)
	_comprobar("dejarlo enseguida no deja el cuerpo en el aire (%.2f)" % cadera.y, j.trabajo == null and cadera.y < .5)
	j.global_position = Vector3(cadera.x, 0, cadera.z) + (cadera - q.global_position).slide(Vector3.UP).normalized() * 1.0
	await _f(5)
	_comprobar("se puede volver a cargar", j.objetivo_accion != null and j.objetivo_accion.gesto == "cargar")
	j.coger(n.objetivo_npc)
	j.global_position = q.global_position + Vector3(.5, 0, .8)
	await _f(5)
	Input.action_press("accion")
	await _f(4)
	Input.action_release("accion")       # basta un toque
	await _f(60 * 5)
	_comprobar("con un toque empieza a cavar y deja el cuerpo en el suelo", j.trabajo == q and j.gesto != null and j.carga == null and n.objetivo_npc.visible and j.progreso > .2)
	_comprobar("el suelo se abre", n._con_fosa)
	Juego.mover = Vector2(0, 1)
	await _f(20)
	Juego.mover = Vector2.ZERO
	await _f(50)
	_comprobar("moverse lo interrumpe y queda a medias", j.trabajo == null and q.avance > .2 and j.figura.gesto == null and is_instance_valid(n.objetivo_npc))
	j.global_position = q.global_position
	await _f(5)
	Input.action_press("accion")
	await _f(10)
	_comprobar("se retoma donde estaba", j.trabajo == q and j.progreso >= 0.0)
	await _f(60)
	_comprobar("sigue avanzando", j.progreso > .25)
	await _f(60 * 13)
	Input.action_release("accion")
	_comprobar("al terminar no queda cuerpo y el suelo se cierra", n.resuelto and not is_instance_valid(n.objetivo_npc) and not n._con_fosa)


## Chocar empuja y abolla al otro coche, y quien lo conduce se queda parado un rato.
func _choques() -> void:
	Juego.nueva()
	await _f(40)
	var n: Noche = await _abrir("noche")
	for v: Npc in get_tree().get_nodes_in_group("vigilantes"):
		v.alcance = 0.0
	var mio: Coche = get_tree().get_first_node_in_group("mio")
	n.trafico.clear()
	for caso: String in ["aparcado", "en marcha"]:
		var p := Ciudad.centro(Vector2i(4, 4)) + Vector3(0, 0, -25)
		for o: Coche in get_tree().get_nodes_in_group("coches"):
			if o != mio and o.global_position.distance_to(p) < 40.0:
				o.queue_free()
		await _f(2)
		n.jugador.bajar() if n.jugador.coche else null
		mio.global_position = p + Vector3(12, 0, 0)
		mio.rotation.y = PI / 2
		n.jugador.global_position = mio.global_position + Vector3(0, 0, 2)
		await _f(2)
		n.jugador._subir_cercano()
		var o := Coche.crear(n, p, PI / 2 + (.25 if caso == "aparcado" else 0.0), 2)
		if caso == "en marcha":
			o.ruta = [p + Vector3(-60, 0, 0), p + Vector3(-70, 0, 0)] as Array[Vector3]
			o.crucero = 3.0
		await _f(2)
		var dano0 := mio.dano
		var de := o.global_position
		mio.rapidez = 17.0
		var freno := 17.0
		for k in 90:
			await _f(1)
			freno = minf(freno, mio.rapidez)
		_comprobar("%s: sale empujado (%.1f m)" % [caso, o.global_position.distance_to(de)], o.global_position.distance_to(de) > 1.5)
		_comprobar("%s: los dos coches se abollan" % caso, not o.golpes.is_empty() and not mio.golpes.is_empty() and mio.dano > dano0 and o.dano > .05)
		_comprobar("%s: el golpe te frena (%.1f)" % [caso, freno], freno < 9.0)
		if caso == "en marcha":
			_comprobar("quien conduce se para", o.aturdido > 0.0)
			await _f(60 * 9)
			_comprobar("y luego sigue su camino", o.aturdido <= 0.0 and o.rapidez > .5)
		o.queue_free()


## De día y de noche se puede subir a cualquier coche; si lleva gente, se baja.
func _cualquier_coche() -> void:
	for fase: String in ["dia", "noche"]:
		Juego.nueva()
		await _f(40)
		var n: Ciudad = await _abrir(fase)
		var j := n.jugador
		for v: Npc in get_tree().get_nodes_in_group("vigilantes"):
			v.alcance = 0.0
		var polis := get_tree().get_nodes_in_group("coches").filter(func(o: Coche) -> bool: return o.policial and not o is Barco and not o is Aeronave)
		if fase == "dia":
			var ruedan := polis.filter(func(o: Coche) -> bool: return o.con_gente()).size()
			_comprobar("pocas patrullas de día (%d, %d circulando)" % [polis.size(), ruedan], polis.size() <= 8 and ruedan >= 1 and ruedan <= 3)
		var casos := {"aparcado": null, "en marcha": null, "patrulla": null}
		for o: Coche in get_tree().get_nodes_in_group("coches"):
			if o.is_in_group("mio") or o.cerrado or o is Barco or o is Aeronave or o.global_position.z > 850.0:      # más allá espera turno el tráfico, fuera del mapa
				continue
			if o.con_gente():
				casos["patrulla" if o.policial else "en marcha"] = o
			elif not o.policial:
				casos["aparcado"] = o
		for k: String in casos:
			var o: Coche = casos[k]
			if o == null:
				_comprobar("%s: no hay coche «%s»" % [fase, k], fase == "noche" and k == "patrulla")
				continue
			var gente := o.con_gente()
			if gente:
				o.rapidez = 0.0
				o.aturdido = 1.0
			for d: Vector3 in [Vector3(-2.0, 0, 0), Vector3(2.0, 0, 0), Vector3(0, 0, -3.2)]:
				j.global_position = o.global_transform * d
				if n.libre(j.global_position):
					break
			await _f(2)
			var cerca := func() -> int:
				return get_tree().get_nodes_in_group("npcs").filter(func(x: Npc) -> bool: return not x.muerto and x.global_position.distance_to(o.global_position) < 4.5).size()
			var antes: int = cerca.call()
			j._subir_cercano()
			_comprobar("%s: se sube (%s)" % [fase, k], j.coche == o)
			if gente:
				_comprobar("%s: el conductor se baja (%s)" % [fase, k], cerca.call() > antes and o not in n.trafico)
			Juego.mover = Vector2(0, -1)
			await _f(40)
			Juego.mover = Vector2.ZERO
			_comprobar("%s: y se conduce (%.1f)" % [fase, o.rapidez], o.rapidez > 1.0)
			o.rapidez = 0.0
			j.bajar()
			if gente and j.coche == null:
				j.global_position = Ciudad.centro(Vector2i(0, 0)) + Vector3(20, 0, 20) if o.global_position.x > 0.0 else Ciudad.centro(Vector2i(8, 8)) + Vector3(-20, 0, 20)
				for espera in 60:      # si no encuentra hueco libre a la primera, lo reintenta
					await _f(10)
					if o in n.trafico and o.con_gente():
						break
				_comprobar("%s: el abandonado vuelve al tráfico (%s)" % [fase, k], o in n.trafico and o.con_gente())


func _avisos() -> void:
	Juego.pruebas = {"camaras": 30, "testigos": 4}
	var n: Noche = await _abrir("noche")
	for v: Npc in get_tree().get_nodes_in_group("vigilantes"):
		v.alcance = 0.0
	var cab: Punto = null
	for q in get_tree().get_nodes_in_group("puntos"):
		if q.texto == "Dar un aviso falso" and cab == null:
			cab = q
	_comprobar("hay cabina para avisos falsos", cab != null)
	if cab:
		var g := n.patrulla(Vector2i(6, 3), 0)
		g.vigilar(0.0, .5, 1.0)
		g.global_position = cab.global_position + Vector3(4, 0, 0)
		await _f(2)
		var sitio := cab.global_position
		cab.usar()
		await _f(60 * 10)
		_comprobar("el aviso falso aleja a la patrulla (%.0f m)" % g.global_position.distance_to(sitio), g.global_position.distance_to(sitio) > 15.0)
	n._sala_de_pruebas()
	await _f(3)
	for q in get_tree().get_nodes_in_group("puntos"):
		if q.texto == "Forzar la sala de pruebas":
			_comprobar("la puerta trasera es accesible", n.libre(q.global_position))
			q.usar()
	_comprobar("robar pruebas baja la más grave", Juego.pruebas.camaras == 15 and Juego.pruebas.testigos == 4)
	Juego.pruebas = {}


func _prision() -> void:
	Juego.ruta = "bueno"
	Juego.zona_prision = 0
	var n: Nivel = await _abrir("prision")
	var p := n.jugador.global_position
	_comprobar("se empieza dentro de la celda", p.z > 21.6 and p.z < 26.4 and p.x < -33.0)
	# los muebles de la celda no se atraviesan
	for q: Array in [["la litera", Vector3(-38.4, 0, 24.5), 0.0, Rect2(-39.4, 25.72, 2.0, .95)], ["el lavabo", Vector3(-38.2, 0, 22.3), PI / 2, Rect2(-39.5, 22.02, .5, .55)]]:
		n.jugador.trasladar(q[1], NAN, q[2] + (PI if q[0] == "la litera" else 0.0))
		Juego.mover = Vector2(0, -1)
		var dentro := false
		for k in 90:
			await _f(1)
			dentro = dentro or (q[3] as Rect2).has_point(Vector2(n.jugador.global_position.x, n.jugador.global_position.z))
		Juego.mover = Vector2.ZERO
		_comprobar("no se atraviesa " + q[0], not dentro and n.jugador.global_position.distance_to(q[1]) > .2)
	n.jugador.global_position = Vector3(38, 0, 12)
	Juego.mover = Vector2(1, 0)
	n.jugador.guinada = 0.0
	await _f(120)
	Juego.mover = Vector2.ZERO
	_comprobar("la valla está entera", n.jugador.global_position.x < 40.0)
	n.jugador.saltar(Vector3.RIGHT, false)
	Juego.mover = Vector2(1, 0)
	await _f(90)
	Juego.mover = Vector2.ZERO
	_comprobar("y no se salta", n.jugador.global_position.x < 40.0)
	n.jugador.global_position = Vector3(-33.1, 0, 24)
	n.jugador.saltar(Vector3.RIGHT, false)
	await _f(60)
	_comprobar("ni la reja de la celda", n.jugador.global_position.x < -32.5)


func _voces() -> void:
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://voces/guion.json"))
	var faltan := 0
	for f: Dictionary in g.frases:
		if Sonido.ruta_voz(f.personaje, f.texto) != "res://voces/%s.ogg" % f.id or not ResourceLoader.exists("res://voces/%s.ogg" % f.id):
			faltan += 1
	_comprobar("todas las frases del guion tienen locución (faltan %d de %d)" % [faltan, g.frases.size()], faltan == 0)
	UI.automatico = false
	var antes: bool = Sonido.voces_activas
	Sonido.voces_activas = true
	UI.decir("Policía", "¡Quieto! ¡Las manos donde pueda verlas!")
	await _f(3)
	_comprobar("el diálogo suena", Sonido.habla.playing)
	UI.seguir.emit()
	await _f(3)
	_comprobar("al pasar el diálogo se corta la voz", not Sonido.habla.playing and not UI.en_dialogo)
	Sonido.voces_activas = false
	UI.decir("Policía", "¡Quieto! ¡Las manos donde pueda verlas!")
	await _f(3)
	_comprobar("con las voces apagadas solo hay subtítulo", not Sonido.habla.playing and UI.en_dialogo)
	UI.seguir.emit()
	await _f(2)
	Sonido.voces_activas = antes
	OS.delay_msec(300)      # el hilo de audio va en tiempo real: que suelte la última voz antes de salir
	await _f(5)
	UI.automatico = true

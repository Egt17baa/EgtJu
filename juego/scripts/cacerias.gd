# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Cacerias
## Cacerías fuera de la manzana de siempre: el puente, el parque, la cascada, la terminal y un taxi que no lo es.

const MODOS := ["puente", "corredor", "cascada", "megafonia", "taxi"]
const BARANDILLA := Costa.PUENTE_Z + 7.1


static func _libre(n: Noche, p: Vector3) -> Vector3:
	var c := n.celda_libre(p, 12)
	var q := Vector3(c.x + .5, p.y, c.y + .5) * Vector3(Nivel.CELDA, 1, Nivel.CELDA)
	q.y = n.suelo(Vector3(q.x, 60.0 if p.y == 0.0 else p.y + 2.0, q.z))
	return q


static func ruta(n: Noche) -> Array[Vector3]:
	var r: Array[Vector3] = []
	match n.modo:
		"puente":
			for x: float in [340.0, 361.0, 382.0, 361.0]:
				r.append(Vector3(x, Costa.perfil(x), BARANDILLA))
		"corredor":
			var c: Array = Campo.d.paseos[0]
			for k in range(4, c.size() - 4, 3):
				r.append(_libre(n, Vector3(c[k][0], 0, c[k][1])))
			for k in range(r.size() - 2, 0, -1):
				r.append(r[k])
		"cascada":
			for p: Vector2 in [Vector2(-632.5, -55), Vector2(-641, -54), Vector2(-632.5, -55), Vector2(-649, -54)]:      # del borde al sendero
				r.append(_libre(n, Vector3(p.x, 0, p.y)))
		"megafonia":
			r.append(Vector3(40, 0, 297))
		"taxi":
			r = n.acera(n.manzana_a(n.frente_casa(), 2, 3))
	return r


static func preparar(n: Noche, r: Array[Vector3]) -> void:
	var o := n.objetivo_npc
	match n.modo:
		"puente":
			o.vel = 1.0
			o.pausa_ruta = 9.0
			_asomado(n, Vector3(0, 0, 1))
			_empujon(n, "Empujarlo al agua", func() -> Vector3: return Vector3(0, 0, 1) if o.global_position.z > BARANDILLA - .8 else Vector3.ZERO)
			n._escolta(Vector3(312, Costa.perfil(312.0), BARANDILLA - 1.0), [Vector3(312, Costa.perfil(312.0), BARANDILLA - 1.0), Vector3(330, Costa.perfil(330.0), BARANDILLA - 1.0)] as Array[Vector3], 561).pausa_ruta = 6.0
			n.fijar_objetivo("Busca a %s en lo alto del puente" % n.nombre, o)
			UI.aviso("Está asomado a la barandilla. Debajo solo hay agua.")
		"corredor":
			o.vel = 3.1
			o.pausa_ruta = 0.0
			_cordones(n)
			n.fijar_objetivo("Espera a %s en el Parque de la Ribera" % n.nombre, o)
			UI.aviso("Corre más que tú andando. Cada poco se para a atarse los cordones.")
		"cascada":
			o.vel = .9
			o.pausa_ruta = 10.0
			_asomado(n, Vector3(1, 0, 0))
			_empujon(n, "Empujarlo por la cascada", func() -> Vector3: return Vector3(1, 0, 0) if o.global_position.distance_to(r[0]) < 1.1 else Vector3.ZERO)
			n.fijar_objetivo("Sube al Salto y busca a %s" % n.nombre, o)
			UI.aviso("Carretera del oeste y sendero arriba. El agua tapa los pasos, también los tuyos.")
		"megafonia":
			_esconder(n)
			n._escolta(Vector3(24, 0, 295), [Vector3(24, 0, 295), Vector3(6, 0, 295)] as Array[Vector3], 562).pausa_ruta = 7.0
			var cab := n._cabina(_libre(n, Vector3(-44, 0, 288)), "Llamar a información")
			n.fijar_objetivo("Está dentro de la terminal. Hazle salir: llama desde la cabina", cab)
			cab.usado.connect(_llamado.bind(n, cab))
		"taxi":
			o.quieto = true
			_esperar_taxi(n)
			n.fijar_objetivo("Recoge a %s con un coche: cree que eres su taxi" % n.nombre, o)


## Mientras está parado mira hacia fuera, no por donde ha venido.
static func _asomado(n: Noche, hacia: Vector3) -> void:
	var o := n.objetivo_npc
	while is_instance_valid(o) and not n.muerto and not n.terminado:
		await n.tick
		if is_instance_valid(o) and not Juego.bloqueado and not n.muerto and o.espera > 0.0 and o.alerta <= .05 and not o.huye and o.investiga == Vector3.INF:
			o.mirar_a(o.global_position + hacia, n.get_process_delta_time())


static func _empujon(n: Noche, texto: String, hacia: Callable) -> void:
	var e := Punto.crear(texto, 1.9, 0.0, Color.TRANSPARENT)
	e.ilegal = true
	e.prioridad = 3
	e.condicion = func() -> bool: return not n.muerto and n._por_la_espalda() and (hacia.call() as Vector3) != Vector3.ZERO
	n.objetivo_npc.add_child(e)
	e.usado.connect(func() -> void:
		var d: Vector3 = hacia.call()
		var q: Punto = null
		for x in n.objetivo_npc.get_children():
			if x is Punto and x != e:
				q = x
		n._empujar(q, e, d))


static func _cordones(n: Noche) -> void:
	var o := n.objetivo_npc
	var t := 0.0
	while is_instance_valid(o) and not n.muerto and not n.terminado:
		await n.tick
		if Juego.bloqueado or not is_instance_valid(o) or n.muerto:
			continue
		if o.huye or o.ko > 0.0 or o.investiga != Vector3.INF:
			if o.quieto:
				o.quieto = false
				o.agachar(false)
			continue
		t += n.get_process_delta_time()
		if t > 14.0 and not o.quieto:
			o.quieto = true
			o.agachar()
		elif t > 23.0:
			t = 0.0
			o.agachar(false)
			o.quieto = false


static func _esconder(n: Noche) -> void:
	var o := n.objetivo_npc
	n.encerrado = true
	o.ruta.clear()
	o.quieto = true
	o.visible = false
	o.vigila = false
	o.alerta = 0.0
	o.investiga = Vector3.INF
	o.puntos_busca.clear()
	o.global_position.y = -30.0
	o.process_mode = Node.PROCESS_MODE_DISABLED      # si no, vuelve al suelo y se choca con él sin verlo


static func _aparecer(n: Noche, p: Vector3, alcance: float) -> void:
	var o := n.objetivo_npc
	o.process_mode = Node.PROCESS_MODE_INHERIT
	o.global_position = p
	o.reset_physics_interpolation()
	o.visible = true
	o.vigila = true
	o.alcance = alcance
	n.encerrado = false


static func _llamado(n: Noche, cab: Punto) -> void:
	cab.queue_free()
	if n.muerto:
		return
	await UI.decir("Megafonía", "Don Aurelio Conde, acuda al aparcamiento. Su chófer le espera en el lado este.")
	await n.get_tree().create_timer(5.0, false).timeout
	if not n.is_inside_tree() or n.muerto or n.terminado or not is_instance_valid(n.objetivo_npc):
		return
	var o := n.objetivo_npc
	_aparecer(n, Vector3(24, 0, 297.4), 7.0)
	o.quieto = false
	o.ruta = [_libre(n, Vector3(47, 0, 297)), _libre(n, Vector3(56, 0, 306)), _libre(n, Vector3(57, 0, 300))] as Array[Vector3]
	o.i_ruta = 0
	o.pausa_ruta = 14.0
	n.fijar_objetivo("%s sale solo: está oscuro al este de la terminal" % n.nombre, o)


## Sube atrás creyendo que es su taxi y se baja donde lo dejes: mejor que no haya nadie.
static func _esperar_taxi(n: Noche) -> void:
	var o := n.objetivo_npc
	var j := n.jugador
	while true:
		await n.tick
		if not is_instance_valid(o) or n.muerto or n.terminado or o.huye or o.ko > 0.0:
			return
		if not Juego.bloqueado and j.coche and not j.coche is Barco and not j.coche is Aeronave and absf(j.coche.rapidez) < 1.0 and j.coche.global_position.distance_to(o.global_position) < 7.0 and not n.perseguido():
			if not j.coche.policial:
				break
	var c := j.coche
	_esconder(n)
	Sonido.tocar("maletero", -10.0)
	n.fijar_objetivo("Llévalo a un sitio sin nadie: el pinar", n.centro(Noche.BOSQUE))
	await UI.decir("Pasajero", "Al aeropuerto. Y no me dé conversación, que llevo un día de perros.")
	var dicho := false
	while true:
		await n.tick
		if not is_instance_valid(o) or n.terminado:
			return
		if Juego.bloqueado:
			continue
		if not is_instance_valid(c) or j.coche != c:
			break
		o.global_position = Vector3(c.global_position.x, -30.0, c.global_position.z)
		var d := c.global_position.distance_to(n.centro(Noche.BOSQUE))
		if d < 70.0 and not dicho:
			dicho = true
			UI.decir("Pasajero", "Oiga, por aquí no se va al aeropuerto. ¿Oiga?")
		if d < 40.0 and absf(c.rapidez) < 1.0:
			break
	var p := j.global_position
	var solo := p.distance_to(n.centro(Noche.BOSQUE)) < 46.0
	if is_instance_valid(c):
		p = _libre(n, c.global_transform * Vector3(2.6, 0, 2.2))
	_aparecer(n, p, 3.5 if solo else 8.0)
	o.mirar_a(p + (p - j.global_position), 1.0)
	n.fijar_objetivo("Se ha bajado a mirar dónde está. Ahora", o)
	UI.aviso("No entiende dónde está. Baja del coche y acércate por detrás." if solo else "Se baja aquí mismo, y aquí hay gente.")

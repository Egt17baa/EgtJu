# SPDX-License-Identifier: AGPL-3.0-or-later
extends Ciudad
## Turno de policía: un servicio fácil y, después, limpiar el rastro de anoche.

const COARTADAS := [
	["Anoche pasé por tu casa sobre las dos. Todo a oscuras. ¿Estabas?", ["Sí, dormido como un tronco.", "Claro, viendo una película.", "Estaba cenando con unos amigos en casa."], 0],
	["Te llamé tres veces anoche y saltaba el buzón. ¿Qué hacías?", ["Hablaba contigo, ¿no te acuerdas?", "Me quedé sin batería y no lo vi hasta hoy.", "No me llamó nadie."], 1],
	["Traes barro en las botas. Y ayer no llovió.", ["Será sangre, ja.", "Sí que llovió.", "Del huerto de mi madre. Riega como si no hubiera sequía."], 2],
	["El asesino conoce nuestros turnos de patrulla. ¿Quién puede saber eso?", ["Cualquiera con una emisora y paciencia.", "Solo nosotros dos.", "Yo me los sé de memoria."], 0],
	["Salcedo pide las localizaciones de todos los móviles de la unidad. ¿Problema?", ["No pienso darle nada.", "Ninguno. El mío pasó la noche en casa.", "¿Y desde cuándo lo sabe?"], 1],
]
const SERVICIOS := {
	"patrulla": ["Patrulla: tres puntos calientes", 50], "ladron": ["Tirón: atrapa al ladrón a la carrera", 60], "testigos": ["Interroga a los testigos del último crimen", 55],
	"persecucion": ["Persecución: detén un coche a la fuga", 90], "herido": ["Urgencia: lleva a un herido al hospital a tiempo", 80], "vigilancia": ["Seguimiento: no pierdas al sospechoso ni dejes que te vea", 85],
	"atraco": ["Atraco: reduce a dos ladrones por sorpresa", 95], "multas": ["Tráfico: cuatro coches mal aparcados", 45],
}
var extra := 0
var necesita_coche := false
var sospechoso: Npc
var descubierto := false
var ladrones: Array[Npc] = []
var fin_turno := false
var limpiando := false


func _ready() -> void:
	construir(false)
	jugador = Jugador.crear(self, "heroe", frente_comisaria() + Vector3(2, 0, -4))
	poblar(26, 12)
	var c := Coche.crear(self, centro(COMISARIA) + Vector3(9, 0, -23.2), PI / 2, 0, true)
	c.add_to_group("mio")
	UI.mostrar_hud(self)
	_turno.call_deferred()


func puede_subir(c: Coche) -> bool:
	if c.policial:
		return true
	UI.aviso("De uniforme no robas coches. Usa el patrulla.")
	return false


func _turno() -> void:
	await tick
	if Juego.dia == 1:
		await UI.conversar([
			["Marcos", "Buenos días, compañero. Café, placa y a la calle. Lo de siempre."],
			["Tú", "(Marcos es mi mejor amigo. Es también quien mejor me conoce. Eso es un problema.)"]])
	else:
		await UI.decir("Marcos", "Otro caso anoche. Salcedo ha creado un grupo especial y estamos dentro. Vamos a por el asesino.")
		var q: Array = COARTADAS[(Juego.dia - 2) % COARTADAS.size()]
		Sonido.hablar("Marcos", [q[0]])
		var elegida := await UI.elegir("Marcos: «" + q[0] + "»", q[1])
		Sonido.callar()
		if elegida == q[2]:
			await UI.decir("Marcos", "Ya. Perdona, es que con este caso sospecho de todo el mundo.")
		else:
			Juego.sumar_prueba("coartada", 8)
			await UI.decir("Marcos", "...Vale. Me lo apunto.")
	var id := await _elegir_servicio()
	Juego.servicios.append(id)
	extra = 0
	await call("_" + id)
	necesita_coche = false
	var paga: int = maxi(10, int(SERVICIOS[id][1]) + Juego.dia * 10 + extra)
	Juego.dinero += paga
	Sonido.tocar("exito")
	UI.aviso("Servicio cumplido: +%d €" % paga)
	_limpieza()


func _elegir_servicio() -> String:
	if Juego.servicio_forzado != "":
		return Juego.servicio_forzado
	if Juego.dia == 1:
		return "patrulla"
	var libres := SERVICIOS.keys().filter(func(k: String) -> bool: return k not in Juego.servicios)
	libres.shuffle()
	if libres.size() < 2:
		libres = SERVICIOS.keys()
	var ops := []
	for k in 2:
		ops.append("%s · %d €" % [SERVICIOS[libres[k]][0], int(SERVICIOS[libres[k]][1]) + Juego.dia * 10])
	return libres[await UI.elegir("¿Qué servicio coges hoy?", ops)]


## Ruta larga por los cruces, sin dar media vuelta.
func _ruta_de_fuga(de: Vector3, pasos: int) -> Array[Vector3]:
	var c := Vector2i(clampi(roundi(de.x / PASO + 4.5), 1, 8), clampi(roundi(de.z / PASO + 4.5), 1, 8))
	var dir := Vector2i(1, 0)
	var r: Array[Vector3] = []
	for k in pasos:
		r.append(Vector3((c.x - 4.5) * PASO, 0, (c.y - 4.5) * PASO))
		var ops: Array[Vector2i] = []
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q := c + d
			if d != -dir and q.x >= 1 and q.x <= 8 and q.y >= 1 and q.y <= 8:
				ops.append(d)
		dir = ops[azar.randi() % ops.size()]
		c += dir
	return r


func _persecucion() -> void:
	necesita_coche = true
	var mio: Coche = get_tree().get_first_node_in_group("mio")
	fijar_objetivo("Sube al patrulla", mio)
	await UI.decir("Emisora", "A todas las unidades: turismo negro a la fuga tras embestir un control. Pégate a él hasta que pare.")
	while jugador.coche == null or not jugador.coche.policial:
		await tick
	var r := _ruta_de_fuga(jugador.global_position + Vector3(60, 0, 0), 80)
	var c := Coche.crear(self, r[0], -PI / 2, 2)
	c.maxima = 14.0
	c.crucero = 12.5
	c.ruta = r
	c.i_ruta = 1
	jugador.coche.sirena(true)
	var pegado := 0.0
	while pegado < 5.0:
		await tick
		if Juego.bloqueado:
			continue
		var d := c.global_position.distance_to(jugador.global_position)
		if d < 11.0 and jugador.coche:
			pegado += get_process_delta_time()
		else:
			pegado = maxf(0.0, pegado - get_process_delta_time() * .3)
		c.crucero = 12.5 - pegado * 1.1
		if jugador.coche:
			objetivo = c
			objetivo_texto = "Pégate al coche fugado"
			UI.objetivo("Pégate al coche fugado: %d %%" % int(pegado * 20.0))
		else:
			objetivo = get_tree().get_first_node_in_group("mio")
			objetivo_texto = "Vuelve al patrulla"
			UI.objetivo("Vuelve al patrulla")
	c.ruta.clear()
	c.rapidez = 0.0
	for k in get_tree().get_nodes_in_group("mio"):
		k.sirena(false)
	await UI.conversar([["Conductor", "¡No disparen! El coche es robado, sí, pero yo no soy el que buscan. ¡Yo no mato a nadie!"], ["Tú", "(Ya. Eso lo sé mejor que nadie.)"]])


func _herido() -> void:
	necesita_coche = true
	var mio: Coche = get_tree().get_first_node_in_group("mio")
	var b := manzana_a(jugador.global_position, 1, 2)
	var n := Npc.crear(self, "civil", centro(b) + Vector3(0, 0, -20), 61)
	n.quieto = true
	var q := Punto.crear("Ayudar al herido", 6.0, 1.5)
	q.en_coche = true
	n.add_child(q)
	q.condicion = func() -> bool: return jugador.coche != null and jugador.coche.policial
	fijar_objetivo("Ve en el patrulla a por el herido", n)
	await UI.decir("Emisora", "Hombre herido en %s. La ambulancia no llega. Ve en el patrulla y llévalo tú." % barrio(n.global_position))
	await q.usado
	n.queue_free()
	mio.sirena(true)
	var h := manzana_a(jugador.global_position, 3, 4)
	var u := poner_punto(Punto.crear("Dejarlo en urgencias", 7.0, 0.0, Color(.3, 1, .5)), centro(h) + Vector3(0, 0, -25))
	u.en_coche = true
	u.condicion = func() -> bool: return jugador.coche != null
	var hecho := [false]
	u.usado.connect(func() -> void: hecho[0] = true)
	objetivo = u
	var t := 30.0 + jugador.global_position.distance_to(u.global_position) / 7.0
	await UI.decir("Herido", "No me deje morir... por favor.")
	while not hecho[0]:
		await tick
		if not Juego.bloqueado:
			t -= get_process_delta_time()
		UI.objetivo("Llévalo a urgencias: %d s" % maxi(0, int(t)))
	u.queue_free()
	mio.sirena(false)
	if t > 0.0:
		extra = 20
		await UI.conversar([["Médica", "Dos minutos más y no lo cuenta. Le ha salvado la vida."], ["Tú", "(Una vida. ¿Cuántas noches descuenta eso?)"]])
	else:
		extra = -50
		await UI.decir("Médica", "Ha perdido mucha sangre. Haremos lo que podamos.")


func _vigilancia() -> void:
	var b := manzana_a(jugador.global_position, 1, 1)
	sospechoso = Npc.crear(self, "traje", acera(b)[0], 63)
	sospechoso.ruta = acera(b)
	sospechoso.i_ruta = 1
	sospechoso.vel = 1.7
	sospechoso.vigilar(13.0, 0.55, 0.8)
	fijar_objetivo("Sigue al sospechoso de lejos", sospechoso)
	await UI.decir("Marcos", "Ese vende información de la comisaría. Síguelo a entre 6 y 30 metros. De vez en cuando se gira: ponte a cubierto.")
	descubierto = false
	var t := 0.0
	var giro := 7.0
	while t < 40.0 and not descubierto:
		await tick
		if Juego.bloqueado:
			continue
		var dt := get_process_delta_time()
		var d := sospechoso.global_position.distance_to(jugador.global_position)
		if d > 6.0 and d < 30.0:
			t += dt
			giro -= dt
		if giro <= 0.0:
			giro = azar.randf_range(6.0, 10.0)
			sospechoso.rotation.y += PI
			sospechoso.espera = 2.0
		UI.objetivo("Sigue al sospechoso: %d %%%s" % [int(t * 2.5), "" if d < 30.0 else "  (te alejas)"])
	if descubierto:
		extra = -60
		sospechoso.huye = true
		await UI.decir("Marcos", "Te ha visto. Raro en ti, con lo bien que se te da pasar desapercibido.")
	else:
		await UI.conversar([["Marcos", "Ha entregado un sobre. Dentro había turnos de patrulla. Con esto, el asesino sabría por dónde moverse."], ["Tú", "(No necesito comprarlos. Los escribo yo.)"]])
	sospechoso.dejar_de_vigilar()
	sospechoso.huye = false
	sospechoso = null


func _atraco() -> void:
	var b := manzana_a(jugador.global_position, 1, 2)
	var c := centro(b)
	for k in 2:
		var n := Npc.crear(self, "civil", c + Vector3(-5 + k * 9, 0, -19.4), 81 + k * 2)
		n.ruta = [n.position, n.position + Vector3(3.5, 0, 0)] as Array[Vector3]
		n.pausa_ruta = 3.0 + k
		n.vel_carrera = 5.0
		n.vigilar(10.0, 0.6, 0.9)
		var q := Punto.crear("Reducir", 2.2, 0.0, Color.TRANSPARENT)
		n.add_child(q)
		q.condicion = func() -> bool: return n.huye or n.frente().dot((jugador.global_position - n.global_position).normalized()) < 0.25
		q.usado.connect(func() -> void:
			q.queue_free()
			ladrones.erase(n)
			n.huye = false
			n.quieto = true
			n.ruta.clear()
			n.dejar_de_vigilar()
			UI.aviso("Uno menos."))
		ladrones.append(n)
	fijar_objetivo("Reduce a los atracadores por la espalda", ladrones[0])
	await UI.decir("Emisora", "Atraco en curso en %s. Son dos y van nerviosos. Si te ven, echarán a correr." % barrio(c))
	while not ladrones.is_empty():
		objetivo = ladrones[0]
		for n in ladrones:
			if n.huye:
				n.vel_carrera = maxf(3.2, n.vel_carrera - get_process_delta_time() * .06)
		await tick
	await UI.decir("Tendera", "Gracias, agente. Con usted en el barrio una duerme tranquila.")


func _multas() -> void:
	var libres: Array = get_tree().get_nodes_in_group("coches").filter(func(c: Coche) -> bool: return not c.policial and c.ruta.is_empty())
	var pj := jugador.global_position
	libres.sort_custom(func(a: Coche, b: Coche) -> bool: return a.global_position.distance_squared_to(pj) < b.global_position.distance_squared_to(pj))
	await UI.decir("Salcedo", "Hoy, tráfico. Sí, usted también. Cuatro multas y a casa.")
	for k in 4:
		var c: Coche = libres[k * 2]
		var q := Punto.crear("Poner la multa", 3.4, 1.5)
		c.add_child(q)
		fijar_objetivo("Multa los coches mal aparcados (%d/4)" % (k + 1), c)
		await q.usado
		q.queue_free()
		if k == 2:
			await UI.decir("Tú", "(Este coche es de Marcos. Aparcado a una calle del último crimen. ¿Qué hacía él aquí?)")
		else:
			UI.aviso("Multa puesta.")


func _patrulla() -> void:
	var de := jugador.global_position
	for k in 3:
		var b := manzana_a(de, 1, 2)
		var q := poner_punto(Punto.crear("Dar el parte", 4.0), centro(b) + Vector3(0, 0, -23))
		q.en_coche = true
		fijar_objetivo("Patrulla los puntos calientes (%d/3)" % (k + 1), q)
		await q.usado
		de = q.global_position
		q.queue_free()
		UI.aviso(["Sin novedad en la zona.", "Un vecino te saluda.", "Todo en calma. Demasiada."][k])


func _ladron() -> void:
	var b := manzana_a(jugador.global_position, 1, 1)
	var n := Npc.crear(self, "civil", acera(b)[0], 99)
	fijar_objetivo("Atrapa al ladrón de bolsos", n)
	await UI.decir("Emisora", "Tirón en %s. El sospechoso va a pie. A por él." % barrio(n.global_position))
	while n.global_position.distance_to(jugador.global_position) > 14.0:
		await tick
	n.huye = true
	n.vel_carrera = 5.4
	UI.aviso("¡Huye! Corre, que se cansa antes que tú.")
	var q := Punto.crear("Detener", 2.6, 0.0, Color.TRANSPARENT)
	n.add_child(q)
	_cansar(n)
	await q.usado
	n.huye = false
	n.quieto = true
	n.ruta.clear()
	q.queue_free()
	await UI.conversar([["Ladrón", "¡Vale, vale! Me rindo. Con lo que anda suelto por las noches, casi prefiero la celda."], ["Tú", "Haces bien."]])


func _cansar(n: Npc) -> void:
	var t := Time.get_ticks_msec()
	while is_instance_valid(n) and n.huye:
		n.vel_carrera = maxf(3.0, 5.4 - (Time.get_ticks_msec() - t) / 9000.0)
		await tick


func _testigos() -> void:
	var dichos := [
		["Vecina", "Vi a alguien con capucha. Andaba tranquilo, como si la calle fuera suya."],
		["Quiosquero", "¿El Justiciero? Yo le invitaba a un café. El muerto pegaba a su mujer."],
		["Estudiante", "Se movía como un policía. No sé explicarlo. Miraba las esquinas como miran ustedes."]]
	for k in 3:
		var n := Npc.crear(self, "civil", acera(manzana_a(jugador.global_position, 1, 1))[k], 200 + k)
		var q := Punto.crear("Tomar declaración", 2.5)
		n.add_child(q)
		fijar_objetivo("Interroga a los testigos (%d/3)" % (k + 1), n)
		await q.usado
		await UI.decir(dichos[k][0], dichos[k][1])
		q.queue_free()
	if await UI.elegir("La última declaración te describe demasiado bien", ["Dejarla fuera del informe", "Entregarla completa"]) == 1:
		Juego.sumar_prueba("testigos", 6)
		UI.aviso("El grupo especial toma nota.")


func _limpieza() -> void:
	fin_turno = true
	var casa := poner_punto(Punto.crear("Terminar el día", 3.0), frente_casa())
	casa.condicion = func() -> bool: return not perseguido()
	casa.usado.connect(_a_casa)
	if Juego.pistas.is_empty():
		fijar_objetivo("Vuelve a casa y espera a la noche", casa)
		return
	limpiando = true
	await UI.decir("Tú", "(Anoche dejé rastro. Si lo borro antes de que lo procesen, nunca existió. Pero mis compañeros ya están vigilando la zona.)")
	for p: String in Juego.pistas.duplicate():
		var b := manzana_a(jugador.global_position, 1, 2)
		var c := centro(b)
		var texto: String = {"camaras": "Borrar la grabación", "cuerpo": "Retirar los restos", "testigos": "Sabotear la declaración"}.get(p, "Destruir la prueba")
		var q := poner_punto(Punto.crear(texto, 2.4, 3.5, Color(1, .3, .2)), c + Vector3(0, 0, -14 + azar.randi_range(0, 1) * 28))
		q.ilegal = true
		for k in 2 + (1 if Juego.dia > 3 else 0):
			var g := Npc.crear(self, "policia", q.position + Vector3(0, 0, 5 * signf(q.position.z - c.z)), 70 + k)
			var z := signf(q.position.z - c.z) * 19.5
			g.ruta = [c + Vector3(-13 + k * 3, 0, z), c + Vector3(13 - k * 3, 0, z)] as Array[Vector3]
			g.pausa_ruta = 2.0 + k
			g.vigilar(13.0, 0.65, 0.9)
		fijar_objetivo("Borra las pistas de anoche sin que te vean (o vete a casa)", q)
		await q.usado
		q.queue_free()
		Juego.pistas.erase(p)
		UI.aviso("Pista eliminada: " + Juego.CATEGORIAS[p])
	limpiando = false
	fijar_objetivo("Vuelve a casa y espera a la noche", casa)


func es_sospechoso(n: Npc) -> bool:
	return jugador.ilegal or n == sospechoso or n in ladrones


func alertado(n: Npc) -> void:
	if n == sospechoso:
		descubierto = true
	elif n in ladrones:
		if not n.huye:
			UI.aviso("¡Te han visto! Corre tras ellos.", true)
		for v in ladrones:
			v.huye = true
	else:
		pillado(n)


func pillado(_por: Node3D) -> void:
	if terminado:
		return
	terminado = true
	Sonido.tocar("alerta")
	var ultima := Juego.perder_vida()
	var sigue := "traicion" if ultima else Juego.cerrar_dia()
	await UI.conversar([["Agente", "¡Eh! ¿Qué estás haciendo con eso? Eso es una prueba."], ["Tú", "(Piensa. Rápido.)"]])
	if ultima:
		Juego.ir("traicion")
		return
	await UI.decir("", "Convences al agente de que era un error de protocolo. No te cree del todo. Vidas restantes: %d." % Juego.vidas,
		["Convences al agente de que era un error de protocolo. No te cree del todo.", "Vidas restantes: %d." % Juego.vidas])
	Juego.ir(sigue)


var terminado := false


func _a_casa() -> void:
	if terminado:
		return
	terminado = true
	if not Juego.pistas.is_empty():
		await UI.decir("Tú", "(He dejado pistas ahí fuera. Mañana estarán en el expediente.)")
	Juego.ir(Juego.cerrar_dia())

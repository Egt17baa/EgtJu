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
var fin_turno := false
var limpiando := false


func _ready() -> void:
	construir(false)
	jugador = Jugador.crear(self, "policia", frente_comisaria() + Vector3(2, 0, -4))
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
		if await UI.elegir("Marcos: «" + q[0] + "»", q[1]) == q[2]:
			await UI.decir("Marcos", "Ya. Perdona, es que con este caso sospecho de todo el mundo.")
		else:
			Juego.sumar_prueba("coartada", 8)
			await UI.decir("Marcos", "...Vale. Me lo apunto.")
	match (Juego.dia - 1) % 3:
		0: await _patrulla()
		1: await _ladron()
		2: await _testigos()
	var paga := 60 + Juego.dia * 10
	Juego.dinero += paga
	Sonido.tocar("exito")
	UI.aviso("Servicio cumplido: +%d €" % paga)
	_limpieza()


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


func es_sospechoso(_n: Npc) -> bool:
	return jugador.ilegal


func alertado(n: Npc) -> void:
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
	await UI.decir("", "Convences al agente de que era un error de protocolo. No te cree del todo. Te quedan %d vidas." % Juego.vidas)
	Juego.ir(sigue)


var terminado := false


func _a_casa() -> void:
	if terminado:
		return
	terminado = true
	if not Juego.pistas.is_empty():
		await UI.decir("Tú", "(He dejado pistas ahí fuera. Mañana estarán en el expediente.)")
	Juego.ir(Juego.cerrar_dia())

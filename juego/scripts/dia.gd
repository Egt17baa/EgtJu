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
	"escena": ["Escena del crimen: busca pruebas... de lo tuyo", 70], "negociacion": ["Rehén: acércate despacio y convéncelo", 100], "accidente": ["Accidente: corta el tráfico y auxilia", 65],
	"extraviado": ["Anciano desorientado: encuéntralo y llévalo a casa", 75], "paquete": ["Paquete sospechoso: desaloja la calle", 90], "proteccion": ["Protección: acompaña a un testigo", 105],
	"alarma": ["Alarma: sigue el rastro del ladrón", 80], "control": ["Control de carretera: ¿quién miente?", 70], "convoy": ["Convoy: escolta un furgón blindado", 100],
	"pelea": ["Riña: que no lleguen a las manos", 55], "paseo": ["Ronda a pie: habla con los vecinos", 60], "incendio": ["Humo en un portal: saca a la gente", 95],
	"rescate": ["Mar: un bañista arrastrado por la corriente", 110], "bronca": ["Bronca en un bar: alguien ha bebido de más", 75], "senderista": ["Valle: un senderista no ha vuelto del Salto", 105],
	"aereo": ["Aire: un escalador atrapado en lo alto de la cascada", 150], "fugitivo": ["Aeropuerto: un fugitivo quiere coger un avión", 95],
	"playa": ["Playa: alguien roba bolsos entre las sombrillas", 85], "contrabando": ["Mar: una lancha de contrabandistas", 130],
	"tejado": ["Azoteas: un ladrón acorralado en lo alto de un edificio", 110], "busqueda": ["Aire: una avioneta no contesta sobre el valle", 140],
}
var extra := 0
var necesita_coche := false
var sospechoso: Npc
var descubierto := false
var ladrones: Array[Npc] = []
var fin_turno := false
var limpiando := false
var _requisado: Array[String] = []


func _ready() -> void:
	construir(false)
	jugador = Jugador.crear(self, "heroe", frente_comisaria() + Vector3(2, 0, -4))
	poblar(26, 12, azar.randi_range(1, 3))
	var c := Coche.crear(self, centro(COMISARIA) + Vector3(9, 0, -23.2), PI / 2, 0, true)
	c.add_to_group("mio")
	_patrullas_aparcados()
	UI.mostrar_hud(self)
	_turno.call_deferred()
	_avisos_de_patrulla.call_deferred()


## Algún patrulla aparcado junto a la comisaría y, según el día, en otras calles.
func _patrullas_aparcados() -> void:
	var sitios: Array = []
	var junto := [-13.0, -6.5, 2.5, 15.0]
	for k in azar.randi_range(1, 2):
		sitios.append([COMISARIA, junto.pop_at(azar.randi() % junto.size()), 0])
	for k in azar.randi_range(0, 2):
		sitios.append([Vector2i(azar.randi_range(1, N - 2), azar.randi_range(1, N - 2)), azar.randf_range(-11, 11), azar.randi() % 4])
	for s: Array in sitios:
		var giro: float = s[2] * PI / 2
		var p: Vector3 = centro(s[0]) + Vector3(s[1], 0, -23.2).rotated(Vector3.UP, giro)
		if get_tree().get_nodes_in_group("coches").all(func(o: Node3D) -> bool: return o.global_position.distance_to(p) > 5.6):
			Coche.crear(self, p, PI / 2 + giro, 0, true)


## De vez en cuando un patrulla del tráfico acude a un aviso con la sirena puesta.
func _avisos_de_patrulla() -> void:
	while true:
		var t := 0.0
		var espera := azar.randf_range(35.0, 70.0)
		while t < espera:
			await tick
			t += get_process_delta_time()
		var c: Coche = null
		for o in trafico:
			if o.policial and o.con_gente() and (c == null or o.global_position.distance_to(jugador.global_position) < c.global_position.distance_to(jugador.global_position)):
				c = o
		if c == null:
			continue
		c.sirena(true)
		c.crucero = 11.0
		t = 0.0
		while t < 14.0 and is_instance_valid(c) and c.con_gente():
			await tick
			t += get_process_delta_time()
		if is_instance_valid(c):
			c.crucero = 7.0
			if c.conductor == null:
				c.sirena(false)


## De uniforme no se roba: se requisa. A nadie le hace gracia.
func conductor_fuera(n: Npc, _c: Coche) -> void:
	n.mente.empujado(jugador)
	var b := barrio(n.global_position)
	if b not in _requisado:
		_requisado.append(b)
		Juego.fiarse(b, -1)
		UI.aviso("Requisas el coche. En %s se fiarán menos de ti." % b, true)
	else:
		UI.aviso("Requisas el coche.")


func _turno() -> void:
	await tick
	if Juego.dia == 1:
		await UI.conversar([
			["Marcos", "Buenos días, compañero. Café, placa y a la calle. Lo de siempre."],
			["Tú", "(Marcos es mi mejor amigo. Es también quien mejor me conoce. Eso es un problema.)"]])
	else:
		await UI.decir("Marcos", "Otro caso anoche. Salcedo ha creado un grupo especial y estamos dentro. Vamos a por el asesino.")
		var k := Juego.costumbre()
		if k:
			await UI.conversar([{"puerto": ["Inspectora Duarte", "Dos cuerpos en el puerto. Repite sitio. Esta noche pondré gente allí."], "pinar": ["Inspectora Duarte", "Dos tumbas en el pinar. Repite sitio. Esta noche pondré gente allí."],
				"obra": ["Inspectora Duarte", "Dos cuerpos en la obra. Repite sitio. Esta noche pondré gente allí."]}[k]])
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
	fijar_objetivo("Sube a un coche", mio)
	await UI.decir("Emisora", "A todas las unidades: turismo negro a la fuga tras embestir un control. Pégate a él hasta que pare.")
	while jugador.coche == null:
		await tick
	var r := _ruta_de_fuga(jugador.global_position + Vector3(60, 0, 0), 80)
	var c := Coche.crear(self, r[0], -PI / 2, 2)
	c.maxima = 14.0
	c.crucero = 12.5
	c.ruta = r
	c.i_ruta = 1
	c.cerrado = "Va con el seguro echado."
	if jugador.coche.policial:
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
			objetivo_texto = "Vuelve a un coche"
			UI.objetivo("Vuelve a un coche")
	c.ruta.clear()
	c.rapidez = 0.0
	for k: Coche in get_tree().get_nodes_in_group("coches"):
		k.sirena(false)
	c.cerrado = ""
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
	q.condicion = func() -> bool: return jugador.coche != null
	fijar_objetivo("Ve en coche a por el herido", n)
	await UI.decir("Emisora", "Hombre herido en %s. La ambulancia no llega. Ve en el patrulla y llévalo tú." % barrio(n.global_position))
	await q.usado
	n.queue_free()
	var lleva := jugador.coche if jugador.coche else mio
	if lleva.policial:
		lleva.sirena(true)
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
	lleva.sirena(false)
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
	var libres: Array = get_tree().get_nodes_in_group("coches").filter(func(c: Coche) -> bool: return not c.policial and c.ruta.is_empty() and not c is Barco and not c is Aeronave)
	var pj := jugador.global_position
	libres.sort_custom(func(a: Coche, b: Coche) -> bool: return a.global_position.distance_squared_to(pj) < b.global_position.distance_squared_to(pj))
	await UI.decir("Salcedo", "Hoy, tráfico. Sí, usted también. Cuatro multas y a casa.")
	for k in 4:
		var c: Coche = libres[k * 2]
		var q := Punto.crear("Poner la multa", 3.4, 2.6).hacer("escribir")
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


## Un vecino tirado en el suelo, precintos y tres indicios. Uno de ellos eres tú.
## Aviso de la emisora: el barrio y el mensaje se locutan por separado.
func _radio(donde: Vector3, mensaje: String) -> void:
	var b := barrio(donde) + "."
	await UI.decir("Emisora", b + " " + mensaje, [b, mensaje])


func _escena() -> void:
	var b := manzana_a(jugador.global_position, 1, 2)
	var c := centro(b) + Vector3(0, 0, -19.6)
	var v := Npc.crear(self, "civil", c, 64)
	v.morir()
	v.remove_from_group("cadaveres")
	for k in 4:
		_cono_en(c + Vector3(-4.5 if k % 2 else 4.5, 0, -1.6 if k < 2 else 1.6))
	fijar_objetivo("Acude a la escena del crimen", v)
	await _radio(c, "Un cadáver en la acera. El grupo especial quiere un primer informe y eres el que está más cerca.")
	var indicios := [["Recoger el casquillo", "Un casquillo. No es tuyo: tú no usas pistola."], ["Mirar la cartera", "La cartera, vacía. Un robo que salió mal."], ["Levantar la huella", "Una huella de bota. El dibujo te suena. Es el tuyo."]]
	for k in 3:
		var q := poner_punto(Punto.crear(indicios[k][0], 2.0, 2.8).hacer("examinar"), c + [Vector3(-2.6, 0, .9), Vector3(1.2, 0, -.7), Vector3(3.0, 0, 1.2)][k])
		fijar_objetivo("Reúne los indicios (%d/3)" % (k + 1), q)
		await q.usado
		q.queue_free()
		UI.aviso(indicios[k][1])
	await UI.decir("Tú", "(Pasé por aquí anoche. Solo pasé. Pero nadie me va a creer.)")
	var r := await UI.elegir("La huella es tuya", ["Entregarla con lo demás", "Guardártela en el bolsillo"], "Entregarla engorda tu expediente. Guardártela lo adelgaza, si nadie la echa en falta.")
	if r == 0:
		Juego.sumar_prueba("testigos", 5)
		extra = 25
		await UI.decir("Inspectora Duarte", "Treinta y ocho minutos y el informe perfecto. Ojalá todos trabajaran así.")
	elif azar.randf() < .35:
		Juego.sumar_prueba("coartada", 6)
		await UI.decir("Inspectora Duarte", "En las fotos había tres marcadores. Aquí veo dos bolsas. Ya hablaremos.")
	else:
		Juego.rebajar_pruebas(8)
		await UI.decir("Inspectora Duarte", "Un robo, entonces. Mejor. Con un asesino en serie ya tenemos bastante.")


## Aquí solo vale caminar: correr o trotar lo pone nervioso.
func _negociacion() -> void:
	var b := manzana_a(jugador.global_position, 1, 2)
	var c := centro(b) + Vector3(-6, 0, -19.6)
	var malo := Npc.crear(self, "civil", c, 66)
	var ella := Npc.crear(self, "civil", c + Vector3(.75, 0, -.35), 1)
	for n: Npc in [malo, ella]:
		n.quieto = true
		n.rotation.y = 0.0
	fijar_objetivo("Acércate caminando", malo)
	await _radio(c, "Hombre armado con una rehén. No corras hacia él. Repito: despacio.")
	var nervios := 0.0
	var avisado := false
	while nervios < 1.0 and malo.global_position.distance_to(jugador.global_position) > 3.6:
		await tick
		if Juego.bloqueado:
			continue
		var d := malo.global_position.distance_to(jugador.global_position)
		var prisa := jugador.coche != null or jugador.ruido > 0.0
		if d < 26.0:
			nervios = clampf(nervios + get_process_delta_time() * (.38 if prisa else -.08), 0.0, 1.0)
			UI.objetivo("Acércate caminando · nervios %d %%" % int(nervios * 100.0))
			if prisa and not avisado:
				avisado = true
				UI.aviso("Más despacio: camina.", true)
	var bien := nervios < 1.0
	if bien:
		await UI.decir("Ladrón", "¡Ni un paso más! ¡Lo digo en serio!")
		for p: Array in [["¿Qué le dices?", ["Tira el cuchillo o disparo.", "Me llamo como tú quieras. ¿Cómo te llamas tú?", "Tengo a veinte hombres ahí detrás."], 1],
				["Duda. Le tiembla la mano.", ["Ella no te ha hecho nada. Yo tampoco.", "Vas a pudrirte en la cárcel.", "Esto ya no tiene arreglo."], 0]]:
			if await UI.elegir(p[0], p[1]) != p[2] and not UI.automatico:
				bien = false
				break
	_dispersar(ella)
	if bien:
		extra = 30
		await UI.conversar([["Ladrón", "Solo quería que alguien me escuchara. Ya está. Ya lo suelto."], ["Tú", "(A mí tampoco me escuchó nadie. Yo no solté el cuchillo.)"]])
		return
	malo.quieto = false
	malo.huye = true
	malo.vel_carrera = 5.2
	UI.aviso("La suelta y huye. ¡A por él!", true)
	var q := Punto.crear("Detener", 2.6, 0.0, Color.TRANSPARENT)
	malo.add_child(q)
	fijar_objetivo("Atrápalo", malo)
	_cansar(malo)
	await q.usado
	q.queue_free()
	malo.huye = false
	malo.quieto = true
	extra = -20


## Se va corriendo y, cuando ya nadie lo ve, desaparece.
func _dispersar(n: Npc) -> void:
	n.quieto = false
	n.huye = true
	n.vel_carrera = 4.4
	while is_instance_valid(n) and n.global_position.distance_to(jugador.global_position) < 42.0:
		await tick
	if is_instance_valid(n):
		n.queue_free()


func _cono_en(p: Vector3) -> Node3D:
	var n := Recursos.cono()
	n.position = p + Vector3(0, altura(p), 0)
	add_child(n)
	return n


func _accidente() -> void:
	var b := manzana_a(jugador.global_position, 1, 2)
	var c := centro(b) + Vector3(-4, 0, -26)
	for o: Coche in get_tree().get_nodes_in_group("coches"):
		if o.global_position.distance_to(c) < 13.0 and o.conductor == null and not o.is_in_group("mio"):
			if o in trafico:
				_recolocar_coche(o)
			else:
				o.queue_free()
	var a := Coche.crear(self, c, 1.1, 1)
	var otro := Coche.crear(self, c + Vector3(3.3, 0, 1.6), -.5, 3)
	for x: Coche in [a, otro]:
		x.cerrado = "Está destrozado. No arranca."
		var medio := (a.global_position + otro.global_position) / 2.0 + Vector3(0, .65, 0)
		x.abollar(medio, 11.0)
		x.abollar(medio + Vector3(0, 0, -.9), 9.0)
	var humo := _humo(a)
	suceso("choque", c, 45.0)
	fijar_objetivo("Acude al accidente", a)
	await _radio(c, "Choque entre dos turismos. Hay un conductor atrapado y el tráfico sigue pasando.")
	for k in 3:
		var p: Vector3 = c + [Vector3(-10, 0, 0), Vector3(-8, 0, 3.4), Vector3(12, 0, 1)][k]
		var q := poner_punto(Punto.crear("Colocar un cono", 2.6, 1.6).hacer("cono"), p)
		fijar_objetivo("Corta el tráfico (%d/3)" % (k + 1), q)
		await q.usado
		q.queue_free()
	var u := Punto.crear("Sacar al conductor", 3.6, 4.5).hacer("palanca", func() -> Array:
		var l := 1.0 if a.to_local(jugador.global_position).x >= 0.0 else -1.0
		return [a.global_transform * Vector3(.92 * l, 0, .15), a.global_basis.x * l])
	a.add_child(u)
	fijar_objetivo("Saca al conductor", a)
	await u.usado
	u.queue_free()
	humo.emitting = false
	var h := Npc.crear(self, "civil", c + Vector3(-1.5, 0, 3.4), 67)
	h.quieto = true
	h.mirar_a(jugador.global_position, 1.0)
	await UI.conversar([["Conductor", "Iba a cincuenta, se lo juro. Se me cruzó. ¿El otro... el otro está vivo?"], ["Tú", "(Mi hermana estuvo cuarenta minutos en el asfalto. Nadie paró a poner un cono.)"]])


func _humo(padre: Node3D) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.1, 1.1)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true      # sin esto, las que aún no han salido se ven como un disco negro
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = Recursos.mancha()
	q.material = m
	p.mesh = q
	p.amount = 26
	p.lifetime = 3.2
	p.direction = Vector3(.25, 1, .1)
	p.spread = 14.0
	p.initial_velocity_min = .8
	p.initial_velocity_max = 1.6
	p.gravity = Vector3(.3, .25, .1)
	p.scale_amount_min = .7
	p.scale_amount_max = 2.2
	p.color = Color(.34, .34, .35, .22)
	p.position = Vector3(0, 1.0, -1.7)
	padre.add_child(p)
	return p


## Sin flecha: hay que preguntar. Luego te sigue, pero a su paso.
func _extraviado() -> void:
	var b := manzana_a(jugador.global_position, 1, 2)
	var viejo := Npc.crear(self, "traje", acera(b)[azar.randi() % 4], 68)
	viejo.ruta = acera(b)
	viejo.vel = .7
	viejo.pausa_ruta = 6.0
	await _radio(centro(b), "Buscamos a un hombre mayor, con traje, desorientado. Pregunta a los vecinos.")
	var q := Punto.crear("Hablar con él", 2.6)
	viejo.add_child(q)
	var hallado := [false]
	q.usado.connect(func() -> void: hallado[0] = true)
	var preguntas: Array[Punto] = []
	for n in peatones.slice(0, 14):
		var p := Punto.crear("Preguntar", 2.4, 0.0, Color.TRANSPARENT)
		n.add_child(p)
		preguntas.append(p)
		p.usado.connect(func() -> void:
			var dif: Vector3 = viejo.global_position - n.global_position
			var hacia := ("norte" if dif.z < 0.0 else "sur") if absf(dif.z) > absf(dif.x) else ("oeste" if dif.x < 0.0 else "este")
			UI.aviso("«¿Un señor de traje? Ha ido hacia el %s, a unos %d metros.»" % [hacia, int(dif.length() / 10.0) * 10 + 10])
			p.queue_free())
	var antes := INF
	var reloj_pista := 0.0
	while not hallado[0]:
		await tick
		if Juego.bloqueado:
			continue
		reloj_pista -= get_process_delta_time()
		var d := viejo.global_position.distance_to(jugador.global_position)
		if d < 24.0 or UI.automatico:
			fijar_objetivo("Es él: habla con él", viejo)
		elif reloj_pista <= 0.0:
			reloj_pista = 1.5
			fijar_objetivo("Busca al anciano · %s" % ("te acercas" if d < antes - .5 else ("te alejas" if d > antes + .5 else "pregunta a los vecinos")))
			antes = d
	for p in preguntas:
		if is_instance_valid(p):
			p.queue_free()
	q.queue_free()
	await UI.decir("Anciano", "¿Es usted mi hijo? No... Lleva placa. Mi hijo también quería ser policía.")
	var casa := poner_punto(Punto.crear("Dejarlo en su portal", 4.0), centro(manzana_a(viejo.global_position, 1, 1)) + Vector3(0, 0, -19.5))
	casa.condicion = func() -> bool: return viejo.global_position.distance_to(jugador.global_position) < 7.0
	fijar_objetivo("Llévalo a casa caminando: no lo dejes atrás", casa)
	var llego := [false]
	casa.usado.connect(func() -> void: llego[0] = true)
	viejo.quieto = true
	viejo.seguir_a = jugador
	while not llego[0]:
		await tick
		if Juego.bloqueado:
			continue
		var d := viejo.global_position.distance_to(jugador.global_position)
		if UI.automatico and d > 6.0:
			viejo.global_position = jugador.global_position + Vector3(1.5, 0, 0)
		UI.objetivo("Llévalo a casa caminando" + ("  (se queda atrás)" if d > 9.0 else ""))
	casa.queue_free()
	viejo.seguir_a = null
	await UI.conversar([["Anciano", "Tiene usted buena cara. Cara de buena persona. Eso no se puede fingir."], ["Tú", "(Sí que se puede.)"]])


func _paquete() -> void:
	var b := manzana_a(jugador.global_position, 1, 2)
	var c := centro(b) + Vector3(0, 0, -20.4)
	var bulto := caja(c + Vector3(0, .27, 0), Vector3(.62, .42, .45), Recursos.color(Color(.09, .10, .07), .8))
	fijar_objetivo("Acude al aviso", bulto)
	await _radio(c, "Mochila abandonada. Los artificieros tardan. Saca a la gente de ahí.")
	var gente: Array[Npc] = []
	var puntos: Array[Punto] = []
	for k in 5:
		var n := Npc.crear(self, "civil", c + Vector3(-11 + k * 5.4, 0, .6 if k % 2 else -.7), 90 + k)
		n.quieto = true
		n.mirar_a(c, 1.0)
		gente.append(n)
		var q := Punto.crear("Desalojar", 2.8, .9).hacer("avisar")
		n.add_child(q)
		puntos.append(q)
		q.usado.connect(func() -> void:
			q.queue_free()
			gente.erase(n)
			_dispersar(n))
	var t := 50.0 + jugador.global_position.distance_to(c) / 5.0
	while not gente.is_empty() and t > 0.0:
		objetivo = gente[0]
		UI.objetivo("Desaloja a los curiosos (%d) · %d s" % [gente.size(), int(t)])
		await tick
		if not Juego.bloqueado:
			t -= get_process_delta_time()
	for n in gente:
		_dispersar(n)
	for q in puntos:
		if is_instance_valid(q):
			q.queue_free()
	var a_salvo := poner_punto(Punto.crear("Ponerte a cubierto", 4.0), c + Vector3(24, 0, 0))
	fijar_objetivo("Aléjate de la mochila", a_salvo)
	await a_salvo.usado
	a_salvo.queue_free()
	Sonido.tocar("golpe", 0.0, .5)
	_humo(bulto)
	suceso("alboroto", c, 60.0)
	extra = 25 if t > 0.0 else -40
	await UI.conversar([["Emisora", "Explosión controlada. Era ropa sucia y un despertador. Buen trabajo."], ["Tú", "(Una ciudad entera con miedo a una mochila. Y el miedo de verdad lleva placa.)"]])


## Escoltar a pie a un testigo. Dos hombres saldrán de entre la gente.
func _proteccion() -> void:
	var b := manzana_a(jugador.global_position, 1, 1)
	var r := acera(b)
	var vip := Npc.crear(self, "traje", r[0], 69)
	vip.quieto = true
	var q := Punto.crear("Presentarte", 2.8)
	vip.add_child(q)
	fijar_objetivo("Reúnete con el testigo", vip)
	await UI.decir("Comisario Salcedo", "Ese hombre declara hoy contra gente con dinero. Que llegue andando y que llegue entero.")
	await q.usado
	q.queue_free()
	await UI.decir("Testigo", "No se separe de mí. Llevo dos noches viendo la misma cara en la acera de enfrente.")
	vip.quieto = false
	vip.ruta = [r[1], r[2], r[3], r[0]] as Array[Vector3]
	vip.i_ruta = 0
	vip.vel = 1.5
	var malos: Array[Npc] = []
	var puntos: Array[Punto] = []
	var daño := 0.0
	var andado := 0.0
	var salidas := 0
	while andado < 88.0 or not malos.is_empty():
		await tick
		if Juego.bloqueado:
			continue
		var dt := get_process_delta_time()
		var lejos := vip.global_position.distance_to(jugador.global_position) > 13.0
		vip.espera = .3 if lejos or not malos.is_empty() else 0.0
		if not lejos and malos.is_empty():
			andado += vip.vel * dt
		if salidas < 2 and andado > 26.0 + salidas * 32.0:
			var m := Npc.crear(self, "civil", vip.global_position - vip.frente() * 15.0, 100 + salidas)
			salidas += 1
			m.quieto = true
			malos.append(m)
			m.seguir_a = vip
			m.seguir_vel = 2.9
			m.seguir_dist = 1.5
			var p := Punto.crear("Reducir", 2.4, 0.0, Color.TRANSPARENT)
			m.add_child(p)
			puntos.append(p)
			p.usado.connect(func() -> void:
				p.queue_free()
				malos.erase(m)
				m.seguir_a = null
				Sonido.tocar("golpe", -8.0)
				UI.aviso("Al suelo. Sigue."))
			UI.aviso("¡Detrás! Viene uno a por él.", true)
			vip.gritar("susto", true)
		for m in malos:
			if m.global_position.distance_to(vip.global_position) < 1.8:
				daño += dt * .16
		if malos.is_empty():
			objetivo = vip
			UI.objetivo("Acompaña al testigo: %d %%%s" % [mini(100, int(andado / .88)), "  (te espera)" if lejos else ""])
		else:
			objetivo = malos[0]
			UI.objetivo("¡Reduce al atacante!")
		if daño >= 1.0:
			break
	vip.quieto = true
	for m in malos:
		m.seguir_a = null
		_dispersar(m)
	for p in puntos:
		if is_instance_valid(p):
			p.queue_free()
	if daño >= 1.0:
		extra = -70
		await UI.decir("Médica", "Está vivo, pero hoy no declara nadie.")
	else:
		extra = 20
		await UI.conversar([["Testigo", "Gracias. Si todos los policías fueran como usted, ese asesino no haría falta."], ["Tú", "(No sé qué parte de la frase me da más miedo.)"]])


## El escaparate roto dice hacia dónde ha ido. Si registras el callejón equivocado, echa a correr.
func _alarma() -> void:
	var c := centro(manzana_a(jugador.global_position, 1, 2))
	var ver := poner_punto(Punto.crear("Examinar el escaparate", 2.4, 2.2).hacer("examinar"), c + Vector3(6, 0, -18.4))
	fijar_objetivo("Acude a la alarma", ver)
	await _radio(c, "Salta la alarma de una joyería. El ladrón sigue cerca. Mira el suelo antes de correr.")
	await ver.usado
	ver.queue_free()
	var lados := {"norte": Vector3(-.8, 0, -14.5), "sur": Vector3(-.8, 0, 14.5), "este": Vector3(14.5, 0, .8)}
	var bueno: String = lados.keys()[azar.randi() % 3]
	UI.aviso("Cristales pisados y una gota de sangre: van hacia el callejón %s." % bueno)
	var n := Npc.crear(self, "civil", c + lados[bueno], 105)
	n.quieto = true
	n.agachar()
	var puntos: Array[Punto] = []
	var visto := [""]
	for k: String in lados:
		var q := poner_punto(Punto.crear("Registrar el callejón " + k, 3.0, 1.6).hacer("registrar"), c + lados[k])
		puntos.append(q)
		q.usado.connect(func() -> void: visto[0] = k)
	fijar_objetivo("Registra el callejón al que llevan las huellas", puntos[lados.keys().find(bueno)] if UI.automatico else null)
	while visto[0] == "":
		await tick
	for q in puntos:
		q.queue_free()
	if visto[0] == bueno:
		extra = 30
		UI.aviso("Agazapado detrás de los cubos. Ni lo intenta.")
		n.agachar(false)
	else:
		UI.aviso("¡Aquí no era! Sale corriendo por el otro lado.", true)
		n.agachar(false)
		n.quieto = false
		n.huye = true
		n.vel_carrera = 5.4
		var q := Punto.crear("Detener", 2.6, 0.0, Color.TRANSPARENT)
		n.add_child(q)
		fijar_objetivo("Atrapa al ladrón", n)
		_cansar(n)
		await q.usado
		q.queue_free()
		n.huye = false
		n.quieto = true
		n.ruta.clear()
	await UI.conversar([["Ladrón", "¿Cómo ha sabido que estaba aquí? Ni que pensara usted como nosotros."], ["Tú", "(Exactamente igual.)"]])


## Tres conductores, tres historias. Solo una no encaja.
func _control() -> void:
	var b := manzana_a(jugador.global_position, 1, 2)
	var c := centro(b)
	for o: Coche in trafico:
		if o.global_position.distance_to(c + Vector3(0, 0, -25)) < 26.0:
			_recolocar_coche(o)
	var coches: Array[Coche] = []
	for k in 3:
		coches.append(Coche.crear(self, c + Vector3(8 - k * 7.5, 0, -25), -PI / 2, k + 2))
		coches[k].cerrado = "Está parado en el control. Habla con quien conduce."
	for x: float in [13.0, 14.2]:
		_cono_en(c + Vector3(x, 0, -25))
	fijar_objetivo("Acude al control", coches[0])
	await UI.decir("Comisario Salcedo", "Control en la avenida. Mire a los ojos, no a los papeles. Los papeles los falsifica cualquiera.")
	var casos := [
		[["Conductor", "Vengo de la panadería, turno de noche. Mire mis manos: harina hasta los codos."], 0],
		[["Ladrón", "Todo en regla, jefe. El coche es de mi cuñado. ¿El maletero? Se ha perdido la llave."], 1],
		[["Vecina", "Mi hija está de parto y me paran a mí. ¿No tienen un asesino que buscar?"], 0]]
	casos.shuffle()
	var aciertos := 0
	for k in 3:
		var q := Punto.crear("Hablar con quien conduce", 3.6)
		coches[k].add_child(q)
		fijar_objetivo("Habla con los conductores (%d/3)" % (k + 1), coches[k])
		await q.usado
		q.queue_free()
		await UI.conversar([casos[k][0]])
		var r := await UI.elegir("¿Qué haces?", ["Dejarle pasar", "Registrar el coche"])
		aciertos += int(r == casos[k][1])
		if r == 1 and casos[k][1] == 1:
			await UI.decir("Tú", "(Tres televisores y una palanca. Hoy el maletero raro no es el mío.)")
		elif r == 1:
			UI.aviso("Nada. Diez minutos perdidos y una queja por escrito.", true)
		elif casos[k][1] == 1:
			UI.aviso("Se va demasiado deprisa. Algo llevaba ahí detrás.", true)
		coches[k].cerrado = ""
		coches[k].deambula = true
		coches[k].nodo = b + Vector2i(1, 0)
		coches[k].rumbo = Vector2i(1, 0)
		tramo(coches[k])
		trafico.append(coches[k])
	extra = aciertos * 20 - 30
	if aciertos == 3:
		await UI.decir("Comisario Salcedo", "Tiene buen ojo para los mentirosos. Me pregunto de dónde lo ha sacado.")
	else:
		await UI.decir("Comisario Salcedo", "Mirar y ver no son lo mismo. Aprenda la diferencia.")


func _convoy() -> void:
	necesita_coche = true
	var mio: Coche = get_tree().get_first_node_in_group("mio")
	fijar_objetivo("Sube a un coche", mio)
	await UI.decir("Emisora", "Un furgón con las nóminas de media ciudad necesita escolta. No te despegues de él.")
	while jugador.coche == null:
		await tick
	var r := _ruta_de_fuga(jugador.global_position + Vector3(60, 0, 0), 80)
	var v := Coche.crear(self, r[0], -PI / 2, 4)
	v.crucero = 8.0
	v.cerrado = "Es un furgón blindado."
	v.ruta = r
	v.i_ruta = 1
	var hecho := 0.0
	var peligro := 0.0
	var malo: Coche
	var atacado := false
	var sin_tocar := 0.0
	while hecho < 42.0 and peligro < 7.0:
		await tick
		if Juego.bloqueado:
			continue
		var dt := get_process_delta_time()
		var cerca := jugador.coche != null and v.global_position.distance_to(jugador.global_position) < 28.0
		if not atacado and hecho > 18.0 and v.i_ruta > 0:
			# sale de la esquina anterior, en la misma calle y sin nadie encima
			var antes := v.ruta[v.i_ruta - 1]
			var p := antes + (v.global_position - antes).limit_length(1.5)
			if v.global_position.distance_to(antes) > 20.0 and p.distance_to(jugador.global_position) > 10.0:
				atacado = true
				malo = Coche.crear(self, Vector3(p.x, 0, p.z), v.rotation.y, 2)
				malo.maxima = 15.0
				malo.cerrado = "Va con el seguro echado."
				malo.crucero = 11.5
				malo.ruta = v.ruta.duplicate()
				malo.i_ruta = v.i_ruta
				UI.aviso("¡Un coche negro se acerca por detrás! Interponte.", true)
		if is_instance_valid(malo) and not malo.ruta.is_empty():
			objetivo = malo
			sin_tocar += dt
			if sin_tocar > 40.0:
				malo.ruta.clear()
				UI.aviso("El coche negro ha desistido.")
				continue
			UI.objetivo("Córtale el paso al coche negro")
			if malo.global_position.distance_to(v.global_position) < 10.0:
				peligro += dt
			if jugador.coche and jugador.coche.global_position.distance_to(malo.global_position) < 7.5:
				malo.ruta.clear()
				malo.rapidez = 0.0
				Sonido.tocar("golpe", -4.0)
				UI.aviso("Se queda atrás. Vuelve con el furgón.")
		elif jugador.coche == null:
			objetivo = mio
			UI.objetivo("Vuelve a un coche")
		else:
			objetivo = v
			hecho += dt if cerca else 0.0
			UI.objetivo("Escolta el furgón: %d %%%s" % [int(hecho / .42), "" if cerca else "  (te alejas)"])
	v.ruta.clear()
	v.rapidez = 0.0
	if peligro >= 7.0:
		extra = -60
		await UI.decir("Emisora", "Han abierto el furgón en marcha. Se han llevado cuatro sacas. Vuelve a la base.")
	else:
		extra = 20
		await UI.conversar([["Emisora", "Furgón en destino. Ni un rasguño. Cobrarán todos, tú incluido."], ["Tú", "(Protejo el dinero de día. De noche, las cuentas las cobro yo.)"]])


func _pelea() -> void:
	var c := centro(manzana_a(jugador.global_position, 1, 2)) + Vector3(-9, 0, -19.3)
	var a := Npc.crear(self, "civil", c, 72)
	var d := Npc.crear(self, "civil", c + Vector3(1.1, 0, 0), 76)
	a.quieto = true
	d.quieto = true
	a.mirar_a(d.global_position, 1.0)
	d.mirar_a(a.global_position, 1.0)
	a.rotation.y = -PI / 2
	d.rotation.y = PI / 2
	suceso("alboroto", c, 24.0)
	var q := Punto.crear("Separarlos", 3.0)
	a.add_child(q)
	fijar_objetivo("Acude a la riña", a)
	await _radio(c, "Dos hombres a punto de pegarse por un coche. Hay gente grabando.")
	await q.usado
	q.queue_free()
	await UI.conversar([["Conductor", "¡Me ha rayado el coche y encima se ríe!"], ["Ladrón", "¡Que ya estaba así! ¡Dilo otra vez y verás!"]])
	match await UI.elegir("Están a un paso de pegarse", ["¿A qué altura está el arañazo?", "Los dos contra la pared. Ya.", "Arregladlo entre vosotros."]):
		0:
			extra = 30
			await UI.conversar([["Conductor", "Abajo. A la altura de una bicicleta. Ay, madre. Mi hijo."], ["Tú", "(Casi se matan por una bicicleta. Uno de los dos estaba segurísimo.)"]])
		1:
			await UI.decir("Ladrón", "Vale, vale. Pero yo no he sido. Y usted ni siquiera ha preguntado.")
		_:
			extra = -35
			Sonido.tocar("golpe", -4.0)
			await UI.decir("Médica", "Una nariz rota y dos costillas. ¿Dónde estaba la policía? Ah, ya. Delante.")
	for n: Npc in [a, d]:
		_dispersar(n)


## Se lo lleva la corriente bajo el puente: hay que llegar en la lancha de la policía.
func _rescate() -> void:
	var p := Vector3(360, 0, -58)
	var n := Npc.crear(self, "civil", p, 74)
	n.fijo = true
	n.quieto = true
	n.figura.nado = 1.0
	n.global_position.y = -1.3
	var lancha: Coche = null
	for b: Coche in get_tree().get_nodes_in_group("barcos"):
		if b.policial:
			lancha = b
	fijar_objetivo("Corre a la lancha de la policía, en el pantalán del puente", lancha)
	await _radio(PANTALAN, "Un bañista a la deriva en el estrecho. No le quedan fuerzas. Coge la lancha.")
	while is_instance_valid(n) and not jugador.coche is Barco:
		await tick
	fijar_objetivo("Llega hasta el bañista y para a su lado", n)
	var t := 0.0
	var largo := 120.0 if not UI.automatico else 999.0
	while jugador.global_position.distance_to(n.global_position) > 7.5 or jugador.coche == null or absf(jugador.coche.rapidez) > 4.0:
		await tick
		if not Juego.bloqueado:
			t += get_process_delta_time()
			n.global_position += Vector3(.16, 0, -.28) * get_process_delta_time()
	n.reparent(jugador.coche.modelo, false)
	n.figura.nado = 0.0
	n.position = Vector3(.35, .3, 1.9)
	n.rotation = Vector3.ZERO
	n.agachar()
	var b: Coche = jugador.coche
	extra = 30 if t < largo * .6 else (0 if t < largo else -40)
	await UI.decir("Estudiante", "Creía que... creía que no venía nadie. Gracias. Gracias." if t < largo else "He tragado medio mar. Un poco más y no lo cuento.")
	fijar_objetivo("Llévalo al pantalán", PANTALAN)
	while b.global_position.distance_to(PANTALAN) > 16.0:
		await tick
	n.reparent(self, false)
	n.agachar(false)
	n.global_position = PANTALAN
	n.fijo = false
	await UI.decir("Médica", "Hipotermia leve. Otro cuarto de hora ahí fuera y estaríamos hablando de otra cosa.")
	n.solo_cerca = true


const PANTALAN := Vector3(262, 0, 57)
const CUMBRE := Vector3(-658, 24.7, -38)       ## Llano sobre la cascada donde cabe un helicóptero.


func _helicoptero_policial() -> Aeronave:
	for a: Aeronave in get_tree().get_nodes_in_group("aeronaves"):
		if a.policial and a.tipo == "helicoptero" and not a.is_queued_for_deletion() and a.dano < 1.0:
			return a
	return Aeronave.aparcar(self, "helicoptero", Aeropuerto.HELIPUERTOS[1], PI, Color(.06, .1, .22), true)


## Sin camino a pie: hay que ir y volver volando. Si el aparato se pierde, hay otro en el helipuerto.
func _aereo() -> void:
	var n := Npc.crear(self, "civil", CUMBRE + Vector3(7, 0, 5), 74)
	n.fijo = true
	n.quieto = true
	n.global_position.y = suelo(n.global_position)
	n.agachar()
	fijar_objetivo("Ve al aeropuerto y sube al helicóptero de la policía", _helicoptero_policial())
	await _radio(CUMBRE, "Un escalador herido en lo alto de la cascada. Por tierra no se llega. Coge el helicóptero.")
	UI.aviso("El aeropuerto está al sur: baja por la calle que lleva a la terminal.")
	var t := 0.0
	while true:
		await tick
		var a := jugador.coche as Aeronave
		if a == null or a.tipo != "helicoptero":
			if not is_instance_valid(objetivo) or not objetivo is Aeronave or not (objetivo as Node).is_in_group("aeronaves"):
				fijar_objetivo("Sube a un helicóptero en el helipuerto", _helicoptero_policial())
			continue
		if objetivo != n:
			fijar_objetivo("Pósate en lo alto, junto al escalador", n)
		if not Juego.bloqueado:
			t += get_process_delta_time()
		if a.en_tierra and a.global_position.distance_to(n.global_position) < 18.0:
			break
	n.agachar(false)
	n.visible = false      # va en la cabina, detrás del piloto
	n.global_position.y = -900.0
	await UI.decir("Estudiante", "Llevo seis horas oyendo esa cascada. Creía que iba a ser lo último que oyera.")
	fijar_objetivo("Llévalo al helipuerto del aeropuerto", Aeropuerto.HELIPUERTOS[0])
	extra = 0
	var caido := false
	while true:
		await tick
		var a := jugador.coche as Aeronave
		if a == null and not caido and jugador.global_position.distance_to(CUMBRE) > 60.0 and not Aeropuerto.dentro(jugador.global_position):
			caido = true
			extra = -90
			UI.aviso("El servicio de montaña se ocupa del escalador. Vuelve al aeropuerto.", true)
			fijar_objetivo("Vuelve al helipuerto", Aeropuerto.HELIPUERTOS[0])
		var cerca := Vector2(jugador.global_position.x - Aeropuerto.HELIPUERTOS[0].x, jugador.global_position.z - Aeropuerto.HELIPUERTOS[0].z).length() < 40.0
		if cerca and (a == null or a.en_tierra) and not Juego.bloqueado:
			break
	if caido:
		n.queue_free()
		await UI.decir("Emisora", "El escalador está a salvo. El helicóptero, no. Alguien tendrá que rellenar muchos papeles.")
		return
	n.visible = true
	n.global_position = Aeropuerto.HELIPUERTOS[0] + Vector3(-9, 0, 4)
	n.fijo = false
	n.solo_cerca = true
	extra = 30 if t < 150.0 else 0
	await UI.decir("Médica", "Una pierna rota y mucho frío. Lo ha traído a tiempo.")


## Una descripción por la emisora y cuatro viajeros que se parecen: hay que escuchar.
func _fugitivo() -> void:
	var sitio := Aeropuerto.TERMINAL + Vector3(0, 0, -12)
	var dichos := [
		["Conductor", "Voy a ver a mi madre, a Oporto. Hace tres años que no piso su casa.", false],
		["Agente", "Soy piloto, voy de pasajero. Mañana saco el vuelo de las seis.", false],
		["Estudiante", "Un curso fuera. Mi hermano se ha quedado llorando en la puerta.", false],
		["Ladrón", "Negocios. Solo ida. ¿Maleta? No, viajo sin nada, así es más cómodo.", true]]
	dichos.shuffle()
	var gente: Array[Npc] = []
	for k in 4:
		var n := Npc.crear(self, "civil", sitio + Vector3(-24 + k * 15, 0, 1.5), 210 + k * 7)
		n.fijo = true
		n.quieto = true
		n.rotation.y = 0.0
		gente.append(n)
	fijar_objetivo("Ve a la terminal del aeropuerto", sitio)
	await _radio(sitio, "Un hombre buscado por estafa va a coger un avión. Sin equipaje y con billete de ida. Encuéntralo antes de que embarque.")
	while jugador.global_position.distance_to(sitio) > 34.0 or Juego.bloqueado:
		await tick
	var oidos := {}
	var fallos := 0
	while true:
		var falta: Variant = sitio
		for g in 4:
			if not oidos.has(g):
				falta = gente[g]
				break
		fijar_objetivo("Habla con los viajeros (%d/4)" % oidos.size() if oidos.size() < 4 else "¿Cuál de ellos miente? Detenlo", falta)
		var quien := [-1]
		var puntos: Array[Punto] = []
		for k in 4:
			if not gente[k].quieto:
				continue
			var q := Punto.crear("Hablar con el viajero", 2.2, 0.0, Color.TRANSPARENT)
			gente[k].add_child(q)
			q.usado.connect(func() -> void: quien[0] = k)
			puntos.append(q)
		while quien[0] < 0:
			await tick
		for q in puntos:
			q.queue_free()
		var k: int = quien[0]
		oidos[k] = true
		gente[k].mirar_a(jugador.global_position, 1.0)
		await UI.decir(dichos[k][0], dichos[k][1])
		if await UI.elegir("¿Qué haces?", ["Dejarle seguir", "Pedirle que te acompañe"]) == 0:
			continue
		if not dichos[k][2]:
			fallos += 1
			gente[k].quieto = false
			gente[k].fijo = false
			gente[k].solo_cerca = true
			UI.aviso("Sus papeles están en regla. Ha perdido el avión por tu culpa.", true)
			continue
		var n := gente[k]
		n.fijo = false
		n.quieto = false
		n.huye = true
		n.vel_carrera = 5.4
		_cansar(n)
		UI.aviso("¡Echa a correr!")
		fijar_objetivo("¡Atrápalo!", n)
		var q := Punto.crear("Detener", 2.6, 0.0, Color.TRANSPARENT)
		n.add_child(q)
		await q.usado
		n.huye = false
		n.quieto = true
		n.ruta.clear()
		q.queue_free()
		break
	extra = 20 - fallos * 30
	await UI.conversar([["Ladrón", "Cuatro minutos. Me faltaban cuatro minutos para no volver a veros."], ["Tú", "(Él también pensaba que bastaba con irse lejos.)"]])
	for g in gente:
		g.solo_cerca = true


## Cuatro personas pasean por la arena. Una se agacha donde no debe: hay que mirar antes de detener.
func _playa() -> void:
	var gente: Array[Npc] = []
	var culpable := azar.randi() % 4
	for k in 4:
		var n := Npc.crear(self, "civil", Vector3(775 + k % 2 * 4, 0, -36 + k * 22), 230 + k * 7)
		n.solo_cerca = false
		n.vel = 1.3
		for q in 4:
			var c := celda_libre(Vector3(774.0 + (q % 2) * 7.0, 0, -44 + k * 22 + (q / 2) * 16))
			n.ruta.append(Vector3(c.x + .5, 0, c.y + .5) * CELDA)
		n.pausa_ruta = 3.0
		gente.append(n)
	var sitio := Vector3(770, 0, 4)
	fijar_objetivo("Ve a la playa, al otro lado del puente", sitio)
	await _radio(sitio, "Están robando bolsos en la playa de Puerto Claro. Nadie ha visto quién. Cruza el puente y observa.")
	while jugador.global_position.distance_to(sitio) > 60.0 or Juego.bloqueado:
		await tick
	fijar_objetivo("Fíjate en quién se agacha junto a las toallas y detenlo", Vector3(777, 0, 0))
	UI.aviso("Uno de los cuatro que pasean es el ladrón.")
	var quien := [-1]
	var puntos: Array[Punto] = []
	for k in 4:
		var q := Punto.crear("Detener", 2.2, 0.0, Color.TRANSPARENT)
		gente[k].add_child(q)
		q.usado.connect(func() -> void: quien[0] = k)
		puntos.append(q)
	var fallos := 0
	while true:
		await tick
		var l := gente[culpable]
		l.agachar(l.espera > .5 and not l.quieto)
		if quien[0] < 0:
			continue
		var k: int = quien[0]
		quien[0] = -1
		if k == culpable:
			break
		puntos[k].queue_free()
		fallos += 1
		gente[k].mirar_a(jugador.global_position, 1.0)
		await UI.decir("Vecina" if gente[k].figura.mujer else "Conductor", "¿Yo? Yo estoy paseando, agente. Mire en mi bolsa si quiere: una toalla y arena.")
	for q in puntos:
		if is_instance_valid(q):
			q.queue_free()
	var n := gente[culpable]
	n.agachar(false)
	n.ruta.clear()
	n.huye = true
	n.vel_carrera = 5.4
	_cansar(n)
	UI.aviso("¡Echa a correr con los bolsos!")
	fijar_objetivo("¡Atrápalo!", n)
	var q := Punto.crear("Detener", 2.6, 0.0, Color.TRANSPARENT)
	n.add_child(q)
	await q.usado
	q.queue_free()
	n.huye = false
	n.quieto = true
	extra = 30 - fallos * 25
	await UI.conversar([["Ladrón", "En la playa nadie mira a nadie. Por eso vengo. Por eso venía."], ["Tú", "(Tiene razón. Nadie mira a nadie.)"]])
	for g in gente:
		g.solo_cerca = true


## Hay que pegarse a ellos con una lancha hasta que paren, y luego recoger lo que han ido tirando.
func _contrabando() -> void:
	var malos := Barco.botar(self, "lancha", Vector3(330, 0, -215), -PI / 2, Color(.04, .04, .05))
	for p: Vector3 in [Vector3(405, 0, -215), Vector3(412, 0, -130), Vector3(385, 0, -75), Vector3(330, 0, -90), Vector3(318, 0, -160)]:
		malos.ruta.append(p)
	malos.crucero = 5.0
	malos.tripular()
	var lancha: Coche = null
	for b: Coche in get_tree().get_nodes_in_group("barcos"):
		if b.policial:
			lancha = b
	fijar_objetivo("Corre a la lancha de la policía, en el pantalán del puente", lancha)
	await _radio(PANTALAN, "Lancha negra sin luces al norte del puente. Descargan tabaco, o algo peor. Coge la lancha y córtales el paso.")
	while not jugador.coche is Barco or Juego.bloqueado:
		await tick
	fijar_objetivo("Pégate a la lancha negra hasta que paren", malos)
	var fardos: Array[Node3D] = []
	var pegado := 0.0
	var t := 0.0
	var dicho := false
	var a_nado := [0.0, false]
	while pegado < 4.0:
		await tick
		if Juego.bloqueado:
			continue
		var dt := get_process_delta_time()
		_sin_lancha(lancha, dt, a_nado, "Pégate a la lancha negra hasta que paren", malos)
		var d := jugador.global_position.distance_to(malos.global_position)
		if d < 70.0 and jugador.coche is Barco:
			malos.crucero = 12.0
			if not dicho:
				dicho = true
				UI.aviso("Te han visto. ¡Están tirando la carga!")
			t += dt
			if fardos.size() < 3 and t > 1.5 + fardos.size() * 3.0:
				fardos.append(_fardo(malos.global_position + malos.global_basis.z * 5.0))
		pegado = pegado + dt if d < 13.0 and jugador.coche is Barco else maxf(pegado - dt * .5, 0.0)
	malos.ruta.clear()
	while fardos.size() < 3:
		fardos.append(_fardo(malos.global_position + Vector3(8 + fardos.size() * 5, 0, 9)))
	await UI.decir("Ladrón", "¡Vale! ¡Paro motores! Ahí no queda nada, agente. Mire, mire usted. Vacía.")
	a_nado = [0.0, false]
	while not fardos.is_empty():
		if not a_nado[1]:
			fijar_objetivo("Recoge los fardos del agua (%d)" % fardos.size(), fardos[0])
		await tick
		if not Juego.bloqueado:
			_sin_lancha(lancha, get_process_delta_time(), a_nado, "Recoge los fardos del agua (%d)" % fardos.size(), fardos[0])
		for f in fardos.duplicate():
			if jugador.coche is Barco and Vector2(f.global_position.x - jugador.global_position.x, f.global_position.z - jugador.global_position.z).length() < 6.0:
				fardos.erase(f)
				f.queue_free()
				Sonido.tocar("chapuzon", -8.0)
	extra = 30 if t < 60.0 else 0
	await UI.decir("Emisora", "Recibido. La patrullera se queda con ellos. Buen trabajo ahí fuera.")


## Quien se baja de la lancha a media misión tiene que saber volver; si se ha quedado lejos, se la acercan.
## [param e]: segundos a nado lejos de ella y si ya se le ha mandado volver.
func _sin_lancha(lancha: Coche, dt: float, e: Array, texto: String, donde: Node3D) -> void:
	if jugador.coche is Barco:
		if e[1]:
			fijar_objetivo(texto, donde)
		e[0] = 0.0
		e[1] = false
		return
	if not e[1]:
		e[1] = true
		fijar_objetivo("Vuelve a la lancha", lancha)
	if not jugador.nada or jugador.global_position.distance_to(lancha.global_position) < 25.0:
		e[0] = 0.0
		return
	e[0] += dt
	if e[0] < 5.0:
		return
	for k in 12:
		var p := jugador.global_position + Vector3(9, 0, 0).rotated(Vector3.UP, jugador.guinada + k * TAU / 12.0)
		if [Vector3.ZERO, Vector3(5, 0, 0), Vector3(-5, 0, 0), Vector3(0, 0, 5), Vector3(0, 0, -5)].all(func(o: Vector3) -> bool: return suelo(Vector3(p.x, -2, p.z) + o) < -1.0 and not Costa.en_puente(p + o)):
			lancha.global_position = Vector3(p.x, Costa.MAR, p.z)
			lancha.rapidez = 0.0
			lancha.reset_physics_interpolation()
			e[0] = 0.0
			UI.aviso("Un compañero te ha acercado la lancha.")
			return


func _fardo(p: Vector3) -> Node3D:
	var f := Recursos.caja_suelta(Vector3(1.1, .55, .75), Color(.34, .25, .13), .95)
	f.position = Vector3(p.x, Costa.MAR + .1, p.z)
	f.rotation.y = azar.randf() * TAU
	add_child(f)
	var t := f.create_tween().set_loops()
	t.tween_property(f, "position:y", Costa.MAR + .22, 1.1).set_trans(Tween.TRANS_SINE)
	t.tween_property(f, "position:y", Costa.MAR + .04, 1.1).set_trans(Tween.TRANS_SINE)
	return f


func _edificio_lejos(tipos: Array, cerca: float) -> Dictionary:
	var d := {}
	var mejor := INF
	for x: Dictionary in puertas:
		var l: float = x.portal.distance_to(jugador.global_position) if x.has("portal") else INF
		if x.tipo in tipos and l > cerca and l < mejor and x.portal.x < MEDIO:
			mejor = l
			d = x
	return d


## Se sube por dentro y se le persigue entre la maquinaria, saltando tuberías.
func _tejado() -> void:
	var d := _edificio_lejos(["edificio_c", "edificio_d"], 50.0)
	fijar_objetivo("Entra en el edificio y sube a la azotea", d.portal)
	await _radio(d.portal, "Un ladrón de pisos ha subido a una azotea y no tiene por dónde bajar. Ve con cuidado: el pretil es bajo.")
	while dentro == null or (dentro as Interior).dato.q != d.q or (dentro as Interior).sitio != "azotea" or Juego.bloqueado:
		await tick
	var arriba := dentro as Interior
	var sitios := [Vector3(5.6, 0, 5.6), Vector3(4.7, 0, -5.8), Vector3(-5.7, 0, -5.7), Vector3(-5.7, 0, 5.7)]      # las esquinas, por fuera de la maquinaria
	var n := Npc.crear(self, "civil", arriba.to_global(sitios[0]), 79)
	n.fijo = true
	n.set_meta("rival", true)
	if n.mente:      # aquí manda la persecución: ni charla ni se entretiene
		n.mente.charla.queue_free()
		n.mente = null
	n.vel = 4.6
	n.pausa_ruta = 99.0
	n.mirar_a(jugador.global_position, 1.0)
	fijar_objetivo("Atrápalo. Salta las tuberías para cortarle el paso")
	await UI.decir("Ladrón", "¡No se acerque! ¡Que salto! Bueno, no salto. ¡Pero no se acerque!")
	var q := Punto.crear("Detener", 2.0, 0.0, Color.TRANSPARENT)
	n.add_child(q)
	var hecho := [false]
	q.usado.connect(func() -> void: hecho[0] = true)
	var i := 0
	var carreras := 0
	while not hecho[0]:
		await tick
		if dentro != arriba:
			if is_instance_valid(n):
				n.visible = false
			fijar_objetivo("Vuelve a la azotea", d.portal)
			while dentro == null or (dentro as Interior).dato.q != d.q or (dentro as Interior).sitio != "azotea" or Juego.bloqueado:
				await tick
			arriba = dentro as Interior
			n.visible = true
			fijar_objetivo("Atrápalo. Salta las tuberías para cortarle el paso")
		if Juego.bloqueado or carreras >= 4:
			continue
		if n.global_position.distance_to(jugador.global_position) < 3.4 and (n.ruta.is_empty() or n.espera > 0.0):
			# a la esquina de al lado que le aleje de ti
			var yo := arriba.to_local(jugador.global_position) - arriba.to_local(n.global_position)
			var una := (i + 1) % 4
			var otra := (i + 3) % 4
			i = una if yo.normalized().dot((sitios[una] - sitios[i]).normalized()) < yo.normalized().dot((sitios[otra] - sitios[i]).normalized()) else otra
			carreras += 1
			n.espera = 0.0
			n.i_ruta = 0
			n.ruta = [arriba.to_global(sitios[i])] as Array[Vector3]
			n.vel = 4.8 - carreras * .5
			if carreras == 4:
				UI.aviso("Ya no puede más. ¡Ahora!")
	q.queue_free()
	n.ruta.clear()
	n.quieto = true
	extra = 20
	await UI.conversar([["Ladrón", "Cuatro plantas con una tele al hombro y me para una tubería. Una tubería."], ["Tú", "(Desde aquí arriba se ve mi casa. Y la ventana que dejé abierta.)"]])
	await get_tree().create_timer(.1).timeout
	n.queue_free()


const RESTOS := [Vector3(-420, 0, -150), Vector3(-560, 0, 190), Vector3(-470, 0, 250)]


func _vuela(a: Aeronave) -> bool:
	return a.tipo != "avion" and a.cerrado == "" and a.dano < 1.0 and a.is_in_group("aeronaves") and not a.is_queued_for_deletion()


## El helicóptero de la policía; si se ha perdido, la avioneta o el helicóptero que quede más cerca; y si no queda nada, traen otro.
func _aparato_de_busqueda() -> Aeronave:
	var otro: Aeronave = null
	for a: Aeronave in get_tree().get_nodes_in_group("aeronaves"):
		if _vuela(a):
			if a.policial:
				return a
			if otro == null or a.global_position.distance_squared_to(jugador.global_position) < otro.global_position.distance_squared_to(jugador.global_position):
				otro = a
	return otro if otro else _helicoptero_policial()


## Se busca desde el aire una columna de humo en el valle.
func _busqueda() -> void:
	var zonas: Array = RESTOS.duplicate()
	zonas.shuffle()
	var p: Vector3 = zonas[2]
	p.y = suelo(p)
	var caida := Recursos.modelo("avioneta", {"pintura": Color(.75, .72, .2)})
	caida.position = p + Vector3(0, -.15, 0)
	caida.rotation = Vector3(-.16, azar.randf() * TAU, .22)
	add_child(caida)
	var humo := _humo(self)
	humo.position = p + Vector3(0, 1.5, 0)
	humo.scale = Vector3.ONE * 3.0
	var n := Npc.crear(self, "civil", p + Vector3(5, 0, 4), 74)
	n.fijo = true
	n.quieto = true
	n.global_position.y = suelo(n.global_position)
	var aparato := _aparato_de_busqueda()
	fijar_objetivo("Ve al aeropuerto y sube a un helicóptero o a una avioneta", aparato)
	await _radio(Aeropuerto.HELIPUERTOS[0], "Una avioneta ha dejado de contestar sobre el valle. Necesitamos ojos en el aire. Busca humo.")
	var i := 0
	while i < 3:
		await tick
		var a := jugador.coche as Aeronave
		if a == null or a.tipo == "avion":
			if not is_instance_valid(objetivo) or not objetivo is Aeronave or not _vuela(objetivo):
				fijar_objetivo("Sube a un helicóptero o a una avioneta", _aparato_de_busqueda())
			continue
		var z: Vector3 = zonas[i]
		if not objetivo is Vector3 or objetivo.distance_to(z) > 1.0:
			fijar_objetivo("Sobrevuela el valle (%d/3)" % (i + 1), z)
		if not a.en_tierra and Vector2(a.global_position.x - z.x, a.global_position.z - z.z).length() < 75.0:
			i += 1
			if i < 3:
				UI.aviso("Aquí no hay nada. Sigue buscando.")
	await UI.decir("Estudiante", "¡Aquí! ¡Aquí abajo! ¡Estoy bien! ¡La avioneta no, pero yo sí!")
	UI.aviso("Posición enviada. Los equipos de tierra van para allá.")
	fijar_objetivo("Vuelve y aterriza en el aeropuerto", Aeropuerto.HELIPUERTOS[0])
	while true:
		await tick
		var a := jugador.coche as Aeronave
		if not Juego.bloqueado and (a == null and jugador.figura.visible or a != null and a.en_tierra) and Aeropuerto.dentro(jugador.global_position):
			break
	humo.emitting = false
	extra = 20
	await UI.decir("Médica", "Dos costillas y un susto. Dice que lo primero que vio fue su sombra pasándole por encima.")


## Dentro de un local de verdad: se puede hablar o acabar a golpes.
func _bronca() -> void:
	var d := {}
	var mejor := INF
	for x in puertas:
		var l: float = x.tienda.distance_to(jugador.global_position)
		if x.clase == "bar" and l > 50.0 and l < mejor:
			mejor = l
			d = x
	fijar_objetivo("Entra en " + d.nombre, d.tienda)
	await _radio(d.tienda, "Un hombre está rompiendo vasos en un bar. El dueño se ha encerrado en el almacén.")
	while dentro == null or not (dentro as Interior).dato.has("q") or (dentro as Interior).dato.q != d.q or (dentro as Interior).sitio != "local" or Juego.bloqueado:
		await tick
	var local := dentro as Interior
	var n := Npc.crear(self, "civil", local.global_position + Vector3(1.6, 0, .6), 76)
	n.fijo = true
	n.quieto = true
	n.set_meta("rival", true)
	n.mente = Mente.new(n, 2)
	n.mente.charla.condicion = func() -> bool: return false
	n.mirar_a(jugador.global_position, 1.0)
	local.tree_exiting.connect(func() -> void:
		if is_instance_valid(n):
			n.queue_free())
	await UI.conversar([["Ladrón", "¿Y tú qué miras, uniforme? ¡Otra copa! ¡He dicho que otra!"], ["Tú", "(Tiene un vaso roto en la mano y no sabe que se ha cortado.)"]])
	var hecho := [false]
	n.suelta = func() -> void: hecho[0] = true
	match await UI.elegir("Se te encara", ["Estás sangrando. Siéntate y cuéntame qué ha pasado.", "Suelta eso. Última vez que te lo digo.", "Agarrarlo del brazo."]):
		0:
			extra = 35
			await UI.conversar([["Ladrón", "Me han echado. Veintidós años. Me han echado con un mensaje."], ["Tú", "(Se ha quedado sentado, mirándose la mano. No hacía falta nada más.)"]])
			hecho[0] = true
		1:
			await UI.decir("Ladrón", "¿Última? ¡Ven a quitármelo!")
			n.retar()
		_:
			extra = -20
			n.retar()
	if not hecho[0]:
		UI.aviso("Golpea y cúbrete. Cuando eche el brazo atrás, va a pegar.")
	while not hecho[0] and is_instance_valid(n) and dentro == local:
		await tick
		if not Juego.bloqueado and is_instance_valid(n) and not n.pelea and n.ko <= 0.0:
			n.retar()
	if not hecho[0]:
		extra = -45


func vencido(n: Npc, _en_el_suelo: bool) -> void:
	if n.suelta.is_valid():
		return
	UI.aviso("Ha tenido bastante.")


## Arriba de la cascada, con el tobillo torcido. Hay que bajarlo andando por el sendero.
func _senderista() -> void:
	var s: Array = Campo.d.subida
	var q: Array = s[s.size() - 3]
	var p := Vector3(q[0], q[2], q[1])
	var n := Npc.crear(self, "civil", p, 78)
	n.quieto = true
	n.solo_cerca = true
	n.agachar()
	var ir := Punto.crear("Vendarle el tobillo", 2.4, 4.0)
	n.add_child(ir)
	fijar_objetivo("Busca al senderista en lo alto del Salto", n)
	await _radio(p, "Un senderista salió de madrugada hacia el Salto del Ciervo y no contesta. Carretera del oeste, pasado el puente de madera.")
	await ir.usado
	ir.queue_free()
	await UI.conversar([["Conductor", "Me resbalé haciendo una foto. Qué tontería, ¿verdad? Toda la noche oyendo el agua."], ["Tú", "(Desde aquí arriba la ciudad parece un sitio tranquilo.)"]])
	n.agachar(false)
	n.quieto = false
	n.seguir_a = jugador
	n.seguir_vel = 1.9
	var fin := Vector3(-556, 0, 4)
	fin.y = suelo(fin)
	fijar_objetivo("Acompáñalo sendero abajo, sin dejarlo atrás", fin)
	while n.global_position.distance_to(fin) > 7.0:
		await tick
		if not Juego.bloqueado and n.global_position.distance_to(jugador.global_position) > 30.0 and t_aviso_espera <= 0.0:
			t_aviso_espera = 8.0
			UI.aviso("Espéralo: cojea.")
		t_aviso_espera -= get_process_delta_time()
	extra = 20
	n.seguir_a = null
	await UI.decir("Conductor", "Desde aquí me apaño. Le debo una, agente. Una de verdad.")
	_dispersar(n)


var t_aviso_espera := 0.0


## Hablar con tres vecinos de verdad: lo que digas cambia lo que piensan de ti.
func _paseo() -> void:
	if UI.automatico:
		Vecinos.en_pruebas = true
	Vecinos.cuenta = 0
	fijar_objetivo("Habla con los vecinos (0/3)")
	await UI.decir("Marcos", "Hoy a pie y sin prisa. Pregunta, escucha. La gente sabe cosas que no sabe que sabe.")
	while Vecinos.cuenta < 3 or Juego.bloqueado:
		await tick
		UI.objetivo("Habla con los vecinos (%d/3)" % mini(Vecinos.cuenta, 3))
		var mejor: Npc = null
		for n in peatones:
			if not n.mente.recuerdo.get("hablado") and Vecinos.disponible(n) and (mejor == null or n.global_position.distance_squared_to(jugador.global_position) < mejor.global_position.distance_squared_to(jugador.global_position)):
				mejor = n
		objetivo = mejor
	Vecinos.en_pruebas = false
	await UI.conversar([["Marcos", "Tres conversaciones y ni una multa. Así se hace barrio."], ["Tú", "(Me cuentan a quién temen. Ninguno sabe que lo tiene delante.)"]])


func _incendio() -> void:
	var c := centro(manzana_a(jugador.global_position, 1, 2))
	var foco := Node3D.new()
	foco.position = c + Vector3(-6, 3.0, -16.6)
	add_child(foco)
	var h := _humo(foco)
	h.amount = 60
	h.lifetime = 5.0
	h.scale_amount_max = 4.0
	suceso("alboroto", foco.position, 40.0)
	fijar_objetivo("Acude al incendio", c + Vector3(-6, 0, -19))
	await _radio(c, "Humo en un edificio. Los bomberos están a ocho minutos. Avisa puerta por puerta.")
	var t := 42.0 + jugador.global_position.distance_to(c) / 5.0
	var puertas: Array[Punto] = []
	for p: Vector3 in [Vector3(-10.5, 0, -18.2), Vector3(-3.2, 0, -18.2), Vector3(-18.2, 0, -4.5), Vector3(-18.2, 0, -12)]:
		var q := poner_punto(Punto.crear("Aporrear la puerta", 2.4, 1.5).en_pared("aporrear", c + (Vector3(p.x, 0, -17.0) if p.z < -17.5 else Vector3(-17.0, 0, p.z)), Vector3(0, 0, -1) if p.z < -17.5 else Vector3(-1, 0, 0)), c + p)
		puertas.append(q)
		q.usado.connect(func() -> void:
			puertas.erase(q)
			Sonido.tocar("golpe", -8.0, 1.3)
			var n := Npc.crear(self, "civil", q.global_position, 110 + puertas.size())
			n.gritar("susto", true)
			_dispersar(n)
			q.queue_free())
	while not puertas.is_empty() and t > 0.0:
		objetivo = puertas[0]
		UI.objetivo("Avisa a los vecinos (%d) · %d s" % [puertas.size(), int(t)])
		await tick
		if not Juego.bloqueado:
			t -= get_process_delta_time()
	for q in puertas:
		q.queue_free()
	h.emitting = false
	if t > 0.0:
		extra = 25
		await UI.conversar([["Tendera", "Llamó usted a mi puerta. Nadie más lo hizo. No se me va a olvidar."], ["Tú", "(Darío Montes quemó uno igual para cobrar el seguro. Allí no llamó nadie.)"]])
		Juego.fiarse(barrio(c), 2)
	else:
		extra = -40
		await UI.decir("Médica", "Han tragado mucho humo. Saldrán de esta, pero por minutos.")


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
		if p not in Juego.pistas:
			continue
		var g_: String = {"camaras": "grabadora", "cuerpo": "recoger"}.get(p, "quemar")
		var sitio := c + Vector3(0, 0, -14 + azar.randi_range(0, 1) * 28)
		var q := Punto.crear(texto, 2.4, {"camaras": 6.0, "cuerpo": 7.0}.get(p, 5.5), Color(1, .3, .2)).hacer(g_)
		var atrezo: Node3D
		if p == "camaras":
			q.en_pared(g_, sitio + Vector3(-1.9, 0, 0), Vector3(1, 0, 0))
			atrezo = cuadro(sitio + Vector3(-1.9, 0, 0), Vector3(1, 0, 0))
		elif p == "cuerpo":
			atrezo = Gesto.restos()
			q.add_child(atrezo)
			atrezo.position.y = altura(sitio)
		poner_punto(q, sitio)
		q.ilegal = true
		for k in 2 + (1 if Juego.dia > 3 else 0):
			var g := Npc.crear(self, "policia", q.position + Vector3(0, 0, 5 * signf(q.position.z - c.z)), 70 + k)
			var z := signf(q.position.z - c.z) * 19.5
			g.ruta = [c + Vector3(-13 + k * 3, 0, z), c + Vector3(13 - k * 3, 0, z)] as Array[Vector3]
			g.pausa_ruta = 2.0 + k
			g.vigilar(13.0, 0.65, 0.9)
		fijar_objetivo("Borra las pistas de anoche sin que te vean (o vete a casa)", q)
		var hecho := [false]
		q.usado.connect(func() -> void: hecho[0] = true)
		while not hecho[0] and p in Juego.pistas:     # la policía puede encontrarla antes
			if atrezo and p == "cuerpo":
				atrezo.visible = jugador.gesto == null
			await tick
		q.queue_free()
		if not hecho[0]:
			continue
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
	jugador.dejar_trabajo()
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

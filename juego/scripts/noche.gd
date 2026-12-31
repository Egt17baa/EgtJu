# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Noche extends Ciudad
## Caza nocturna: elegir objetivo, seguirlo, actuar sin testigos y deshacerse del cuerpo.

const EXPEDIENTES := [
	["Andrés Lobo", "PERSONAL", "Conducía borracho el coche que mató a tu hermana. Su abogado consiguió que no pisara la cárcel.", "calle"],
	["Ramiro Cuesta", "IMPUNE", "Prestamista. Dos familias se arruinaron y un padre no lo soportó. Los testigos se retractaron.", "escolta"],
	["Néstor Vidal", "IMPUNE", "Vende pastillas adulteradas a la puerta de los locales. Cuatro muertos en un año.", "trato"],
	["Olga Ferrer", "PERSONAL", "Jueza. Cobró por absolver a Lobo. Tienes la copia de la transferencia.", "cebo"],
	["Darío Montes", "IMPUNE", "Quemó un edificio con gente dentro para cobrar el seguro.", "sabotaje"],
	["Iván Kroll", "IMPUNE", "Trafica con personas desde el puerto. Tu comisaría lo sabe y mira a otro lado.", "puerto"],
	["Saúl Prieto", "PERSONAL", "Tu antiguo instructor. Falsificó el informe que cerró el caso de tu hermana.", "paranoico"],
	["Bruno Sáez", "IMPUNE", "Exagente. Mató a un detenido esposado y salió absuelto.", "escolta"],
]
const PISTAS_MODO := {
	"calle": "Rutina: pasea solo por su manzana.", "escolta": "Protección: lleva dos escoltas.", "trato": "Cita: cierra tratos en el parque, a oscuras.",
	"cebo": "Encierro: no sale del portal. Una llamada puede hacerle salir.", "sabotaje": "Coche: vuelve siempre a él. Si no arranca, se quedará mirando el motor.",
	"puerto": "Fortaleza: el puerto, con guardias y cámaras.", "paranoico": "Paranoico: se gira a menudo y ve más que nadie.",
}
const EQUIPO := [["Ropa oscura (50 €): te ven desde menos lejos", 50, "ropa"], ["Inhibidor (60 €): las cámaras alcanzan menos", 60, "inhibidor"], ["Material de limpieza (40 €): sin restos", 40, "limpieza"]]

var objetivo_npc: Npc
var nombre := ""
var modo := "calle"
var muerto := false
var resuelto := false
var encerrado := false
var terminado := false
var extra: Array[String] = []
var casa: Punto
var vertederos: Array[Punto] = []


func _ready() -> void:
	construir(true, Juego.dia % 2 == 0)
	segundos_despiste = 6.0 + Juego.dia * 0.5
	jugador = Jugador.crear(self, "asesino", frente_casa() + Vector3(0, 0, -3))
	poblar(16, 7)
	var c := Coche.crear(self, centro(CASA) + Vector3(6, 0, -23.0), PI / 2, 2)
	c.add_to_group("mio")
	UI.mostrar_hud(self)
	_caza.call_deferred()


func _caza() -> void:
	await tick
	if Juego.dia == 1:
		await UI.decir("Tú", "(El uniforme, en el armario. La ley ya tuvo su oportunidad con ellos.)")
	var libres: Array[int] = []
	for i in EXPEDIENTES.size():
		if i not in Juego.victimas:
			libres.append(i)
	if Juego.dia > 1:
		libres.shuffle()   # cada partida ofrece un orden distinto; la primera noche siempre es sencilla
	libres = libres.slice(0, 2)
	var i: int = libres[await UI.elegir("¿Quién esta noche?", libres.map(_ficha))]
	nombre = EXPEDIENTES[i][0]
	while extra.size() < EQUIPO.size():
		var ops := ["Salir a la calle"]
		var que := []
		for e in EQUIPO:
			if e[2] not in extra and Juego.dinero >= e[1]:
				ops.append(e[0])
				que.append(e)
		if ops.size() == 1:
			break
		var r := await UI.elegir("Equipo (tienes %d €)" % Juego.dinero, ops, "Cada compra ayuda, pero deja un recibo que alguien puede encontrar.")
		if r == 0:
			break
		Juego.dinero -= que[r - 1][1]
		Juego.sumar_prueba("compras", 4)
		extra.append(que[r - 1][2])
	_desplegar(i)


func _ficha(i: int) -> String:
	return "%s · %s\n%s\n%s" % [EXPEDIENTES[i][0], EXPEDIENTES[i][1], EXPEDIENTES[i][2], PISTAS_MODO[EXPEDIENTES[i][3]]]


func _desplegar(i: int) -> void:
	modo = EXPEDIENTES[i][3]
	var m := manzana_a(frente_casa(), 2, 4)
	var r := acera(m)
	if modo == "trato":
		m = PARQUE[azar.randi() % 4]
		r = acera(m, 13.0)
	elif modo == "puerto":
		m = PUERTO
		r = acera(m, 16.0)
	objetivo_npc = Npc.crear(self, "traje", r[0], 300 + i)
	objetivo_npc.ruta = r
	objetivo_npc.i_ruta = 1
	objetivo_npc.vel = 1.25
	objetivo_npc.pausa_ruta = 5.0
	objetivo_npc.vigilar(8.0, 0.75, 0.75)
	_preparar_modo(m, r)
	var q := Punto.crear("Atacar por la espalda", 1.9, 0.0, Color.TRANSPARENT)
	q.ilegal = true
	q.condicion = _por_la_espalda
	objetivo_npc.add_child(q)
	q.usado.connect(_matar.bind(q))
	# policía: más agentes, con mejor vista, cada noche
	var total := 4 + Juego.dia * 2
	for k in total:
		var b := m if k < 1 + Juego.dia / 3 else Vector2i(clampi(m.x + azar.randi_range(-2, 2), 0, 8), clampi(m.y + azar.randi_range(-2, 2), 0, 8))
		var n := patrulla(b, k * 3 + 2)
		n.vigilar((12.0 + Juego.dia) * (0.78 if "ropa" in extra else 1.0), 0.55, 0.75 + Juego.dia * 0.1)
		n.vel_carrera = 4.9 + Juego.dia * 0.15
	_cabinas(m)
	for k in 4 + Juego.dia * 2:
		var b := m if k < 2 else Vector2i(clampi(m.x + azar.randi_range(-1, 1), 0, 8), clampi(m.y + azar.randi_range(-1, 1), 0, 8))
		var lado := (k * 3 + azar.randi() % 2) % 4
		CamaraSeg.crear(self, centro(b) + Vector3(16.6, 0, -17.3).rotated(Vector3.UP, lado * PI / 2), lado * PI / 2 - PI / 4, (10.0 + Juego.dia * .5) * (0.55 if "inhibidor" in extra else 1.0))
	if objetivo == null:
		fijar_objetivo("Sigue a %s sin que te vean" % nombre, objetivo_npc)
	UI.aviso("Lo encontrarás en " + barrio(objetivo_npc.global_position))


func _escolta(pos: Vector3, ruta: Array[Vector3], sem: int) -> Npc:
	var g := Npc.crear(self, "traje", pos, sem)
	g.ruta = ruta
	g.i_ruta = 1
	g.vigilar(11.0 + Juego.dia * .5, 0.6, 1.0)
	g.vel_carrera = 5.0
	return g


func _preparar_modo(m: Vector2i, r: Array[Vector3]) -> void:
	var c := centro(m)
	match modo:
		"escolta":
			# uno abre camino y otro patrulla en sentido contrario: hay que esperar el hueco
			var g := _escolta(r[0].lerp(r[1], .14), r, 501)
			g.vel = objetivo_npc.vel
			g.pausa_ruta = objetivo_npc.pausa_ruta
			var al := r.duplicate()
			al.reverse()
			_escolta(al[0], al, 502).vel = 1.5
		"trato":
			objetivo_npc.pausa_ruta = 9.0
			_escolta(c + Vector3(0, 0, -8), [c + Vector3(0, 0, -8), c + Vector3(0, 0, 9)] as Array[Vector3], 503).pausa_ruta = 4.0
		"puerto":
			for k in 3:
				var z := -16.0 + k * 16.0
				_escolta(c + Vector3(-17, 0, z), [c + Vector3(-17, 0, z), c + Vector3(17, 0, z)] as Array[Vector3], 504 + k).pausa_ruta = 2.0 + k
		"paranoico":
			objetivo_npc.alcance = 12.0
			objetivo_npc.angulo = 0.9
			_girarse()
		"cebo":
			# espera pegado al portal, mirando a la calle; no hay espalda que atacar
			encerrado = true
			objetivo_npc.ruta.clear()
			objetivo_npc.global_position = c + Vector3(9.5, 0, -17.8)
			objetivo_npc.rotation.y = 0.0
			var cab := _cabina(c + Vector3(-20, 0, 9), "Llamarle con voz falsa")
			fijar_objetivo("Hazle salir: llama desde la cabina", cab)
			cab.usado.connect(func() -> void:
				cab.queue_free()
				if muerto:
					return
				encerrado = false
				UI.decir("Tú", "(«Señoría, soy del juzgado. Hay un problema con la transferencia. Baje al callejón. Sola.»)")
				objetivo_npc.ruta = [c + Vector3(1, 0, -19), c + Vector3(-1, 0, 9), c + Vector3(-1, 0, 11)] as Array[Vector3]
				objetivo_npc.i_ruta = 0
				objetivo_npc.pausa_ruta = 14.0
				if not muerto:
					fijar_objetivo("Espera a %s en el callejón" % nombre, objetivo_npc))
		"sabotaje":
			for o: Coche in get_tree().get_nodes_in_group("coches"):
				if o.ruta.is_empty() and not o.is_in_group("mio") and o.global_position.distance_to(c + Vector3(23, 0, 3)) < 6.0:
					o.queue_free()
			var car := Coche.crear(self, c + Vector3(23, 0, 3), 0, 3)
			var q := Punto.crear("Sabotear su coche", 3.4, 2.5, Color(1, .3, .2))
			q.ilegal = true
			car.add_child(q)
			fijar_objetivo("Sabotea su coche para que se quede solo", car)
			q.usado.connect(func() -> void:
				q.queue_free()
				if muerto:
					return
				UI.aviso("No arrancará. Escóndete: volverá enseguida.")
				var f := car.global_position + Vector3(-2.8, 0, -3.2)
				objetivo_npc.ruta = [f] as Array[Vector3]
				objetivo_npc.i_ruta = 0
				objetivo_npc.pausa_ruta = 30.0
				objetivo_npc.vel = 2.2
				objetivo_npc.espera = 0.0
				fijar_objetivo("Espera a %s junto al coche" % nombre, objetivo_npc)
				while is_instance_valid(objetivo_npc) and not muerto and objetivo_npc.global_position.distance_to(f) > 1.0:
					await tick
				if not muerto and not objetivo_npc.huye:
					# absorto en el motor: apenas vigila
					objetivo_npc.alcance = 3.5
					objetivo_npc.quieto = true
					objetivo_npc.rotation.y = -PI / 2
					UI.aviso("Está mirando el motor. Ahora."))


func _girarse() -> void:
	var t := 5.0
	while is_instance_valid(objetivo_npc) and not muerto and not objetivo_npc.huye:
		await tick
		if Juego.bloqueado or not is_instance_valid(objetivo_npc):
			continue
		t -= get_process_delta_time()
		if t <= 0.0:
			t = azar.randf_range(4.0, 7.0)
			objetivo_npc.rotation.y += PI
			objetivo_npc.espera = 1.6


func _cabina(p: Vector3, texto: String) -> Punto:
	var mod := Recursos.modelo("cabina")
	mod.position = p + Vector3(0, .07, 0)
	mod.rotation.y = PI / 2 if absf(fposmod(p.x + PASO / 2, PASO) - PASO / 2) > 18.0 else 0.0
	add_child(mod)
	obstaculo(p, 1.0, 1.0, 2.4, false, 0.0)
	var q := poner_punto(Punto.crear(texto, 2.4, 1.5, Color(.4, .8, 1)), p)
	return q


## Cabinas para dar un falso aviso y despejar la zona de policías.
func _cabinas(m: Vector2i) -> void:
	var usadas: Array[Vector2i] = []
	for d: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]:
		var b := Vector2i(clampi(m.x + d.x, 0, 8), clampi(m.y + d.y, 0, 8))
		if b in usadas or b in PARQUE or b in [PUERTO, BOSQUE, OBRA, CASA]:
			continue
		usadas.append(b)
		var q := _cabina(centro(b) + Vector3(20, 0, -9), "Dar un aviso falso")
		q.usado.connect(func() -> void:
			var lejos := centro(manzana_a(q.global_position, 1, 2)) + Vector3(0, 0, -19)
			var idos := 0
			for n: Npc in get_tree().get_nodes_in_group("vigilantes"):
				if n != objetivo_npc and n.global_position.distance_to(q.global_position) < 80.0 and not n.persigue:
					n.investigar(lejos)
					n.t_investiga = -45.0   # tardan en darse cuenta de que era mentira
					idos += 1
			UI.aviso("«Disparos en %s». %d se marchan." % [barrio(lejos), idos] if idos else "Nadie cerca ha respondido al aviso.")
			q.queue_free())


## Trabajo opcional: colarse por detrás de la comisaría y aligerar el expediente.
func _sala_de_pruebas() -> void:
	if Juego.total_pruebas() < 15:
		return
	var p := centro(COMISARIA) + Vector3(-6, 0, 11.2)
	var q := poner_punto(Punto.crear("Forzar la sala de pruebas", 2.4, 5.0, Color(1, .3, .2)), p)
	q.ilegal = true
	for k in 2:
		var g := Npc.crear(self, "policia", p + Vector3(-9 + k * 20, 0, 4), 601 + k)
		g.ruta = [g.position, p + Vector3(9 - k * 14, 0, 4)] as Array[Vector3]
		g.pausa_ruta = 2.5 + k
		g.vigilar(12.0, .55, 1.0)
	UI.aviso("Opcional: la sala de pruebas de la comisaría está casi vacía a estas horas.")
	q.usado.connect(func() -> void:
		var cat := Juego.rebajar_pruebas(15)
		q.queue_free()
		Sonido.tocar("exito")
		UI.aviso("Has hecho desaparecer pruebas: " + Juego.CATEGORIAS[cat]))


func _por_la_espalda() -> bool:
	if muerto or jugador.carga or (encerrado and not objetivo_npc.huye):
		return false
	var d := (jugador.global_position - objetivo_npc.global_position).normalized()
	return objetivo_npc.frente().dot(d) < 0.25


func _matar(q: Punto) -> void:
	q.queue_free()
	muerto = true
	objetivo_npc.quieto = true
	Juego.victimas.append(EXPEDIENTES.map(func(e: Array) -> String: return e[0]).find(nombre))
	Juego.ultimo_barrio = barrio(jugador.global_position)
	Juego.bloqueado = true
	await UI.fundir(1.0, 0.15)
	Sonido.tocar("golpe")
	objetivo_npc.morir()
	if not UI.automatico:
		await get_tree().create_timer(0.7).timeout
	if not is_inside_tree():
		return
	Juego.bloqueado = false
	UI.fundir(0.0, 0.5)
	var testigos := 0
	for n in peatones:
		if n.global_position.distance_to(jugador.global_position) < 13.0 and paso_directo(n.global_position, jugador.global_position):
			testigos += 1
			n.huye = true
	if testigos > 0:
		Juego.agregar_pista("testigos")
		UI.aviso("¡Te han visto! Alguien está llamando a la policía.", true)
		for n: Npc in get_tree().get_nodes_in_group("vigilantes"):
			if n.global_position.distance_to(jugador.global_position) < 70.0:
				n.investigar(jugador.global_position)
	else:
		UI.aviso("Nadie ha visto nada.")
	var c := Punto.crear("Cargar el cuerpo", 2.2, 1.2, Color.TRANSPARENT)
	c.ilegal = true
	objetivo_npc.add_child(c)
	c.condicion = func() -> bool: return jugador.carga == null
	c.usado.connect(func() -> void:
		jugador.coger(objetivo_npc)
		_ir_a_verter())
	fijar_objetivo("Recoge el cuerpo (o huye a casa y déjalo)", objetivo_npc)
	casa = poner_punto(Punto.crear("Volver a casa", 3.0), frente_casa())
	casa.en_coche = true
	casa.condicion = func() -> bool: return not perseguido() and jugador.carga == null
	casa.usado.connect(_fin)


func _ir_a_verter() -> void:
	for s in ([] if not vertederos.is_empty() else [[PUERTO, Vector3(0, 0, 0), "Hundirlo en el puerto"], [BOSQUE, Vector3(0, 0, 0), "Enterrarlo en el pinar"], [OBRA, Vector3(0, 0, 0), "Ocultarlo en la obra"]]):
		var q := poner_punto(Punto.crear(s[2], 6.0, 2.5), centro(s[0]) + s[1])
		q.ilegal = true
		q.en_coche = true
		q.condicion = _tiene_cuerpo.bind(q)
		q.usado.connect(_verter)
		vertederos.append(q)
	var cerca := vertederos[0]
	for q in vertederos:
		if q.global_position.distance_to(jugador.global_position) < cerca.global_position.distance_to(jugador.global_position):
			cerca = q
	fijar_objetivo("Mételo en un maletero y deshazte de él", cerca)


func cuerpo_soltado() -> void:
	fijar_objetivo("Recoge el cuerpo (o huye a casa y déjalo)", objetivo_npc)


func _tiene_cuerpo(q: Punto) -> bool:
	if resuelto:
		return false
	if jugador.carga or (jugador.coche and jugador.coche.cuerpo):
		return true
	for c: Coche in get_tree().get_nodes_in_group("coches"):
		if c.cuerpo and c.global_position.distance_to(q.global_position) < 24.0:
			return true
	return false


func _verter() -> void:
	resuelto = true
	jugador.quitar_carga()
	for c: Coche in get_tree().get_nodes_in_group("coches"):
		c.cuerpo = null
	objetivo_npc.queue_free()
	for q in vertederos:
		q.queue_free()
	vertederos.clear()
	Sonido.tocar("golpe", -6.0, 0.7)
	if "limpieza" not in extra and azar.randf() < 0.3 + Juego.dia * 0.05:
		Juego.agregar_pista("cuerpo")
		UI.aviso("Has dejado restos por el camino.", true)
	else:
		UI.aviso("Como si nunca hubiera existido.")
	fijar_objetivo("Vuelve a casa sin que te sigan", casa)
	_sala_de_pruebas()


func _fin() -> void:
	if terminado:
		return
	terminado = true
	if not resuelto:
		Juego.agregar_pista("cuerpo")
		Juego.sumar_prueba("cuerpo", 6)
	Sonido.tocar("exito", -6.0)
	var sigue := Juego.cerrar_noche(true)
	await UI.decir("Tú", "(Ducha. Lavadora. Dos horas de sueño. Luego, la placa.)")
	Juego.ir(sigue)


func es_sospechoso(n: Npc) -> bool:
	if n == objetivo_npc:
		return jugador.coche == null and not muerto
	if jugador.coche:
		# conduciendo solo llamas la atención si vas a toda velocidad
		return absf(jugador.coche.rapidez) > 15.0
	return true


func alertado(n: Npc) -> void:
	if n == objetivo_npc:
		if not n.huye:
			n.huye = true
			n.vel_carrera = 4.6
			UI.aviso("Te ha visto y huye. Alcánzalo antes de que dé la alarma.", true)
			for v: Npc in get_tree().get_nodes_in_group("vigilantes"):
				if v != n and v.global_position.distance_to(n.global_position) < 45.0:
					v.investigar(n.global_position)
		return
	if n.persigue:
		return
	n.persigue = true
	n.sin_ver = 0.0
	UI.aviso("¡Alto, policía! Piérdelos de vista.", true)
	# desde la tercera noche piden refuerzos en coche
	if Juego.dia >= 3 and get_tree().get_nodes_in_group("refuerzos").is_empty():
		var r := calzada(manzana_a(jugador.global_position, 1, 2))
		var c := Coche.crear(self, r[0], 0, 0, true)
		c.add_to_group("refuerzos")
		c.persigue = true
		c.sirena(true)
		_perder_refuerzo(c)


func _perder_refuerzo(c: Coche) -> void:
	var fuera := 0.0
	while is_instance_valid(c) and c.persigue:
		await tick
		if Juego.bloqueado:
			continue
		var d := c.global_position.distance_to(jugador.global_position)
		if d > 60.0 or not linea_libre(c.global_position + Vector3.UP * 1.6):
			fuera += get_process_delta_time()
		else:
			fuera = 0.0
		if fuera > segundos_despiste + 2.0:
			c.persigue = false
			c.sirena(false)
			c.remove_from_group("refuerzos")
			UI.aviso("Has despistado al patrulla.")


func grabado_por(c: CamaraSeg) -> void:
	c.grabado = true
	Juego.agregar_pista("camaras")
	UI.aviso("Una cámara te ha grabado. Mañana tendrás que borrar la cinta.", true)


func pillado(_por: Node3D) -> void:
	if terminado:
		return
	terminado = true
	Sonido.tocar("alerta")
	if muerto and not resuelto:
		Juego.agregar_pista("cuerpo")
	var ultima := Juego.perder_vida()
	var sigue := "traicion" if ultima else Juego.cerrar_noche(muerto)
	if ultima:
		await UI.decir("Policía", "¡Quieto! Quítate la capucha. Despacio.")
		Juego.ir("traicion")
		return
	var huida: String = ["Te revuelves y escapas por los tejados, pero ahora conocen tu altura y tu voz.", "Un forcejeo, un disparo al aire, un callejón. Escapas con un rasguño y sin margen."][clampi(2 - Juego.vidas, 0, 1)]
	var quedan := "Vidas restantes: %d." % Juego.vidas
	await UI.conversar([["Policía", "¡Quieto! ¡Las manos donde pueda verlas!"], ["", huida + " " + quedan, [huida, quedan]]])
	Juego.ir(sigue)

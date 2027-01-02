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
	["Héctor Salas", "IMPUNE", "Constructor. Usó hormigón podrido: murieron nueve obreros y culpó al capataz.", "apagon"],
	["Víctor Aranda", "IMPUNE", "Dueño de una empresa de seguridad. Sus hombres apalean a quien no paga.", "disfraz"],
	["Rubén Cano", "PERSONAL", "Testigo falso. Juró ante el juez que tu hermana cruzó en rojo.", "chofer"],
	["Julio Rey", "IMPUNE", "Estafó a cuatrocientos jubilados. Su socio le cubre siempre las espaldas.", "pareja"],
	["Simón Vera", "IMPUNE", "Mata copiando tus métodos. Los periódicos ya no distinguen sus víctimas de las tuyas.", "imitador"],
	["Gonzalo Paz", "IMPUNE", "Cirujano. Vendía los puestos de la lista de espera. Once personas murieron esperando.", "senuelo"],
	["Laura Cifuentes", "PERSONAL", "Perito. Cambió la tasa de alcohol de Lobo en el informe. Esta noche se va del país.", "huida"],
	["Consejero Ibarra", "PERSONAL", "Ordenó perder la prueba que condenaba a Lobo. Guarda copia de todo, por si acaso.", "papeles"],
	["Esteban Lara", "IMPUNE", "Naviero. Dejó hundirse una patera para no pagar el rescate. Duerme en su yate, fondeado, donde cree que nadie llega.", "yate"],
	["Matías Roldán", "IMPUNE", "Cazador furtivo, y algo peor. Dos excursionistas no volvieron del valle. Acampa junto a la laguna.", "laguna"],
	["Leandro Quiroga", "IMPUNE", "Exboxeador. Cobra deudas tirando a la gente por la ventana. Esta noche fuma solo en una azotea.", "azotea"],
	["Berta Olmos", "PERSONAL", "Periodista. Le pagaron por escribir que tu hermana iba bebida. Pasea de madrugada por la playa.", "playa"],
	["Tomás Iriarte", "IMPUNE", "Piloto. Lanza al mar lo que le estorba, y una vez le estorbó gente. Esta noche prepara su avioneta.", "aeroclub"],
	["Ramiro Gálvez", "IMPUNE", "Cobra a los comercios de Gran Vía por no romperles el cristal. Manda a chavales que le deben dinero.", "trato"],
	["Fermín Costa", "IMPUNE", "Ingeniero. Firmó que el puente aguantaba sabiendo que no. Cayeron tres coches. Va cada noche a mirarlo.", "puente"],
	["Marcelo Brun", "IMPUNE", "Entrenador. Ocho denuncias archivadas. Corre de madrugada por el mismo parque que sus alumnos.", "corredor"],
	["Ginés Lobato", "IMPUNE", "Guía de montaña. Cortó una cuerda para cobrar un seguro. Le gusta volver al sitio y mirar abajo.", "cascada"],
	["Aurelio Conde", "PERSONAL", "Abogado de Lobo. Compró a dos testigos. Su avión sale esta noche y no piensa volver.", "megafonia"],
	["Basilio Mena", "IMPUNE", "Banquero. Echó a cien familias en un mes y una no lo soportó. No conduce: pide taxis.", "taxi"],
]
const PISTAS_MODO := {
	"calle": "Rutina: pasea solo por su manzana.", "escolta": "Protección: lleva dos escoltas.", "trato": "Cita: cierra tratos en el parque, a oscuras.",
	"cebo": "Encierro: no sale del portal. Una llamada puede hacerle salir.", "sabotaje": "Coche: vuelve siempre a él. Si no arranca, se quedará mirando el motor.",
	"puerto": "Fortaleza: el puerto, con guardias y cámaras.", "paranoico": "Paranoico: se gira a menudo y ve más que nadie.",
	"apagon": "Obra iluminada: focos, cámaras y guardias. Todo cuelga de un solo cuadro eléctrico.", "disfraz": "Escoltas de uniforme: no se conocen todos entre sí. Quítale el suyo al que va solo.",
	"chofer": "Al volante: no se baja nunca. Un golpe por detrás le hará bajar a mirar.", "pareja": "Dos socios: se vigilan la espalda, pero uno sale a fumar cada poco.",
	"imitador": "De caza: sigue a una mujer. Llega a él antes de que él llegue a ella.", "senuelo": "Trampa: un agente se hace pasar por él. El falso se lleva la mano al oído.",
	"yate": "En el mar: su yate está fondeado al norte del puente. Hace falta un barco, o nadar mucho.", "laguna": "En el valle: acampa a oscuras junto al agua con un vigilante. Lejos de la ciudad, sin cámaras.",
	"aeroclub": "En la pista: prepara su avioneta en el aeroclub, con un vigilante y cámaras en los hangares. Al sur de la ciudad.",
	"azotea": "En lo alto: sube por las escaleras y no hagas ruido. Si te ve, no huye: pelea.", "playa": "En la arena: pasea junto al agua con un escolta. Al otro lado del puente, sin cámaras.",
	"puente": "En el puente: se asoma a la barandilla, en lo más alto. Hay un guardaespaldas en la cuesta.", "corredor": "En el parque: corre sin parar por los paseos. Solo se detiene a atarse los cordones.",
	"cascada": "En el Salto: sube solo a lo alto de la cascada. Sin cámaras ni guardias, pero el camino es largo.", "megafonia": "En la terminal: no sale hasta su vuelo, salvo que lo llamen. Hay una cabina fuera.",
	"taxi": "De viaje: espera un taxi en la acera. Cualquier coche que no sea de policía le sirve.",
	"huida": "Contrarreloj: va a pie hacia un coche. Si llega, tendrás que sacarla de la carretera.", "papeles": "Sin rostro: nadie sabe qué aspecto tiene. Su agenda está en un coche vigilado.",
}
const VISTA := PI / 2 + .03        ## Los policías ven algo más de 180° por delante.
const EQUIPO := [["Ropa oscura (50 €): te ven desde menos lejos", 50, "ropa"], ["Inhibidor (60 €): las cámaras alcanzan menos", 60, "inhibidor"], ["Material de limpieza (40 €): sin restos", 40, "limpieza"]]

var objetivo_npc: Npc
var nombre := ""
var modo := "calle"
var i_exp := 0
var muerto := false
var resuelto := false
var encerrado := false
var coche_objetivo: Coche
var terminado := false
var extra: Array[String] = []
var casa: Punto
var vertederos: Array[Punto] = []
var disfrazado := false
var hallado := false
var focos_obra: Array[Node] = []


func vencido(n: Npc, en_el_suelo: bool) -> void:
	if n == objetivo_npc and en_el_suelo:
		UI.aviso("Está en el suelo. Acaba antes de que se levante.")


func _ready() -> void:
	construir(true)
	coordinados = true
	segundos_despiste = 6.0 + Juego.dia * 0.5
	jugador = Jugador.crear(self, "asesino", frente_casa() + Vector3(0, 0, -3))
	poblar(16, 7)
	var c := Coche.crear(self, centro(CASA) + Vector3(6, 0, -23.0), PI / 2, 2)
	c.add_to_group("mio")
	UI.mostrar_hud(self)
	_caza.call_deferred()
	_calentar(c)


## Dibuja un par de fotogramas el suelo abierto y el maletero mientras aún está en negro: así no hay tirón luego.
func _calentar(c: Coche) -> void:
	abrir_fosa(Vector3(0, 0, -9999), 0.0, Vector2(.01, .01))
	c.abrir_maletero(.01)
	for k in 3:
		await tick
	if jugador.trabajo == null:
		cerrar_fosa()
		if is_instance_valid(c):
			c.abrir_maletero(0.0)


## Sigue vivo y en la calle.
static func disponible(i: int) -> bool:
	return i not in Juego.victimas and (EXPEDIENTES[i][0] != GranVia.GALVEZ or GranVia.trato() != "galvez")


func _caza() -> void:
	await tick
	await Transicion.bajar(self)
	if Juego.vitrina:
		await GranVia.velada(self)
		return
	if Juego.dia == 1:
		await UI.decir("Tú", "(El uniforme, en el armario. La ley ya tuvo su oportunidad con ellos.)")
	var libres: Array[int] = []
	for i in EXPEDIENTES.size():
		if disponible(i):
			libres.append(i)
	if Juego.dia > 1:
		libres.shuffle()   # cada partida ofrece un orden distinto; la primera noche siempre es sencilla
	var con := libres.filter(func(x: int) -> bool: return x in Juego.soplos)
	if not con.is_empty():   # un soplo siempre llega a servir
		libres.erase(con[0])
		libres.push_front(con[0])
	libres = libres.slice(0, 2)
	var i: int = libres[await UI.elegir("¿Quién esta noche?", libres.map(_ficha))]
	nombre = EXPEDIENTES[i][0]
	while extra.size() < EQUIPO.size():
		var ops := ["Salir a la calle"]
		var que := []
		for e in EQUIPO:
			if e[2] not in extra and e[2] not in Juego.mochila and Juego.dinero >= e[1]:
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
	for x: String in Juego.mochila:
		if x not in extra:
			extra.append(x)
	Juego.mochila.clear()
	_desplegar(i)
	Nocturnas.poner(self)
	GranVia.noche(self)


func _ficha(i: int) -> String:
	return "%s · %s\n%s\n%s" % [EXPEDIENTES[i][0], EXPEDIENTES[i][1], EXPEDIENTES[i][2], PISTAS_MODO[EXPEDIENTES[i][3]] + ("\nSOPLO: sabes por dónde se mueve. Menos vigilancia." if i in Juego.soplos else "")]


func _desplegar(i: int) -> void:
	modo = EXPEDIENTES[i][3]
	i_exp = i
	var m := manzana_a(frente_casa(), 2, 4)
	var r := acera(m)
	if modo == "trato":
		m = PARQUE[azar.randi() % 4]
		r = acera(m, 13.0)
	elif modo == "puerto":
		m = PUERTO
		r = acera(m, 16.0)
	elif modo == "yate":
		_en_el_yate()
		return
	elif modo == "azotea":
		_en_la_azotea()
		return
	elif modo == "playa":
		r = _vuelta_playa()
	elif modo == "laguna":
		r = _vuelta_laguna()
	elif modo == "aeroclub":
		r = _vuelta_hangares()
	elif modo in Cacerias.MODOS:
		r = Cacerias.ruta(self)
	elif modo == "apagon":
		m = OBRA
		r = acera(m, 9.0)
		for k in r.size():     # que ninguna esquina caiga dentro de un palé
			var q := celda_libre(r[k])
			r[k] = Vector3(q.x + .5, 0, q.y + .5) * CELDA
	objetivo_npc = Npc.crear(self, "traje", r[0], 300 + i)
	objetivo_npc.ruta = r.duplicate()
	objetivo_npc.i_ruta = 1
	objetivo_npc.vel = 1.25
	objetivo_npc.pausa_ruta = 5.0
	objetivo_npc.vigilar(8.0, 0.75, 0.75)
	_preparar_modo(m, r)
	_presentir()
	var q := Punto.crear("Atacar por la espalda", 1.9, 0.0, Color.TRANSPARENT)
	q.prioridad = 1      # junto a una puerta, antes que entrar
	q.ilegal = true
	q.condicion = _por_la_espalda
	objetivo_npc.add_child(q)
	q.usado.connect(_matar.bind(q))
	# policía: más agentes, con mejor vista, cada noche
	if modo == "laguna":
		_acampada()
		fijar_objetivo("Ve al valle y busca a %s junto a la laguna" % nombre, objetivo_npc)
		UI.aviso("Toma la carretera del oeste y cruza el puente de madera.")
		_rondas_ciudad()
		return
	if modo == "playa":
		_escolta(r[0] + Vector3(-6, 0, 0), [r[0] + Vector3(-6, 0, 0), r[2] + Vector3(-6, 0, 0)] as Array[Vector3], 554).pausa_ruta = 5.0
		fijar_objetivo("Cruza el puente y busca a %s en la playa" % nombre, objetivo_npc)
		UI.aviso("Todo recto por el puente: la playa está al final de Puerto Claro.")
		_rondas_ciudad()
		return
	if modo in Cacerias.MODOS:
		_rondas_ciudad()
		Cacerias.preparar(self, r)
		return
	if modo == "aeroclub":
		_guardar_hangares()
		fijar_objetivo("Ve al aeroclub y busca a %s" % nombre, objetivo_npc)
		UI.aviso("El aeropuerto está al sur. Entra por la calle de la terminal y rodea la torre.")
		_rondas_ciudad()
		return
	var total := 4 + Juego.dia * 2 - (2 if i in Juego.soplos else 0)
	var patron := _repetido()
	for k in total:
		var b := m if k < 1 + Juego.dia / 3 else ajustar(m + Vector2i(azar.randi_range(-2, 2), azar.randi_range(-2, 2)), m.x >= COSTERA.position.x)
		var n := patrulla(b, k * 3 + 2)
		n.vigilar((15.0 + Juego.dia) * (0.78 if "ropa" in extra else 1.0), VISTA, 0.75 + Juego.dia * 0.1)
		n.vel_carrera = 4.9 + Juego.dia * 0.15
	_cabinas(m)
	for k in 4 + Juego.dia * 2:
		var b := m if k < 2 else ajustar(m + Vector2i(azar.randi_range(-1, 1), azar.randi_range(-1, 1)), m.x >= COSTERA.position.x)
		var lado := (k * 3 + azar.randi() % 2) % 4
		CamaraSeg.crear(self, centro(b) + Vector3(16.6, 0, -17.3).rotated(Vector3.UP, lado * PI / 2), lado * PI / 2 - PI / 4, (10.0 + Juego.dia * .5) * (0.55 if "inhibidor" in extra else 1.0))
	if objetivo == null:
		fijar_objetivo("Sigue a %s sin que te vean" % nombre, objetivo_npc)
	UI.aviso("Lo encontrarás en " + barrio(objetivo_npc.global_position) + "." + patron)


## Unas pocas patrullas repartidas: el objetivo no está en la ciudad.
func _rondas_ciudad() -> void:
	for k in 3 + Juego.dia:
		var n := patrulla(ajustar(manzana(jugador.global_position) + Vector2i(azar.randi_range(-3, 3), azar.randi_range(-3, 3)), false), k * 3 + 2)
		n.vigilar((15.0 + Juego.dia) * (0.78 if "ropa" in extra else 1.0), VISTA, 0.75 + Juego.dia * 0.1)
		n.vel_carrera = 4.9 + Juego.dia * 0.15


func _vuelta_laguna() -> Array[Vector3]:
	var r: Array[Vector3] = []
	for p: Vector2 in [Vector2(-362, 176), Vector2(-356, 196), Vector2(-364, 216), Vector2(-357, 196)]:
		var c := celda_libre(Vector3(p.x, 0, p.y))
		var q := Vector3(c.x + .5, 0, c.y + .5) * CELDA
		q.y = suelo(q)
		r.append(q)
	return r


func _vuelta_playa() -> Array[Vector3]:
	var r: Array[Vector3] = []
	for z: float in [-60.0, -20.0, 30.0, 70.0]:
		var c := celda_libre(Vector3(783, 0, z))
		r.append(Vector3(c.x + .5, 0, c.y + .5) * CELDA)
	return r


## Está arriba desde el principio; se le puede atacar como a cualquiera o empujarlo cuando se asoma.
func _en_la_azotea() -> void:
	var d := {}
	var mejor := INF
	for x: Dictionary in puertas:
		var l: float = x.portal.distance_to(frente_casa()) if x.has("portal") else INF
		if x.tipo in ["edificio_c", "edificio_d"] and l > 90.0 and l < mejor and x.portal.x < MEDIO:
			mejor = l
			d = x
	var base := Transform3D(Basis(Vector3.UP, d.giro), Vector3(d.q.x, Interior.cubierta(d), d.q.z))
	var r: Array[Vector3] = []
	for p: Vector3 in [Vector3(6.3, 0, -2), Vector3(6.3, 0, 4.5), Vector3(0, 0, 6.3), Vector3(6.3, 0, 4.5)]:
		r.append(base * p)
	objetivo_npc = Npc.crear(self, "traje", r[0], 319)
	objetivo_npc.fijo = true
	objetivo_npc.base = base
	objetivo_npc.recinto = Rect2(-6.6, -6.6, 13.2, 13.2)      # por dentro del pretil
	objetivo_npc.set_meta("rival", true)
	objetivo_npc.ruta = r
	objetivo_npc.i_ruta = 1
	objetivo_npc.vel = .9
	objetivo_npc.pausa_ruta = 7.0
	objetivo_npc.vigilar(7.0, .75, .8)
	_presentir()
	var q := Punto.crear("Atacar por la espalda", 1.9, 0.0, Color.TRANSPARENT)
	q.prioridad = 1      # junto a una puerta, antes que entrar
	q.ilegal = true
	q.condicion = _por_la_espalda
	objetivo_npc.add_child(q)
	q.usado.connect(_matar.bind(q))
	var e := Punto.crear("Empujarlo al vacío", 1.8, 0.0, Color.TRANSPARENT)
	e.ilegal = true
	e.prioridad = 3
	e.condicion = func() -> bool:
		var l := base.affine_inverse() * objetivo_npc.global_position
		return _por_la_espalda() and dentro != null and maxf(absf(l.x), absf(l.z)) > 6.0
	objetivo_npc.add_child(e)
	e.usado.connect(func() -> void:
		var l := base.affine_inverse() * objetivo_npc.global_position
		_empujar(q, e, base.basis * (Vector3(signf(l.x), 0, 0) if absf(l.x) > absf(l.z) else Vector3(0, 0, signf(l.z)))))
	_rondas_ciudad()
	for k in 2:
		patrulla(manzana(d.portal), k * 3 + 2).vigilar((15.0 + Juego.dia) * (0.78 if "ropa" in extra else 1.0), VISTA, .75 + Juego.dia * .1)
	fijar_objetivo("Entra en el edificio y sube a la azotea", d.portal)
	UI.aviso("%s está arriba del todo, en %s." % [nombre, barrio(d.portal)])


## Cae a la calle: no hay cuerpo que esconder, pero todo el barrio se entera.
func _empujar(q: Punto, e: Punto, hacia: Vector3) -> void:
	q.queue_free()
	e.queue_free()
	muerto = true
	resuelto = true
	var n := objetivo_npc
	n.morir()
	n.remove_from_group("cadaveres")      # parece un accidente: nadie lo «encuentra»
	Juego.victimas.append(i_exp)
	if i_exp == GranVia.i_galvez():      # lo que le iban a contar de él ya no viene a cuento
		get_tree().call_group("historias", "remove_from_group", "historias")
	Juego.ultimo_barrio = barrio(jugador.global_position)
	Cronica.anotar("caida", Juego.ultimo_barrio, {"q": nombre})
	Sonido.tocar("golpe")
	var de := n.global_position
	var h := de.y
	var abajo := func() -> void:
		if suelo(n.global_position) < -.5:      # al agua: no se le vuelve a ver
			Sonido.tocar("chapuzon", -4.0)
			n.visible = false
			return
		Sonido.tocar("choque", -12.0, .7)
		Desplome.polvo(self, n.global_position)
		suceso("ataque", n.global_position, 20.0, true)
	n.figura.levantar()
	n.figura.animar(0.0, 0.0)
	var risco := modo == "cascada"      # un cortado no es una fachada: hay que salvar la ladera
	var d := n.figura.desplomar(n, self, hacia * (5.6 if risco else 3.2) + Vector3.UP * 3.0, 1.0)
	if d:
		d.volcar(hacia, 1.9)
		d.fijo_y = NAN
		d.aletea = true
		d.lejos = 7.0 if risco else 3.5
		d.al_dar = abajo
	else:
		var t := n.create_tween()
		t.tween_property(n, "global_position", de + hacia * 1.6 + Vector3(0, .5, 0), .35)
		t.tween_property(n, "global_position", Vector3(de.x + hacia.x * 4.0, .1, de.z + hacia.z * 4.0), sqrt(2.0 * h / 9.8)).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		t.tween_callback(abajo)
	casa = poner_punto(Punto.crear("Volver a casa", 3.0), frente_casa())
	casa.en_coche = true
	casa.condicion = func() -> bool: return not perseguido()
	casa.usado.connect(_fin)
	fijar_objetivo("Vuelve a casa antes de que alguien se asome", casa)
	if azar.randf() < .35:
		Juego.agregar_pista("testigos")
		UI.aviso("Parece un accidente. Pero alguien ha oído dos voces.", true)
	else:
		UI.aviso("Parece un accidente.")
	_sala_de_pruebas()


## De su avioneta al hangar y vuelta, con una pausa larga en cada sitio.
func _vuelta_hangares() -> Array[Vector3]:
	var r: Array[Vector3] = []
	for p: Vector3 in [Aeropuerto.PLAZAS[2] + Vector3(6, 0, 2), Aeropuerto.HANGARES[2] + Vector3(-6, 0, 13), Aeropuerto.HANGARES[1] + Vector3(6, 0, 2), Aeropuerto.HANGARES[2] + Vector3(-6, 0, 13)]:
		var c := celda_libre(p)
		r.append(Vector3(c.x + .5, 0, c.y + .5) * CELDA)
	return r


func _guardar_hangares() -> void:
	var a := Aeropuerto.HANGARES[0] + Vector3(0, 0, 14)
	var b := Aeropuerto.HANGARES[2] + Vector3(12, 0, 14)
	_escolta(a, [a, b] as Array[Vector3], 553).pausa_ruta = 6.0
	for k in 2:
		CamaraSeg.crear(self, Aeropuerto.HANGARES[k * 2] + Vector3(-9 if k == 0 else 9, 0, 11.5), PI * (.75 if k else 1.25), (11.0 + Juego.dia * .5) * (.55 if "inhibidor" in extra else 1.0))


func _acampada() -> void:
	var c := Vector3(-353, 0, 186)
	c.y = suelo(c)
	var fuego := OmniLight3D.new()
	fuego.light_color = Color(1, .5, .18)
	fuego.light_energy = 5.0
	fuego.omni_range = 11.0
	fuego.position = c + Vector3(0, .8, 0)
	add_child(fuego)
	var brasas := MeshInstance3D.new()
	var e := SphereMesh.new()
	e.radius = .35
	e.height = .3
	e.material = Recursos.brillo(Color(1, .42, .1), 3.0)
	brasas.mesh = e
	brasas.position = c + Vector3(0, .08, 0)
	add_child(brasas)
	var a := celda_libre(c + Vector3(5, 0, -8))
	var b := celda_libre(c + Vector3(6, 0, 10))
	var pa := Vector3(a.x + .5, 0, a.y + .5) * CELDA
	var pb := Vector3(b.x + .5, 0, b.y + .5) * CELDA
	_escolta(pa, [pa, pb] as Array[Vector3], 551).pausa_ruta = 5.0


## Duerme a bordo, fondeado. Se sube por la plataforma de popa.
func _en_el_yate() -> void:
	var b := Barco.botar(self, "yate", Vector3(362, 0, -118), PI / 2, Color(.1, .1, .12))
	b.set_meta("cerrado", true)
	b.set_physics_process(false)
	for r: Array in [[Vector3(-2.15, 1.8, 5.4), Vector3(.2, 1.6, 3.8)], [Vector3(2.15, 1.8, 5.4), Vector3(.2, 1.6, 3.8)], [Vector3(0, 1.8, 3.65), Vector3(4.4, 1.6, .2)], [Vector3(0, 1.8, 7.2), Vector3(4.4, 1.6, .2)], [Vector3(0, 1.3, 5.9), Vector3(1.2, .6, .5)]]:
		var f := CollisionShape3D.new()      # borda, camarote, asiento y mesa
		var s := BoxShape3D.new()
		s.size = r[1]
		f.shape = s
		f.transform = b.global_transform * Transform3D(Basis(), r[0])
		mobiliario.add_child(f)
	objetivo_npc = Npc.crear(self, "traje", b.global_transform * Vector3(.9, 1.0, 4.6), 318)
	objetivo_npc.fijo = true
	objetivo_npc.quieto = true
	objetivo_npc.rotation.y = b.rotation.y
	objetivo_npc.vigilar(6.0, .7, .8)
	var g := Npc.crear(self, "traje", b.global_transform * Vector3(-1.2, 1.0, 5.4), 552)
	g.fijo = true
	g.base = b.global_transform
	g.recinto = Rect2(-1.8, 4.0, 3.6, 2.9)
	g.vigilar(20.0, .5, .7)
	g.rotation.y = b.rotation.y + PI
	_barrer(g, b.rotation.y + PI)
	var sube := Punto.crear("Subir a bordo", 4.2, 0.0, Color(.5, .8, 1))
	sube.position = b.global_transform * Vector3(0, 0, 9.6)
	sube.en_coche = true
	sube.prioridad = 3
	sube.condicion = func() -> bool: return is_nan(jugador.piso) and jugador.carga == null and not jugador.coche is Aeronave
	add_child(sube)
	sube.usado.connect(func() -> void:
		if jugador.coche:
			jugador.coche.rapidez = 0.0
			jugador.abandonar()
		jugador.add_collision_exception_with(b)      # el casco es una caja maciza: se anda sobre él, no dentro
		jugador.trasladar(b.global_transform * Vector3(1.3, 0, 6.5), 1.0, b.rotation.y)
		UI.aviso("A bordo. El vigilante mira al mar por turnos: pasa por detrás."))
	var baja := Punto.crear("Saltar al agua", 1.5, 0.0, Color.TRANSPARENT)
	baja.position = b.global_transform * Vector3(0, 1.0, 7.5)
	baja.prioridad = -1
	baja.condicion = func() -> bool: return not is_nan(jugador.piso) and jugador.carga == null
	add_child(baja)
	baja.usado.connect(func() -> void:
		jugador.remove_collision_exception_with(b)
		jugador.trasladar(b.global_transform * Vector3(0, -2, 10.6)))
	var borda := Punto.crear("Echarlo por la borda, con lastre", 1.9, 4.0, Color.TRANSPARENT)
	borda.position = b.global_transform * Vector3(0, 1.0, 7.3)
	borda.prioridad = 4
	borda.ilegal = true
	borda.condicion = func() -> bool: return jugador.carga != null and not resuelto
	borda.usado.connect(func() -> void: _verter("puerto"))
	add_child(borda)
	_presentir()
	var q := Punto.crear("Atacar por la espalda", 1.9, 0.0, Color.TRANSPARENT)
	q.prioridad = 1      # junto a una puerta, antes que entrar
	q.ilegal = true
	q.condicion = _por_la_espalda
	objetivo_npc.add_child(q)
	q.usado.connect(_matar.bind(q))
	_rondas_ciudad()
	if "lancha" not in Juego.barcos:
		UI.aviso("Hay una lancha amarrada en el pantalán, junto al puente.")
	fijar_objetivo("Llega al yate de %s por el agua" % nombre, b)


## Gira la vista de un lado a otro de la cubierta.
func _barrer(g: Npc, centro_g: float) -> void:
	var t := 0.0
	while is_instance_valid(g) and not g.muerto and g.ko <= 0.0:
		await tick
		if Juego.bloqueado or g.alerta > .05 or g.persigue:
			continue
		t += get_physics_process_delta_time()
		g.rotation.y = centro_g + sin(t * .45) * 1.5


var _mapa_hasta := 0.0


## Durante un rato el mapa enseña media ciudad y quién la vigila.
func mapa_abierto(seg: float) -> void:
	UI.minimapa.alcance = 190.0
	await get_tree().create_timer(seg, false).timeout
	if is_inside_tree() and dentro == null:
		UI.minimapa.alcance = UI.minimapa.ALCANCE


func agresion(n: Npc) -> void:
	super(n)
	dar_alarma(n.global_position, 22.0, 2)


## La policía aprende: si repites sitio para los cuerpos, allí te espera gente.
func _repetido() -> String:
	var k := Juego.costumbre()
	if k not in ["puerto", "pinar", "obra"]:
		return ""
	var c := centro({"puerto": PUERTO, "pinar": BOSQUE, "obra": OBRA}[k])
	for i in 2:
		var g := Npc.crear(self, "policia", c + Vector3(-9 + i * 18, 0, -19.5), 640 + i * 2)
		g.ruta = [g.position, c + Vector3(9 - i * 18, 0, 19.5)] as Array[Vector3]
		g.pausa_ruta = 4.0
		g.vigilar(15.0 + Juego.dia * .5, VISTA, 1.0)
	return " Han visto el patrón: esta noche vigilan %s. Cambia de sitio." % {"puerto": "el puerto", "pinar": "el pinar", "obra": "la obra"}[k]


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
		"apagon":
			_obra_iluminada(c)
		"disfraz":
			_uniformes(c, r)
		"chofer":
			_al_volante(m)
		"pareja":
			_socios(r)
		"imitador":
			_tras_ella(r)
		"senuelo":
			_doble(m, r, i_exp)
		"huida":
			_se_escapa(m)
		"papeles":
			_agenda(c)
		"sabotaje":
			for o: Coche in get_tree().get_nodes_in_group("coches"):
				if o.ruta.is_empty() and o.conductor == null and not o.is_in_group("mio") and o.global_position.distance_to(c + Vector3(23, 0, 3)) < 6.0:
					o.queue_free()
			var car := Coche.crear(self, c + Vector3(23, 0, 3), 0, 3)
			var q := Punto.crear("Sabotear su coche", 3.4, 5.0, Color(1, .3, .2)).hacer("llave", _costado.bind(car, -1.4))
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


## Focos y cámaras que se apagan de golpe con el cuadro eléctrico; los guardias van a ver qué pasa.
func _obra_iluminada(c: Vector3) -> void:
	for k in 4:
		var g := k * PI / 2
		var p := c + Vector3(12.5, 0, -12.5).rotated(Vector3.UP, g)
		focos_obra.append(CamaraSeg.crear(self, p, g - PI / 4 + PI, 13.0 * (.6 if "inhibidor" in extra else 1.0)))
		var l := SpotLight3D.new()
		l.position = p + Vector3(0, 6.5, 0)
		l.spot_range = 24.0
		l.spot_angle = 42.0
		l.light_energy = 16.0
		l.light_color = Color(.92, .96, 1)
		add_child(l)
		l.look_at(c)
		focos_obra.append(l)
	for k in 3:
		var z := -10.0 + k * 10.0
		_escolta(c + Vector3(-13, 0, z), [c + Vector3(-13, 0, z), c + Vector3(13, 0, z)] as Array[Vector3], 520 + k).pausa_ruta = 2.0 + k
	var caja_luz := c + Vector3(-18.6, 0, 15)
	cuadro(caja_luz, Vector3(-1, 0, 0), true)
	var q := poner_punto(Punto.crear("Cortar la luz", 2.4, 4.5, Color(1, .8, .2)).en_pared("cables", caja_luz, Vector3(-1, 0, 0)), caja_luz)
	q.ilegal = true
	fijar_objetivo("Corta la luz de la obra", q)
	q.usado.connect(func() -> void:
		q.queue_free()
		Sonido.tocar("cortocircuito", -2.0)
		for x in focos_obra:
			x.queue_free()
		focos_obra.clear()
		for n: Npc in get_tree().get_nodes_in_group("vigilantes"):
			if n == objetivo_npc:
				n.alcance = 4.0
			elif n.global_position.distance_to(c) < 34.0:
				n.alcance *= .55
				n.investigar(caja_luz)
				n.t_investiga = -20.0
		UI.aviso("A oscuras. Los guardias van al cuadro: rodea y entra por el otro lado.")
		if not muerto:
			fijar_objetivo("Busca a %s en la oscuridad" % nombre, objetivo_npc))


## Con el uniforme puesto nadie sospecha mientras camines y no hagas nada raro.
func _uniformes(c: Vector3, r: Array[Vector3]) -> void:
	for k in 4:
		var g := _escolta(r[k].lerp(r[(k + 1) % 4], .3), r, 530 + k)
		g.i_ruta = (k + 1) % 4
		g.figura.vestir("policia", k * 3)
		g.policial = true
		g.angulo = VISTA
		g.vel = 1.3
	var solo := Npc.crear(self, "policia", c + Vector3(-1, 0, 6), 541)
	solo.ruta = [c + Vector3(-1, 0, 6), c + Vector3(-1, 0, 10)] as Array[Vector3]
	solo.pausa_ruta = 7.0
	solo.vigilar(11.0, VISTA, .9)
	solo.vel = 1.0
	var q := Punto.crear("Dejarlo inconsciente", 1.9, 0.0, Color.TRANSPARENT)
	q.ilegal = true
	solo.add_child(q)
	q.condicion = func() -> bool: return solo.frente().dot((jugador.global_position - solo.global_position).normalized()) < .25
	fijar_objetivo("Quítale el uniforme al que está solo en el callejón", solo)
	q.usado.connect(func() -> void:
		q.queue_free()
		Juego.bloqueado = true
		await UI.fundir(1.0, .2)
		Sonido.tocar("golpe", -4.0)
		solo.dejar_de_vigilar()
		solo.quieto = true
		solo.visible = false
		solo.global_position = Vector3(0, -40, 0)
		jugador.figura.vestir("heroe")
		disfrazado = true
		Juego.bloqueado = false
		UI.fundir(0.0, .4)
		UI.aviso("Uniforme puesto. Camina: si corres o trotas, sabrán que no eres de los suyos.")
		if not muerto:
			fijar_objetivo("Acércate a %s como uno más" % nombre, objetivo_npc))


## Va en coche y solo se baja si le dan un golpe (o si algo le corta el paso demasiado tiempo).
func _al_volante(m: Vector2i) -> void:
	encerrado = true
	objetivo_npc.ruta.clear()
	objetivo_npc.quieto = true
	objetivo_npc.visible = false
	objetivo_npc.vigila = false
	objetivo_npc.alerta = 0.0
	objetivo_npc.investiga = Vector3.INF
	objetivo_npc.puntos_busca.clear()
	var r := calzada(m)
	for o: Coche in trafico:
		if o.global_position.distance_to(r[0]) < 12.0:
			_recolocar_coche(o, 30.0)
	var car := Coche.crear(self, r[0], 0, 0)
	car.ruta = r
	car.i_ruta = 1
	car.crucero = 6.5
	coche_objetivo = car
	objetivo_npc.global_position = Vector3(r[0].x, -30, r[0].z)
	fijar_objetivo("Embiste el coche de %s por detrás" % nombre, car)
	var parado := 0.0
	while is_instance_valid(car) and not terminado:
		await tick
		if Juego.bloqueado:
			continue
		var golpe := false
		if jugador.coche and jugador.coche.global_position.distance_to(car.global_position) < 5.4:
			golpe = absf(jugador.coche.rapidez - car.rapidez) > 2.5 or jugador.coche.get_slide_collision_count() > 0
		parado = parado + get_process_delta_time() if absf(car.rapidez) < .5 and jugador.global_position.distance_to(car.global_position) < 11.0 else 0.0
		if golpe or parado > 7.0:
			break
	if not is_instance_valid(car) or terminado:
		return
	car.ruta.clear()
	car.rapidez = 0.0
	Sonido.tocar("golpe", -2.0)
	Sonido.tocar("claxon", -4.0)
	while is_instance_valid(car) and car.empuje.length() > .4:
		await tick
	if not is_instance_valid(car) or terminado:
		return
	var p := car.global_transform * Vector3(-1.9, 0, 1.4)
	objetivo_npc.global_position = Vector3(p.x, 0, p.z)
	objetivo_npc.reset_physics_interpolation()
	objetivo_npc.visible = true
	objetivo_npc.vigila = true
	objetivo_npc.alcance = 4.0
	objetivo_npc.quieto = true
	objetivo_npc.mirar_a(car.global_transform * Vector3(0, 0, 2.6), 1.0)
	encerrado = false
	suceso("choque", p, 30.0)
	UI.aviso("Se ha bajado a mirar el golpe. Sal del coche y acércate por detrás.")
	fijar_objetivo("Ahora: %s está fuera del coche" % nombre, objetivo_npc)


## El imitador acecha a una mujer: hay que alcanzarlo antes de que la alcance.
func _tras_ella(r: Array[Vector3]) -> void:
	var ella := Npc.crear(self, "civil", r[1], 1)
	ella.ruta = r.duplicate()
	ella.i_ruta = 2
	ella.vel = 1.25
	objetivo_npc.ruta.clear()
	objetivo_npc.seguir_a = ella
	objetivo_npc.seguir_vel = 1.5
	objetivo_npc.seguir_dist = .9
	objetivo_npc.alcance = 6.0
	fijar_objetivo("Detén a %s antes de que la alcance" % nombre, objetivo_npc)
	var sigue := true
	while sigue and not terminado:
		await tick
		if not is_instance_valid(ella) or not is_instance_valid(objetivo_npc):
			return
		if muerto:
			Juego.fiarse(barrio(ella.global_position), 2)
			ella.huye = true
			UI.aviso("Ella corre sin mirar atrás. No te ha visto la cara. Está viva.")
			return
		sigue = not objetivo_npc.huye and ella.global_position.distance_to(objetivo_npc.global_position) > 1.7
	if terminado:
		return
	if objetivo_npc.huye:      # te ha visto a ti: ella sigue su camino
		objetivo_npc.seguir_a = null
		fijar_objetivo("Alcanza a %s" % nombre, objetivo_npc)
		return
	ella.gritar("susto", true)
	ella.huye = true
	objetivo_npc.seguir_a = null
	objetivo_npc.ruta = r.duplicate()
	objetivo_npc.vel = 1.9
	fijar_objetivo("Alcanza a %s" % nombre, objetivo_npc)
	dar_alarma(ella.global_position, 80.0, 5)
	UI.aviso("Ella ha gritado y se ha soltado. La policía viene hacia aquí.", true)


## Dos hombres iguales. Uno es policía.
func _doble(m: Vector2i, r: Array[Vector3], i: int) -> void:
	var d := Npc.crear(self, "traje", r[2], 300 + i)
	d.ruta = r.duplicate()
	d.i_ruta = 3
	d.vel = objetivo_npc.vel
	d.pausa_ruta = objetivo_npc.pausa_ruta
	d.policial = true
	d.vigilar(8.0, .75, .75)
	var q := Punto.crear("Atacar por la espalda", 1.9, 0.0, Color.TRANSPARENT)
	q.prioridad = 1      # junto a una puerta, antes que entrar
	q.ilegal = true
	d.add_child(q)
	q.condicion = func() -> bool: return not muerto and d.frente().dot((jugador.global_position - d.global_position).normalized()) < .25
	q.usado.connect(func() -> void:
		q.queue_free()
		UI.aviso("¡Era el señuelo! Toda la calle era una trampa.", true)
		dar_alarma(d.global_position, 120.0, 8)
		fijar_objetivo("El otro era %s" % nombre, objetivo_npc)
		alertado(d))
	fijar_objetivo("Hay dos iguales: descubre cuál es %s" % nombre, objetivo_npc if UI.automatico else centro(m))
	var t := 6.0
	while is_instance_valid(d) and not muerto and not terminado:
		await tick
		if Juego.bloqueado or not is_instance_valid(d):
			continue
		t -= get_process_delta_time()
		if t <= 0.0:
			d.figura.telefono = not d.figura.telefono
			t = 2.6 if d.figura.telefono else azar.randf_range(5.0, 9.0)


## Camina deprisa hacia un coche lejano. Si llega, la caza sigue sobre ruedas.
func _se_escapa(m: Vector2i) -> void:
	var b := manzana_a(centro(m), 2, 3)
	var meta := acera(b)[azar.randi() % 4]
	objetivo_npc.ruta = [meta] as Array[Vector3]
	objetivo_npc.i_ruta = 0
	objetivo_npc.vel = 1.9
	objetivo_npc.pausa_ruta = 99.0
	fijar_objetivo("Alcanza a %s antes de que llegue a su coche" % nombre, objetivo_npc)
	while is_instance_valid(objetivo_npc) and not muerto and not terminado and not objetivo_npc.huye:
		await tick
		if not is_instance_valid(objetivo_npc) or muerto:
			return
		var falta := objetivo_npc.global_position.distance_to(meta)
		if objetivo == objetivo_npc:
			UI.objetivo("Alcanza a %s: le quedan %d m hasta su coche" % [nombre, int(falta)])
		if falta < 2.5:
			UI.aviso("Ha llegado al coche. Busca otro y sácala de la carretera.", true)
			_al_volante(b)
			return


## Sin la agenda no se sabe quién es: no hay marca ni se le puede atacar.
func _agenda(c: Vector3) -> void:
	encerrado = true
	for o: Coche in get_tree().get_nodes_in_group("coches"):
		if o.ruta.is_empty() and o.conductor == null and not o.is_in_group("mio") and o.global_position.distance_to(c + Vector3(-23, 0, 4)) < 7.0:
			o.queue_free()
	var car := Coche.crear(self, c + Vector3(-23, 0, 4), PI, 0)
	_escolta(c + Vector3(-19.6, 0, -6), [c + Vector3(-19.6, 0, -6), c + Vector3(-19.6, 0, 14)] as Array[Vector3], 560).pausa_ruta = 4.5
	var q := Punto.crear("Forzar la puerta y la guantera", 3.2, 4.5, Color(1, .3, .2)).hacer("palanca", _costado.bind(car, .15))
	q.ilegal = true
	car.add_child(q)
	fijar_objetivo("Roba la agenda del coche vigilado", car)
	q.usado.connect(func() -> void:
		q.queue_free()
		encerrado = false
		if muerto:
			return
		UI.decir("Tú", "(Aquí está todo. Mi hermana ocupa media línea: «Asunto resuelto». Y su foto. Ya sé qué cara tienes.)")
		fijar_objetivo("Ya sabes quién es: ve a por %s" % nombre, objetivo_npc))


## El socio camina a su lado mirando atrás; cada poco se aparta a fumar.
func _socios(r: Array[Vector3]) -> void:
	var s := _escolta(r[0] + Vector3(1.0, 0, .8), [] as Array[Vector3], 550)
	s.alcance = 10.0
	s.seguir_a = objetivo_npc
	s.seguir_guarda = true
	s.seguir_vel = 2.4
	s.seguir_dist = .7
	objetivo_npc.pausa_ruta = 3.0
	var t := 14.0
	var fuma := false
	while is_instance_valid(s) and is_instance_valid(objetivo_npc) and not muerto and not objetivo_npc.huye and not terminado:
		await tick
		if Juego.bloqueado or s.persigue or not is_instance_valid(objetivo_npc):
			continue
		var dt := get_process_delta_time()
		t -= dt
		if t <= 0.0:
			fuma = not fuma
			t = 15.0 if fuma else 13.0
			if fuma:
				s.investigar(r[(objetivo_npc.i_ruta + 2) % 4])
				s.t_investiga = -8.0
				UI.aviso("El socio se aparta a fumar. Tienes unos segundos.")
		s.seguir_a = null if fuma else objetivo_npc
	if is_instance_valid(s):
		s.seguir_a = null


## Quien oye pasos detrás demasiado rato se da la vuelta. Caminando no te oye.
func _presentir() -> void:
	var t := 0.0
	while is_instance_valid(objetivo_npc) and not muerto and not terminado:
		await tick
		if Juego.bloqueado or not is_instance_valid(objetivo_npc) or objetivo_npc.huye or objetivo_npc.quieto:
			continue
		var d := objetivo_npc.global_position.distance_to(jugador.global_position)
		var oye := jugador.ruido * 2.2 * clima.oido()
		t = maxf(0.0, t + get_process_delta_time() * (1.0 if jugador.coche == null and d < oye else -.6))
		if t > 3.5:
			t = 1.0
			objetivo_npc.mirar_a(jugador.global_position, 1.0)
			objetivo_npc.espera = 1.8
			objetivo_npc.vel = minf(objetivo_npc.vel + .15, 1.9)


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
	var q := poner_punto(Punto.crear(texto, 2.4, 3.0, Color(.4, .8, 1)).hacer("llamar"), p)
	return q


## Cabinas para dar un falso aviso y despejar la zona de policías.
func _cabinas(m: Vector2i) -> void:
	var usadas: Array[Vector2i] = []
	for d: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]:
		var b := ajustar(m + d, m.x >= COSTERA.position.x)
		if b in usadas or b in PARQUE or b in [PUERTO, BOSQUE, OBRA, CASA]:
			continue
		usadas.append(b)
		var q := _cabina(centro(b) + Vector3(20, 0, -9), "Dar un aviso falso")
		q.usado.connect(func() -> void:
			var lejos := centro(manzana_a(q.global_position, 1, 2)) + Vector3(0, 0, -19)
			var idos := 0
			for n: Npc in get_tree().get_nodes_in_group("vigilantes"):
				if n != objetivo_npc and n.global_position.distance_to(q.global_position) < 80.0 and not n.persigue:
					n.puntos_busca.clear()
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
	var muro_z := centro(COMISARIA).z + 9.0
	caja(Vector3(p.x, 1.12, muro_z + .03), Vector3(1.0, 2.1, .06), Recursos.color(Color(.17, .19, .2), .45))
	var q := poner_punto(Punto.crear("Forzar la sala de pruebas", 2.4, 6.0, Color(1, .3, .2)).en_pared("palanca", Vector3(p.x + .42, 0, muro_z + .06), Vector3(0, 0, 1)), p)
	q.ilegal = true
	for k in 2:
		var g := Npc.crear(self, "policia", p + Vector3(-9 + k * 20, 0, 4), 601 + k)
		g.ruta = [g.position, p + Vector3(9 - k * 14, 0, 4)] as Array[Vector3]
		g.pausa_ruta = 2.5 + k
		g.vigilar(15.0, VISTA, 1.0)
	UI.aviso("Opcional: la sala de pruebas de la comisaría está casi vacía a estas horas.")
	q.usado.connect(func() -> void:
		var cat := Juego.rebajar_pruebas(15)
		q.queue_free()
		Sonido.tocar("exito")
		UI.aviso("Has hecho desaparecer pruebas: " + Juego.CATEGORIAS[cat]))


func _por_la_espalda() -> bool:
	if not muerto and objetivo_npc.ko > 0.0:      # en el suelo no hay espalda que buscar
		return jugador.carga == null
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
	Cronica.anotar("desaparicion", Juego.ultimo_barrio, {"q": nombre, "p": false})      # si el cuerpo aparece, será un crimen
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
	if suceso("ataque", jugador.global_position, 14.0 * clima.vision(), true) > 0:
		UI.aviso("¡Te han visto! Huyen para llamar a la policía. Haz que cuelguen.", true)
	else:
		UI.aviso("Nadie ha visto nada.")
	var c := Punto.crear("Cargar el cuerpo", 2.2, 2.8, Color.TRANSPARENT)
	c.prioridad = 1      # junto a una puerta, antes que entrar
	c.hacer("cargar", _junto_al_cuerpo)
	c.ilegal = true
	objetivo_npc.add_child(c)
	c.condicion = func() -> bool: return jugador.carga == null and objetivo_npc.get_parent() == self
	c.usado.connect(func() -> void:
		jugador.coger(objetivo_npc)
		_ir_a_verter())
	fijar_objetivo("Recoge el cuerpo (o huye a casa y déjalo)", objetivo_npc)
	casa = poner_punto(Punto.crear("Volver a casa", 3.0), frente_casa())
	casa.en_coche = true
	casa.condicion = func() -> bool: return not perseguido() and jugador.carga == null
	casa.usado.connect(_fin)


func _ir_a_verter() -> void:
	for s in ([] if not vertederos.is_empty() else [[Vector3(MUELLE - .72, 0, centro(PUERTO).z + 2.75), Vector3(-1, 0, 0), "Hundirlo en el puerto", "puerto", "lastre", 8.0], [centro(BOSQUE) + Vector3(0, 0, 1), Vector3(0, 0, 1), "Enterrarlo en el pinar", "pinar", "enterrar", 15.4], [centro(OBRA) + Vector3(0, 0, 1), Vector3(0, 0, 1), "Taparlo con hormigón", "obra", "hormigon", 9.8]] + ([[Vector3(776, .35, 92), Vector3(0, 0, 1), "Enterrarlo en la arena", "playa", "enterrar", 15.4]] if modo == "playa" else [])):
		var q := poner_punto(Punto.crear(s[2], 3.2, s[5]).hacer(s[4], func() -> Array: return [s[0], s[1], true]), s[0])
		q.ilegal = true
		q.prioridad = 2
		q.condicion = _tiene_cuerpo.bind(q)
		q.usado.connect(_verter.bind(s[3]))
		vertederos.append(q)
	var cerca := vertederos[0]
	for q in vertederos:
		if q.global_position.distance_to(jugador.global_position) < cerca.global_position.distance_to(jugador.global_position):
			cerca = q
	fijar_objetivo("Entiérralo en la arena o llévatelo en un maletero" if modo == "playa" else "Mételo en un maletero y llévalo al pinar, a la obra o al puerto", cerca)


func cuerpo_soltado() -> void:
	fijar_objetivo("Recoge el cuerpo (o huye a casa y déjalo)", objetivo_npc)


func _tiene_cuerpo(q: Punto) -> bool:
	if resuelto:
		return false
	if jugador.carga:
		return true
	var n: Npc = q.get_meta("cuerpo", null)     # quedó a medias aquí mismo
	return n != null and is_instance_valid(n) and n.get_parent() == self and n.global_position.distance_to(q.global_position) < 4.0


## Lado del coche más cercano, a la altura [param z] de su largo.
func _costado(car: Coche, z: float) -> Array:
	var l := signf(car.to_local(jugador.global_position).x)
	if l == 0.0:
		l = 1.0
	return [car.global_transform * Vector3(.92 * l, 0, z), car.global_basis.x * l]


func _junto_al_cuerpo() -> Array:
	var f := objetivo_npc.figura.global_transform
	var cadera := f * Vector3(0, .93, 0)
	var eje := f.basis.y
	var lado := Vector3(-eje.z, 0, eje.x).normalized()
	if lado.length() < .5:
		return [cadera, Vector3.ZERO]
	if lado.dot(jugador.global_position - cadera) < 0.0:
		lado = -lado
	return [cadera, lado]


func cuerpo_al_mar(_c: Coche) -> void:
	if not resuelto:
		_verter("puerto")


func _verter(donde: String) -> void:
	resuelto = true
	Juego.habitos[donde] = int(Juego.habitos.get(donde, 0)) + 1
	if jugador.carga:
		jugador.quitar_carga()
	for c: Coche in get_tree().get_nodes_in_group("coches"):
		c.cuerpo = null
	objetivo_npc.queue_free()
	for q in vertederos:
		q.queue_free()
	vertederos.clear()
	cerrar_fosa()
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
		Cronica.aparece(nombre)
		Juego.agregar_pista("cuerpo")
		Juego.sumar_prueba("cuerpo", 6)
	Sonido.tocar("exito", -6.0)
	var sigue := Juego.cerrar_noche(true)
	await UI.decir("Tú", "(Ducha. Lavadora. Dos horas de sueño. Luego, la placa.)")
	Juego.ir(sigue)


func denuncia(_n: Npc, que: String, pos: Vector3) -> void:
	Juego.agregar_pista("testigos")
	var van := dar_alarma(pos)
	UI.aviso("Un testigo ha llamado a la policía%s." % (": %d agentes van hacia allí" % van if van else ""), true)
	if que == "cuerpo":
		_hallar()


func callado(_n: Npc) -> void:
	Juego.sumar_prueba("testigos", 1)
	UI.aviso("Ha colgado. No olvidará tu voz.")


func cuerpo_hallado(n: Npc, cuerpo: Npc) -> void:
	if hallado:
		return
	n.gritar("cadaver", true)
	dar_alarma(cuerpo.global_position, 90.0, 6)
	UI.aviso("¡Han encontrado el cuerpo!", true)
	_hallar()


func _hallar() -> void:
	hallado = true
	Cronica.aparece(nombre)
	Juego.agregar_pista("cuerpo")


func puede_subir(c: Coche) -> bool:
	if c.has_meta("cerrado"):
		return false
	if c == coche_objetivo and encerrado:
		UI.aviso("Está dentro, con el seguro echado.")
		return false
	return super(c)


func es_sospechoso(n: Npc) -> bool:
	if disfrazado and not muerto and not jugador.ilegal and jugador.ruido <= 0.0 and jugador.coche == null and n.global_position.distance_to(jugador.global_position) > .9:
		return false
	if n == objetivo_npc:
		return jugador.coche == null and not muerto
	if jugador.coche:
		# conduciendo solo llamas la atención si vas a toda velocidad
		return absf(jugador.coche.rapidez) > 15.0
	return true


func alertado(n: Npc) -> void:
	if n == objetivo_npc and modo == "azotea":      # no tiene por dónde huir, ni ganas
		if not n.pelea and n.ko <= 0.0:
			UI.aviso("Te ha visto. Viene a por ti: golpea y cúbrete.", true)
			n.retar()
		return
	if n == objetivo_npc:
		if not n.huye:
			n.huye = true
			n.vel_carrera = 4.6
			if modo == "senuelo":
				fijar_objetivo("Alcanza a %s" % nombre, n)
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


## Lo recogen de la acera con la capucha puesta: es como si lo hubieran pillado.
func estrellado(_metros: float) -> void:
	if terminado:
		return
	terminado = true
	Juego.bloqueado = true
	if muerto and not resuelto:
		Cronica.aparece(nombre)
		Juego.agregar_pista("cuerpo")
	var ultima := Juego.perder_vida()
	var sigue := "traicion" if ultima else Juego.cerrar_noche(muerto)
	await UI.fundir(1.0, .05)
	var que := "Alguien llama a una ambulancia. Un sanitario te quita la capucha antes de que puedas impedirlo."
	if ultima:
		await UI.decir("", que)
	else:
		var quedan := "Vidas restantes: %d." % Juego.vidas
		await UI.decir("", que + " " + quedan, [que, quedan])
	Juego.bloqueado = false
	Juego.ir(sigue)


func accidentado(_a: Coche, metros: float) -> void:
	estrellado(metros)


func pillado(_por: Node3D) -> void:
	if terminado:
		return
	terminado = true
	jugador.dejar_trabajo()
	Sonido.tocar("alerta")
	if muerto and not resuelto:
		Cronica.aparece(nombre)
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

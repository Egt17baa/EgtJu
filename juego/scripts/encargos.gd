# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Encargos extends ServiciosFuera
## Diecisiete servicios de día repartidos por el aeropuerto, la playa, el puente, la Marina, el valle, el parque y los pisos.

# --- Piezas comunes ---

## Espera a que lo pulsen. Con [param dur] hay que mantener.
func _pulsa(texto: String, en: Variant, radio := 2.4, dur := 0.0, g := "") -> void:
	var q := _punto(texto, en, radio, dur, g)
	await q.usado
	if is_instance_valid(q):
		q.queue_free()


func _punto(texto: String, en: Variant, radio := 2.4, dur := 0.0, g := "") -> Punto:
	var q := Punto.crear(texto, radio, dur, Color.TRANSPARENT if en is Npc else Color(1, .75, .2))
	q.prioridad = 3
	q.add_to_group("encargo")
	if g != "":
		q.hacer(g)
	if en is Node3D:
		(en as Node3D).add_child(q)
	else:
		poner_punto(q, en)
	return q


func _cerca(p: Vector3, r: float) -> void:
	while Vector2(jugador.global_position.x - p.x, jugador.global_position.z - p.z).length() > r or Juego.bloqueado:
		await tick


func _figurante(ropa: String, p: Vector3, sem: int, giro := 0.0) -> Npc:
	var n := Npc.crear(self, ropa, p, sem)
	n.quieto = true
	n.rotation.y = giro
	n.solo_cerca = true
	return n


func _despedir(n: Npc) -> void:
	if is_instance_valid(n):
		if n.fijo:
			n.queue_free()
		else:
			_dispersar(n)


## Hasta que entre en la terminal. Devuelve el vestíbulo.
func _en_la_terminal(texto: String) -> Terminal:
	while not dentro is Terminal or Juego.bloqueado:
		if objetivo_texto != texto:
			fijar_objetivo(texto, Aeropuerto.TERMINAL + Vector3(-24, 0, -9.6))
		await tick
	return dentro as Terminal


## A la carrera por la calle hasta que lo detienen.
func _a_por(n: Npc, aviso: String, vel := 5.3) -> void:
	n.quieto = false
	n.solo_cerca = false
	n.ruta.clear()
	n.huye = true
	n.vel_carrera = vel
	_cansar(n)
	UI.aviso(aviso)
	fijar_objetivo("¡Atrápalo!", n)
	await _pulsa("Detener", n, 2.6)
	n.huye = false
	n.quieto = true


func _local(clase: String, lejos := 40.0, menos: Array = []) -> Dictionary:
	var d := {}
	var mejor := INF
	for x: Dictionary in puertas:
		var l: float = x.tienda.distance_to(jugador.global_position)
		if x.clase == clase and l > lejos and l < mejor and x not in menos and x.tienda.x < MEDIO:
			mejor = l
			d = x
	return d


func _dentro_de(d: Dictionary, sitio: String) -> Interior:
	while dentro == null or dentro is Terminal or (dentro as Interior).dato.q != d.q or (dentro as Interior).sitio != sitio or Juego.bloqueado:
		await tick
	return dentro as Interior


# --- Aeropuerto ---

## Lo que dice cada viajero contra lo que pone en su tarjeta: uno de los tres no coincide.
func _pasaporte() -> void:
	await _radio(Aeropuerto.TERMINAL, "Nos avisan de un pasaporte falso en la cola de seguridad. Habla con los viajeros y mira bien los papeles.")
	var t := await _en_la_terminal("Entra en la terminal del aeropuerto")
	var malo := azar.randi() % 3
	var gente: Array[Npc] = []
	var dichos := [["Turista", "A Roma, a ver a mi hija. Nací en el cincuenta y ocho. ¿Verdad que no lo parece?"], ["Estudiante", "A Lisboa, de vacaciones. El sábado cumplo veintidós y pienso celebrarlo en la playa."], ["Conductor", "A París. Dos días, por trabajo. Vendo ascensores. Alguien tiene que hacerlo."]]
	var bien := ["Destino: Roma. Año de nacimiento: 1958. Equipaje: una maleta.", "Destino: Lisboa. Edad: 21. Equipaje: una mochila.", "Destino: París. Regreso: pasado mañana. Profesión: comercial."]
	var mal := ["Destino: Roma. Año de nacimiento: 1979. Equipaje: una maleta.", "Destino: Casablanca. Edad: 21. Solo ida.", "Destino: París. Regreso: no consta. Profesión: dentista."]
	for k in 3:
		var n := _figurante("civil", t.to_global(Vector3(-6.0 - k * 2.2, 0, -2.2)), [68, 79, 72][k], PI)
		n.fijo = true
		gente.append(n)
	var vistos := {}
	var fallos := 0
	while true:
		var falta: Variant = gente[malo]
		for k in 3:
			if not vistos.has(k):
				falta = gente[k]
				break
		fijar_objetivo("Comprueba los documentos (%d/3)" % vistos.size() if vistos.size() < 3 else "¿Quién lleva los papeles falsos?", falta)
		var quien := [-1]
		var puntos: Array[Punto] = []
		for k in 3:
			if gente[k].has_meta("libre"):
				continue
			var q := _punto("Pedir el pasaporte", gente[k], 2.0)
			q.usado.connect(func() -> void: quien[0] = k)
			puntos.append(q)
		while quien[0] < 0:
			await tick
		for q in puntos:
			q.queue_free()
		var k: int = quien[0]
		vistos[k] = true
		gente[k].mirar_a(jugador.global_position, 1.0)
		await UI.decir(dichos[k][0], dichos[k][1])
		if await UI.elegir("En su documento pone", ["Está en regla: que pase", "No cuadra: acompáñeme"], mal[k] if k == malo else bien[k]) == 0:
			continue
		if k == malo:
			break
		fallos += 1
		gente[k].set_meta("libre", true)
		UI.aviso("Todo estaba en regla. Ha presentado una queja.", true)
	extra = 30 - fallos * 35
	await UI.conversar([[dichos[malo][0], "Me dijeron que nadie lee los papeles. Que solo miran la foto."], ["Tú", "(Casi nadie. Por eso sigo teniendo placa.)"]])
	for n in gente:
		_despedir(n)


func _maleta() -> void:
	await _radio(Aeropuerto.TERMINAL, "Una maleta lleva una hora sola entre los bancos de la terminal. Ve a mirar antes de que alguien grite.")
	var t := await _en_la_terminal("Entra en la terminal del aeropuerto")
	var m := t._maleta(Vector3(12.5, 0, 4.0), Color(.08, .32, .14), .4)
	var n := _figurante("civil", t.to_global(Vector3(-34.5, 0, 5.4)), 76, PI)
	n.fijo = true
	n.agachar()
	fijar_objetivo("Examina la maleta, entre los bancos de embarque", t.to_global(Vector3(12.5, 0, 3.1)))
	await _pulsa("Examinar la maleta", t.to_global(Vector3(12.5, 0, 3.1)), 2.2, 2.0, "examinar")
	match await UI.elegir("Maleta verde, vieja, con un cordel. En la etiqueta: «Anselmo, patrón del Gaviota».", ["Pedir que lo llamen por megafonía", "Desalojar la terminal", "Abrirla ahora mismo"]):
		0:
			extra = 25
			await UI.decir("Megafonía", "Se ruega a don Anselmo, patrón del Gaviota, que recoja su maleta verde.")
		1:
			extra = -15
			for g: Npc in t.gente:
				g.gritar("susto")
			UI.aviso("Media terminal corre hacia la calle. Él ni se ha enterado: duerme.", true)
		_:
			extra = 0
			UI.aviso("Dentro: dos jerséis, una foto y una lata de anzuelos.")
	fijar_objetivo("Busca a su dueño en la terminal", n)
	await _pulsa("Despertar al hombre", n, 2.2)
	n.agachar(false)
	await UI.conversar([["Pescador", "¿Mi maleta? Ay, madre. Me senté un momento. Cincuenta años en el mar y me duermo en tierra."], ["Pescador", "Voy a ver a mi nieto. Es la primera vez que subo a un avión. Prefiero las olas, no le voy a mentir."]])
	if is_instance_valid(m):
		m.queue_free()
	_despedir(n)


func _embarque() -> void:
	await _radio(Aeropuerto.TERMINAL, "Un pasajero bloquea la puerta tres. Ni sube ni deja subir. Intenta hablar con él.")
	var t := await _en_la_terminal("Entra en la terminal del aeropuerto")
	var n := _figurante("civil", t.to_global(Vector3(30.5, 0, 5.2)), 74, PI)
	n.fijo = true
	fijar_objetivo("Habla con el hombre de la puerta tres", n)
	await _pulsa("Hablar con él", n)
	n.mirar_a(jugador.global_position, 1.0)
	await UI.decir("Turista", "No estoy loco. Es que esa cosa pesa setenta toneladas. Setenta. ¿Y quiere que me siente dentro?")
	var bien := 0
	if await UI.elegir("Le sudan las manos.", ["¿Quién le espera al otro lado?", "Hay cien personas detrás de usted.", "Los accidentes son rarísimos, mire las cifras."]) == 0:
		bien += 1
		await UI.decir("Turista", "Mi hermana. Se casa mañana. Llevo tres billetes perdidos este año. Tres.")
	else:
		await UI.decir("Turista", "Eso ya lo sé. ¿Cree que no lo sé? No me ayuda.")
	if await UI.elegir("Mira el avión por el cristal.", ["Puedo obligarle a apartarse.", "Yo también tengo miedo cada día. Y voy.", "Pues no suba. Ya se casará otra vez."]) == 1:
		bien += 1
		await UI.decir("Turista", "¿Usted? ¿De qué tiene miedo un policía?")
		await UI.decir("Tú", "(De que alguien me haga esa pregunta dos veces.)")
	extra = [-30, 10, 35][bien]
	if bien == 2:
		await UI.decir("Turista", "Vale. Vale. Si me siento en el pasillo no lo veo. Gracias. Dígame su nombre, que brindo por usted.")
	elif bien == 1:
		await UI.decir("Turista", "Deme cinco minutos. Solo cinco. Igual subo. Igual.")
	else:
		await UI.decir("Turista", "Me voy en autobús. Son treinta horas. Pero en el suelo.")
	_despedir(n)


## Contrarreloj de verdad: el avión que viene es el que se ve.
func _pista() -> void:
	var sitios := [Vector3(-120, 0, 455), Vector3(-30, 0, 462), Vector3(65, 0, 453), Vector3(150, 0, 460)]
	var trozos: Array[Node3D] = []
	for p: Vector3 in sitios:
		var b := Recursos.caja_suelta(Vector3(1.3, .25, .5), Color(.4, .41, .43), .4)
		b.position = p + Vector3(0, .13, 0)
		b.rotation.y = azar.randf() * TAU
		add_child(b)
		trozos.append(b)
	var hechos := [0]
	var puntos: Array[Punto] = []
	for k in 4:
		var q := _punto("Retirar el trozo de chapa", sitios[k], 2.8, 1.5, "coger")
		q.usado.connect(func() -> void:
			hechos[0] += 1
			trozos[k].queue_free()
			q.queue_free()
			Sonido.tocar("caja", -10.0, .6))
		puntos.append(q)
	fijar_objetivo("Retira los restos de la pista (0/4)", sitios[0])
	await _radio(Aeropuerto.TERMINAL, "Un camión ha perdido chapas en la pista y hay un avión pidiendo aterrizar. Quítalas ya.")
	UI.aviso("Entra por el lado del aeroclub, rodeando la torre.")
	var s := 0.0
	var limite := 150.0
	while hechos[0] < 4:
		await tick
		if Juego.bloqueado:
			continue
		if jugador.global_position.z > 400.0:
			s += get_process_delta_time()
		var falta: Variant = null
		for k in 4:
			if is_instance_valid(puntos[k]) and not puntos[k].is_queued_for_deletion() and (falta == null or puntos[k].global_position.distance_to(jugador.global_position) < (falta as Punto).global_position.distance_to(jugador.global_position)):
				falta = puntos[k]
		objetivo = falta
		objetivo_texto = "Retira los restos de la pista (%d/4)" % hechos[0]
		UI.objetivo(objetivo_texto + (" · %d s" % maxi(0, int(limite - s)) if s > 0.0 else ""))
	extra = 35 if s < limite * .6 else (10 if s < limite else -40)
	await UI.decir("Piloto", "Torre, pista a la vista y limpia. Dele las gracias a ese loco de ahí abajo." if s < limite else "Torre, nos desviamos. Aquí abajo sigue habiendo alguien recogiendo basura.")


# --- Playa, puente y Marina ---

## A nado: hay que llegar hasta él y volver con él a la orilla.
func _socorro() -> void:
	var p := Vector3(832, 0, 34)
	var n := Npc.crear(self, "civil", p, 74)
	n.fijo = true
	n.quieto = true
	n.figura.nado = 1.0
	n.global_position.y = -1.3
	n.solo_cerca = false
	fijar_objetivo("Nada hasta el bañista, frente al puesto de socorro", n)
	await _radio(p, "Un hombre se ha metido mar adentro en la playa y no puede volver. El socorrista está atendiendo a otro.")
	var t := 0.0
	var agarrado := [false]
	var q := _punto("Agarrarlo", n, 3.2)
	q.usado.connect(func() -> void: agarrado[0] = true)
	while not agarrado[0]:
		await tick
		if not Juego.bloqueado and jugador.global_position.x > 760.0:
			t += get_process_delta_time()
	q.queue_free()
	fijar_objetivo("Remólcalo hasta la arena", Vector3(786, 0, 24))
	UI.aviso("Lo tienes. Nada hacia la orilla.")
	while true:
		await tick
		if Juego.bloqueado:
			continue
		if not jugador.nada and jugador.coche == null and jugador.global_position.x < 797.0:
			break
		n.global_position = n.global_position.lerp(Vector3(jugador.global_position.x, -1.3, jugador.global_position.z) + jugador.figura.global_basis.z * 1.3, minf(get_process_delta_time() * 5.0, 1.0))
		n.rotation.y = jugador.figura.rotation.y
	n.figura.nado = 0.0
	n.fijo = false
	var a := jugador.global_position + Vector3(-1.2, 0, 1.0)
	a.y = suelo(a)
	n.global_position = a
	n.agachar()
	extra = 30 if t < 75.0 else 0
	await UI.conversar([["Turista", "La corriente. Nadaba y la playa se iba. Se iba. Creí que era yo el que no avanzaba."], ["Médica", "Ha tragado agua, pero respira bien. Un minuto más y estaríamos sacando a dos."]])
	n.agachar(false)
	_dispersar(n)


func _toallas() -> void:
	var c := Vector3(774, 0, -6)
	var a := _figurante("civil", c, 1, -PI / 2)
	var b := _figurante("civil", c + Vector3(1.3, 0, 0), 76, PI / 2)
	fijar_objetivo("Ve a la playa: dos bañistas a gritos", a)
	suceso("alboroto", c, 20.0)
	await _radio(c, "Dos bañistas se pelean por una sombrilla. Sí, por una sombrilla. Cruza el puente y pon paz.")
	await _pulsa("Poner paz", a, 3.0)
	await UI.conversar([["Vecina", "¡Llevo aquí desde las siete! ¡Dejé la toalla y me fui a por un café!"], ["Turista", "Una toalla no es una persona. Yo estoy aquí. Ella no estaba."]])
	match await UI.elegir("Los dos te miran a ti.", ["La sombra da para dos. Muevan las toallas.", "Quien llega primero se la queda.", "Me llevo la sombrilla a comisaría."]):
		0:
			extra = 25
			await UI.conversar([["Turista", "Bueno. Yo tengo cerveza fría."], ["Vecina", "Haber empezado por ahí."]])
		1:
			extra = 0
			await UI.decir("Turista", "Entendido. Mañana vengo a las seis y traigo tres toallas.")
		_:
			extra = -25
			await UI.decir("Vecina", "¡Lo que faltaba! ¡Ahora nos quemamos los dos, qué justicia es esta!")
	_dispersar(a)
	_dispersar(b)


## Tres pistas por media costa. Cada mensaje dice dónde está el siguiente.
func _tesoro() -> void:
	var muelle := Vector3(561, 0, 140)
	var n := _figurante("civil", muelle, 76, PI)
	fijar_objetivo("Habla con el pescador, en los muelles de la Marina", n)
	await _radio(muelle, "Un pescador ha encontrado una botella con un mensaje. Dice que es cosa de contrabandistas. Dale carrete.")
	await _pulsa("Hablar con el pescador", n)
	await UI.decir("Pescador", "Salió en la red. Léalo usted, que yo sin gafas solo leo el cielo.")
	await UI.elegir("«Donde se vigila a los que nadan, a la sombra de la torre.»", ["Seguir la pista"])
	fijar_objetivo("Donde se vigila a los que nadan…", Vector3(777, 0, 8))
	await _pulsa("Escarbar junto a la torre", Vector3(777, 0, 8), 2.4, 3.0, "coger")
	await UI.elegir("Un bote de cristal. «Donde la tierra se acaba y la carretera vuela. Lado norte.»", ["Seguir la pista"])
	var p := Vector3(470, 0, 15)
	fijar_objetivo("Donde la carretera vuela…", p)
	await _pulsa("Mirar bajo la barandilla", p, 2.6, 2.0, "examinar")
	extra = 40
	await UI.conversar([["Tú", "(Una caja de lata. Dentro: cromos, una concha y una carta de 1986. «Para quien la encuentre: somos Pili y Juan. Tenemos nueve años.»)"], ["Pescador", "¿Cromos? Vaya contrabandistas. Déjela donde estaba, hombre. Que la encuentre otro."]])
	_dispersar(n)


func _averia() -> void:
	var c := Coche.crear(self, Vector3(361, Costa.perfil(361.0), 31.2), -PI / 2, 4)
	c.cerrado = "No arranca."
	var n := _figurante("civil", Vector3(364, Costa.perfil(364.0), 34.6), 72, 0.0)
	fijar_objetivo("Ve al coche averiado, en mitad del puente", c)
	await _radio(Vector3(361, 0, 28), "Un turismo parado en lo alto del puente, sin luces. Señaliza y quítalo de en medio antes de que alguien se lo trague.")
	var conos: Array[Node3D] = []
	for k in 3:
		var p := Vector3(352.0 - k * 5.0, Costa.perfil(352.0 - k * 5.0), 31.6 - k * .8)
		fijar_objetivo("Pon los conos (%d/3)" % k, p)
		await _pulsa("Poner un cono", p, 2.4, 1.0, "cono")
		var x := Recursos.cono()
		x.position = Vector3(p.x, suelo(p) + altura(p), p.z)
		add_child(x)
		conos.append(x)
	fijar_objetivo("Habla con el conductor", n)
	await _pulsa("Hablar con el conductor", n)
	await UI.decir("Conductor", "Se ha parado sin más. Como yo los lunes. ¿Me echa una mano y empujamos?")
	fijar_objetivo("Empuja el coche cuesta abajo", c)
	await _pulsa("Empujar", c, 3.4, 4.0)
	c.ruta = [Vector3(380, 0, 31.2), Vector3(440, 0, 31.2), Vector3(480, 0, 31.2)] as Array[Vector3]
	c.i_ruta = 0
	c.crucero = 5.0
	c.cerrado = ""
	extra = 15
	await UI.conversar([["Conductor", "¡Ha arrancado! ¡Ha arrancado con la cuesta! ¡Espere, que se va sin mí!"], ["Tú", "(Solo necesitaba un empujón. Como todo lo que acaba cayendo.)"]])
	_dispersar(n)
	for x in conos:
		x.queue_free()


## Hay que alcanzarlo por el agua, subirse de un salto al cabo y llevarlo a remolque.
func _deriva() -> void:
	var v := Barco.botar(self, "velero", Vector3(640, 0, 262), 1.1, Color(.75, .74, .7))
	v.set_meta("cerrado", true)
	v.cerrado = "Está a la deriva. Hay que remolcarlo con la lancha."
	v.set_physics_process(false)
	var lancha := Barco.botar(self, "lancha", Vector3(627.8, 0, 176), PI, Color(.06, .1, .22), true)
	fijar_objetivo("Coge la lancha de la Marina", lancha)
	await _radio(Vector3(625, 0, 140), "Se ha soltado un velero en la Marina y va hacia las rocas. Hay una lancha en el muelle: tráelo.")
	while not jugador.coche is Barco or jugador.coche == v or Juego.bloqueado:
		await tick
	fijar_objetivo("Acércate al velero", v)
	var t := 0.0
	while true:
		await tick
		if Juego.bloqueado:
			continue
		t += get_process_delta_time()
		if t < 120.0:
			v.global_position += Vector3(.35, 0, .2) * get_process_delta_time()
		if jugador.coche is Barco and jugador.coche != v and jugador.global_position.distance_to(v.global_position) < 11.0 and absf(jugador.coche.rapidez) < 5.0:
			break
	UI.aviso("Cabo amarrado. Llévalo despacio al muelle.")
	var meta := Vector3(577, 0, 200)
	fijar_objetivo("Remólcalo hasta la Marina", meta)
	while v.global_position.distance_to(Vector3(meta.x, v.global_position.y, meta.z)) > 26.0:
		await tick
		if Juego.bloqueado or not jugador.coche is Barco or jugador.coche == v:
			continue
		var b := jugador.coche
		b.rapidez = minf(b.rapidez, 9.0)
		var cola := b.global_position + b.global_basis.z * 12.0
		var d := cola - v.global_position
		d.y = 0.0
		if d.length() > .6:
			v.global_position += d * minf(get_process_delta_time() * 1.6, 1.0)
			v.rotation.y = rotate_toward(v.rotation.y, atan2(-(b.global_position - v.global_position).x, -(b.global_position - v.global_position).z), get_process_delta_time() * .8)
	extra = 30 if t < 60.0 else 10
	await UI.decir("Pescador", "Ahí está mi chica. Entera. Le debo una mariscada, agente, y yo las deudas las pago.")
	get_tree().create_timer(40.0, false).timeout.connect(func() -> void:
		if is_instance_valid(v):
			v.queue_free())


# --- Valle y parque ---

func _llano(x: float, z: float) -> Vector3:
	var c := celda_libre(Vector3(x, 0, z), 12)
	var p := Vector3(c.x + .5, 0, c.y + .5) * CELDA
	p.y = suelo(p)
	return p


## Están escondidos en la hierba: cuanto más cerca, más claro lo dice el objetivo.
func _cepos() -> void:
	var guarda := _figurante("granjero", _llano(-352, 176), 78, PI / 2)
	fijar_objetivo("Habla con el guarda, junto a la laguna", guarda)
	await _radio(guarda.global_position, "El guarda del valle ha encontrado cepos en los senderos. Ve con él y mira dónde pisas.")
	await _pulsa("Hablar con el guarda", guarda)
	await UI.decir("Guardabosques", "Son cuatro, por lo menos. Los tapan con hierba. Ayer casi pierde la pierna una niña.")
	var sitios := [_llano(-358, 212), _llano(-364, 158), _llano(-340, 196), _llano(-372, 226)]
	var quedan: Array[Punto] = []
	for p: Vector3 in sitios:
		var m := Recursos.caja_suelta(Vector3(.5, .08, .3), Color(.2, .14, .1), .7)
		m.position = p + Vector3(0, .05, 0)
		add_child(m)
		var q := _punto("Desarmar el cepo", p, 2.2, 2.0, "coger")
		q.haz.visible = false
		quedan.append(q)
		q.usado.connect(func() -> void:
			quedan.erase(q)
			q.queue_free()
			m.queue_free()
			Sonido.tocar("bloqueo", -4.0, .7))
	while not quedan.is_empty():
		await tick
		if Juego.bloqueado or quedan.is_empty():
			continue
		var cerca := quedan[0]
		for q in quedan:
			if q.global_position.distance_to(jugador.global_position) < cerca.global_position.distance_to(jugador.global_position):
				cerca = q
		var d := cerca.global_position.distance_to(jugador.global_position)
		objetivo = cerca if d < 9.0 or UI.automatico else (guarda if d > 90.0 else null)
		objetivo_texto = "Busca los cepos entre la hierba (%d) · %s" % [quedan.size(), "aquí mismo" if d < 9.0 else ("cerca" if d < 22.0 else "lejos")]
		UI.objetivo(objetivo_texto)
	extra = 25
	fijar_objetivo("Vuelve con el guarda", guarda)
	await _pulsa("Hablar con el guarda", guarda)
	await UI.conversar([["Guardabosques", "Quien pone esto no caza por hambre. Le gusta volver al día siguiente y mirar."], ["Tú", "(Conozco a gente así. Está en mi lista.)"]])
	_dispersar(guarda)


func _fogatas() -> void:
	var sitios := [_llano(-378, 172), _llano(-300, -184), _llano(-286, -52)]
	var focos: Array[Node3D] = []
	for p: Vector3 in sitios:
		var n := Node3D.new()
		n.position = p
		add_child(n)
		var h := _humo(n)
		h.position = Vector3(0, .4, 0)
		var b := MeshInstance3D.new()
		var e := SphereMesh.new()
		e.radius = .4
		e.height = .35
		e.material = Recursos.brillo(Color(1, .42, .1), 3.0)
		b.mesh = e
		b.position.y = .08
		n.add_child(b)
		focos.append(n)
	var hechos := [0]
	var puntos: Array[Punto] = []
	for k in 3:
		var q := _punto("Apagar la fogata", sitios[k], 2.6, 3.0, "coger")
		puntos.append(q)
		q.usado.connect(func() -> void:
			hechos[0] += 1
			focos[k].queue_free()
			q.queue_free()
			Sonido.tocar("chapuzon", -14.0, 1.6))
	fijar_objetivo("Apaga las fogatas (0/3)", sitios[2])
	await _radio(sitios[0], "Humo en tres puntos del valle. Alguien se fue sin apagar las fogatas y se levanta viento. Date prisa.")
	var s := 0.0
	while hechos[0] < 3:
		await tick
		if Juego.bloqueado:
			continue
		s += get_process_delta_time()
		var falta: Punto = null
		for q in puntos:
			if is_instance_valid(q) and not q.is_queued_for_deletion() and (falta == null or q.global_position.distance_to(jugador.global_position) < falta.global_position.distance_to(jugador.global_position)):
				falta = q
		objetivo = falta
		objetivo_texto = "Apaga las fogatas (%d/3)" % hechos[0]
		UI.objetivo(objetivo_texto)
	extra = 30 if s < 200.0 else 0
	await UI.decir("Guardabosques", "Se ha quemado poca cosa. Con este viento, una hora más y esta noche no tendríamos valle.")


func _musico() -> void:
	var c := centro(Vector2i(4, 5)) + Vector3(-6, 0, -19.4)
	var n := _figurante("civil", c, 79, 0.0)
	fijar_objetivo("Acércate al músico", n)
	await _radio(c, "Un músico toca sin permiso delante de una tienda. El dueño ha llamado cuatro veces. Cuatro.")
	await _pulsa("Hablar con el músico", n)
	n.mirar_a(jugador.global_position, 1.0)
	await UI.decir("Músico", "Ya recojo, ya recojo. ¿O le gusta? Esta la escribí para mi madre. Nunca la ha oído entera.")
	match await UI.elegir("El dueño mira desde el escaparate.", ["Múdate a la plaza. Ahí no molestas.", "Papeles y multa.", "Tócala entera. Yo espero."]):
		0:
			extra = 20
			Juego.fiarse("Gran Vía", 1)
			await UI.decir("Músico", "En la plaza hay palomas. Es mejor público que este. Gracias.")
		1:
			extra = 5
			Juego.fiarse("Gran Vía", -1)
			await UI.decir("Músico", "Son tres días de gorra. Bueno. Ya escribiré una sobre usted.")
		_:
			extra = 10
			Juego.fiarse("Gran Vía", 1)
			await UI.conversar([["Músico", "Es la primera vez que alguien con uniforme se queda hasta el final."], ["Tú", "(Tres minutos sin pensar en nada. No recordaba cómo era.)"]])
	_dispersar(n)


# --- Pisos y comercios ---

func _silencio() -> void:
	var d := _edificio_lejos(["edificio_a", "edificio_b", "edificio_c", "edificio_d", "edificio_f"], 45.0)
	fijar_objetivo("Entra en el portal y sube al último piso", d.portal)
	await _radio(d.portal, "Una vecina del último piso no contesta desde ayer. La puerta está cerrada y se oye la radio. Sube.")
	var i := await _dentro_de(d, "atico")
	var n := _figurante("amparo", i.to_global(Vector3(1.0, 0, .6)), 7, 0.0)
	n.fijo = true
	n.agachar()
	fijar_objetivo("Ayuda a la mujer", n)
	await _pulsa("Arrodillarte a su lado", n, 2.6, 2.0)
	await UI.decir("Doña Pilar", "Me caí al cambiar una bombilla. He contado las grietas del techo. Hay cuarenta y una.")
	var r := await UI.elegir("Está helada, pero te aprieta la mano.", ["Quédate hablando con ella hasta que llegue la ambulancia", "Levantarla tú", "Llamar y marcharte: hay más avisos"])
	match r:
		0:
			extra = 35
			await UI.conversar([["Doña Pilar", "Mi marido era como usted. Llegaba tarde y decía que no pasaba nada. Siempre pasaba algo."], ["Médica", "Cadera rota. Si la hubiera movido, no volvía a andar. Bien hecho."]])
		1:
			extra = -20
			await UI.conversar([["Doña Pilar", "¡Ay! ¡No, no, no! ¡La cadera!"], ["Médica", "A un herido así no se le mueve. Eso se aprende el primer día."]])
		_:
			extra = 0
			await UI.decir("Doña Pilar", "¿Ya se va? Bueno. Deje la radio puesta, haga el favor.")
	Juego.fiarse(barrio(d.portal), 1 if r == 0 else -1 if r == 2 else 0)
	if is_instance_valid(n):
		n.queue_free()


func _desahucio() -> void:
	var b := manzana_a(jugador.global_position, 1, 2)
	var c := centro(b) + Vector3(7, 0, -19.4)
	var n := _figurante("civil", c, 1, 0.0)
	var h := _figurante("traje", c + Vector3(2.2, 0, .2), 68, PI / 2)
	fijar_objetivo("Acude al desahucio", n)
	await _radio(c, "Desahucio a mediodía. Hay vecinos en la puerta. Solo tienes que estar allí y que nadie se haga daño.")
	await _pulsa("Hablar con la mujer", n)
	await UI.conversar([["Vecina", "Debo dos meses. Dos. He pagado once años. Mis hijos están en el colegio y no lo saben."], ["Anciano", "La orden es clara y yo tengo otras tres hoy. ¿Procedemos?"]])
	var que := barrio(c)
	match await UI.elegir("La orden está firmada. Falta el sello del juzgado en la última hoja.", ["Falta un sello. Hoy no se echa a nadie.", "La ley es la ley. Procedan.", "Pagar tú un mes (60 €)"] if Juego.dinero >= 60 else ["Falta un sello. Hoy no se echa a nadie.", "La ley es la ley. Procedan."]):
		0:
			extra = -20
			Juego.fiarse(que, 2)
			await UI.conversar([["Anciano", "Un sello. Vendré mañana con el sello."], ["Vecina", "Mañana es un día entero. Gracias. De verdad."]])
		1:
			extra = 30
			Juego.fiarse(que, -2)
			await UI.conversar([["Vecina", "¿Me ayuda al menos con el sofá?"], ["Tú", "(Cumplo órdenes de día. De noche escribo yo las mías.)"]])
		_:
			Juego.dinero -= 60
			extra = 0
			Juego.fiarse(que, 3)
			await UI.conversar([["Vecina", "No. No puedo aceptarlo. Sí puedo. Se lo devolveré, se lo juro por ellos."], ["Anciano", "Esto no me había pasado nunca. Buenos días."]])
	_dispersar(n)
	_dispersar(h)


func _impago() -> void:
	var d := _local("cafeteria")
	fijar_objetivo("Entra en " + d.nombre, d.tienda)
	await _radio(d.tienda, "En una cafetería hay un cliente que ha comido para cuatro y dice que no paga. Pásate.")
	var i := await _dentro_de(d, "local")
	var n := _figurante("civil", i.global_position + Vector3(2.4, 0, 1.0), 72, PI / 2)
	n.fijo = true
	fijar_objetivo("Habla con el cliente", n)
	await _pulsa("Hablar con el cliente", n)
	await UI.decir("Turista", "Me han robado la cartera en el autobús. Lo digo y nadie me cree. Y tenía mucha hambre.")
	match await UI.elegir("Treinta euros de desayuno.", ["Registrar su abrigo", "Pagar tú la cuenta (30 €)", "Que friegue los platos"] if Juego.dinero >= 30 else ["Registrar su abrigo", "Que friegue los platos"]):
		0:
			extra = 20
			await UI.conversar([["Turista", "Ah. Esa cartera. Mire qué cosas. Estaba ahí."], ["Tú", "(Mentía mal. Los que mienten bien no piden postre.)"]])
		1:
			if Juego.dinero >= 30:
				Juego.dinero -= 30
				extra = 0
				Juego.fiarse(barrio(d.tienda), 1)
				await UI.decir("Turista", "Nadie había hecho eso. Ahora me siento fatal. La cartera la tengo en el calcetín.")
			else:
				extra = 10
				await UI.decir("Turista", "¿Fregar? Con lo que he comido no llego al fregadero.")
		_:
			extra = 10
			await UI.decir("Turista", "¿Fregar? Con lo que he comido no llego al fregadero.")
	if is_instance_valid(n):
		n.queue_free()


## Tres comercios. En cada uno se mira el billete; el del último todavía está cerca.
func _billetes() -> void:
	var vistos: Array = []
	var n: Npc = null
	for k in 3:
		var d := {}
		for c: String in [["super", "ropa", "ferreteria", "cafeteria"], ["cafeteria", "super", "ropa", "ferreteria"], ["ferreteria", "ropa", "super", "cafeteria"]][k]:
			d = _local(c, 20.0, vistos)
			if not d.is_empty():
				break
		vistos.append(d)
		fijar_objetivo("Pregunta en %s (%d/3)" % [d.nombre, k], d.tienda)
		if k == 0:
			await _radio(d.tienda, "Están colando billetes de cincuenta falsos en los comercios. Pregunta en tres y mira los billetes.")
		var i := await _dentro_de(d, "local")
		var p := i.to_global(Vector3(1.0, 0, -1.9) if d.clase == "cafeteria" else Vector3(-2.9, 0, .6))
		fijar_objetivo("Examina el billete", p)
		await _pulsa("Examinar el billete", p, 2.4, 1.5, "examinar")
		if k < 2:
			await UI.decir("Tendera" if k == 0 else "Conductor", "Me lo dio un chico con prisa. Ni esperó la vuelta. Quién no espera la vuelta." if k == 0 else "El número acaba en siete, siete, siete. Como los otros tres que tengo en el cajón.")
		else:
			n = _figurante("civil", d.tienda + (d.tienda - d.q).normalized() * 9.0, 79)
			await UI.decir("Tendera", "¡Es ese! ¡El que está ahí fuera! ¡Acaba de salir!")
			i.salir()
			while dentro != null or Juego.bloqueado:
				await tick
	await _a_por(n, "¡Te ha visto! ¡Corre!")
	extra = 25
	await UI.conversar([["Ladrón", "Los hace mi primo con una impresora de fotos. Le quedan bien los puentes. Las caras, no."], ["Tú", "(Es fácil falsificar el papel. Lo difícil es aguantar la mirada.)"]])
	_dispersar(n)


func _cadena() -> void:
	var b := manzana_a(jugador.global_position, 1, 1)
	var c := centro(b)
	var gente := [[_figurante("civil", c + Vector3(-9, 0, -19.3), 76), "Conductor", "¿Una cadena? Se la he visto al músico de la esquina. Brillaba mucho para él."]]
	var b2 := manzana_a(c, 1, 2)
	gente.append([_figurante("civil", centro(b2) + Vector3(8, 0, -19.3), 79), "Músico", "Me la encontré en el suelo y se la di a una señora que lloraba. No era suya, pero dejó de llorar."])
	var b3 := manzana_a(centro(b2), 1, 2)
	gente.append([_figurante("civil", centro(b3) + Vector3(-5, 0, -19.3), 1), "Vecina", "Tenga. Pone «Lucía». Yo tuve una hija que se llamaba así. Por eso me la quedé un rato."])
	fijar_objetivo("Pregunta por la cadena perdida", gente[0][0])
	await _radio(c, "Una mujer ha perdido una cadena de oro con un nombre. Dice que no vale nada y que lo vale todo.")
	for k in 3:
		fijar_objetivo("Pregunta por la cadena (%d/3)" % k, gente[k][0])
		await _pulsa("Preguntar por la cadena", gente[k][0])
		await UI.decir(gente[k][1], gente[k][2])
	if await UI.elegir("La cadena pesa muy poco.", ["Dejar que se la quede un día más", "Llevársela a su dueña"]) == 0:
		extra = 0
		Juego.fiarse(barrio(centro(b3)), 2)
		await UI.decir("Vecina", "Mañana a primera hora la llevo yo misma. Se lo prometo. Gracias, hijo.")
	else:
		extra = 25
		await UI.decir("Tú", "(Mi hermana tenía una igual. Está en una bolsa de pruebas, con un número.)")
	for g in gente:
		_dispersar(g[0])

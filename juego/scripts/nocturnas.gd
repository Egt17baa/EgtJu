# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Nocturnas
## Las mujeres que trabajan de noche en la calle del Neón, en Malasombra. Ven pasar a todo el mundo y nadie les pregunta nunca nada.
## Con ellas se habla, se toma algo y se baila. Nada más.

const QUIENES := [["Sole", 11], ["Irina", 18], ["Dana", 25]]
const SALA := "Sala Neón"
const HOLA := {"Sole": ["Tú no vienes a lo que vienen los demás.", "Otra vez tú. Ya empiezas a caerme bien."],
	"Irina": ["Llevas capucha y no miras a los ojos. O eres tímido o eres un problema.", "Vaya. El tímido ha vuelto."],
	"Dana": ["Si vienes a regatear, da media vuelta, cariño. Si vienes a charlar, me pillas helada de frío.", "¡Hombre! El único que pregunta cómo estoy."]}
const VIDA := {"Sole": [["Sole", "Cansada. Estudio por las mañanas, trabajo por las noches y duermo en el autobús."], ["Sole", "La policía viene a multarnos. Nunca a preguntar quién nos pega."]],
	"Irina": [["Irina", "Era contable. Ocho años llevando las cuentas de un hombre muy respetable. Un día pregunté por una cifra."], ["Irina", "Ahora cuento coches. Es más honrado."]],
	"Dana": [["Dana", "Ahorrando. Quiero una furgoneta de bocadillos. Ya tengo el nombre y la mitad del dinero."], ["Dana", "Se va a llamar «La Última». Por las noches que me quedan."]]}
const PISTA := {"Sole": "A ese lo conozco. Va mirando el reloj y nunca hacia atrás. Entra por su espalda.", "Irina": "Pasó hace una hora. Los hombres con miedo andan por el centro de la acera. Ese no tiene miedo.", "Dana": "Ese me debe dinero y una disculpa. Te digo dónde está y no me cuentes el resto."}
const PATRULLAS := {"Sole": "Desde esta esquina se aprende el turno de todos. Mira, apunta.", "Irina": "Las patrullas son como las facturas. Siempre llegan el mismo día. Mira.", "Dana": "El del bigote pasa cada cuarto de hora. El joven se duerme. Te lo dibujo."}
const VAMOS := {"Sole": "¿A tomar algo? ¿Solo eso? Conozco un sitio aquí al lado. Sígueme.", "Irina": "Una copa no compromete a nada. Ni a ti ni a mí. Ven.", "Dana": "¡Por fin un plan decente! Me duelen los pies, pero para bailar siempre quedan."}
const BRINDIS := {"Sole": "Por las noches en las que no pasa nada. Son las mejores.", "Irina": "Por las cuentas que cuadran. Salud.", "Dana": "¡Por la furgoneta! Y por ti, que no has preguntado el precio de nada."}
const CHARLA := {"Sole": "Aquí dentro todos parecen buena gente. Es la luz. Fuera se les pasa.", "Irina": "Tú escondes algo. No me lo digas. Solo ten cuidado con quién te ve llegar a casa.", "Dana": "Tienes cara de no dormir. Yo duermo de día, con antifaz y un gato encima. Te lo recomiendo."}
const ADIOS := {"Sole": "Si alguien pregunta, has estado aquí toda la noche. Conmigo. Bebiendo zumo.", "Irina": "Te han visto doce personas y todas te han visto sonreír. Esa es una buena coartada.", "Dana": "Me lo he pasado muy bien. Si preguntan, no te has movido de la pista."}


## El bar de Malasombra junto al que paran: siempre el mismo.
static func calle(n: Ciudad) -> Dictionary:
	var r := {}
	for d: Dictionary in n.puertas:
		if Ciudad.barrio(d.tienda) == "Malasombra" and (r.is_empty() or (d.clase == "bar") and r.clase != "bar"):
			r = d
	return r


static func poner(n: Noche) -> void:
	var d := calle(n)
	if d.is_empty():
		return
	var cara := Basis(Vector3.UP, d.giro) * Vector3(0, 0, 1)
	var fuera: Vector3 = (d.tienda - d.q) * Vector3(1, 0, 1)
	if absf(fuera.dot(cara)) < absf(fuera.dot(cara.cross(Vector3.UP))):
		cara = cara.cross(Vector3.UP)
	cara *= signf(fuera.dot(cara))
	var lado := cara.cross(Vector3.UP)
	_sala(n, d, cara, lado)
	for k in QUIENES.size():
		var c := n.celda_libre(d.tienda + lado * [-5.5, 7.5, 11.5][k] + cara * 1.6)
		var sitio := Vector3(c.x + .5, 0, c.y + .5) * Nivel.CELDA
		var sem: int = QUIENES[k][1]
		var x := Npc.crear(n, "civil", sitio, sem)
		while not x.figura.mujer:
			sem += 1
			x.figura.vestir("civil", sem)
		x.set_meta("semilla", sem)
		x.nombre = QUIENES[k][0]
		x.add_to_group("nocturnas")
		x.quieto = true
		x.solo_cerca = true
		x.mente = Mente.new(x, sem)
		x.mente.charla.condicion = func() -> bool: return false
		x.mirar_a(sitio + cara, 1.0)
		var q := Punto.crear("Hablar con " + x.nombre, 2.2, 0.0, Color.TRANSPARENT)
		x.add_child(q)
		q.condicion = func() -> bool: return not x.muerto and x.ko <= 0.0 and not x.pelea and not x.mente.ocupado() and not n.perseguido() and not x.has_meta("guia")
		q.usado.connect(_hablar.bind(n, x, d))
		if k == 0:
			_cliente(n, x)


## Puerta y rótulo de la sala, al lado del bar.
static func _sala(n: Noche, d: Dictionary, cara: Vector3, lado: Vector3) -> void:
	var p: Vector3 = d.tienda + lado * 3.4
	var m := Node3D.new()
	n.add_child(m)
	m.position = p + Vector3(0, 3.1, 0) - cara * .9
	m.rotation.y = atan2(cara.x, cara.z)
	for k in 2:
		var l := Label3D.new()
		l.text = ["SALA", "NEÓN"][k]
		l.font_size = 120
		l.pixel_size = .0052
		l.outline_size = 10
		l.double_sided = false
		l.modulate = [Color(.3, .85, 1) * 1.8, Color(1, .2, .6) * 2.2][k]
		l.outline_modulate = [Color(.05, .3, .6), Color(.5, .02, .25)][k]
		l.position = Vector3([-1.05, .95][k], 0, .1)
		m.add_child(l)
	var luz := OmniLight3D.new()
	luz.light_color = Color(1, .25, .7)
	luz.light_energy = 3.0
	luz.omni_range = 8.0
	luz.distance_fade_enabled = true
	luz.distance_fade_begin = 60.0
	luz.position = Vector3(0, -.3, 1.2)
	m.add_child(luz)
	var q := n.poner_punto(Punto.crear("Entrar en la " + SALA, 2.2, 0.0, Color(1, .3, .7)), p + cara * .6)
	q.condicion = func() -> bool: return n.dentro == null and not n.perseguido()
	q.usado.connect(func() -> void: Interior.entrar(n, d, "disco", p + cara * 1.6))
	n.set_meta("sala", q)


static func _hablar(n: Noche, x: Npc, d: Dictionary) -> void:
	var m := x.mente.recuerdo
	var yo := x.nombre
	x.mirar_a(n.jugador.global_position, 1.0)
	await UI.decir(yo, HOLA[yo][1 if m.get("hablado") else 0])
	m["hablado"] = true
	while is_instance_valid(x) and is_instance_valid(n) and n.is_inside_tree():
		var ops := ["Nada. Cuídate."]
		if not n.jugador.carga and not n.terminado and not m.has("salido"):
			ops.append("¿Te vienes a tomar algo?")
		if n.objetivo_npc and is_instance_valid(n.objetivo_npc) and not n.muerto and not m.has("pista"):
			ops.append("¿Has visto a %s? (20 €)" % n.nombre)
		if not m.has("vida"):
			ops.append("¿Cómo estás?")
		if not m.has("polis"):
			ops.append("¿Por dónde andan las patrullas? (10 €)")
		if Cerebro.lista():
			ops.append("Decirle otra cosa…")
		var r: String = ops[await UI.elegir(yo, ops, "Tienes %d €" % Juego.dinero)]
		if not is_instance_valid(x) or r == ops[0]:
			return
		if r.begins_with("¿Te vienes"):
			var a := await UI.elegir("¿Adónde vamos?", ["Mejor otro día", "Al bar, a hablar tranquilos", "A la %s, a bailar" % SALA])
			if a > 0 and is_instance_valid(x):
				_salir_con(n, x, d, a == 2)
				return
		elif r.begins_with("¿Has visto"):
			if Juego.dinero < 20:
				UI.aviso("No te llega el dinero.", true)
				continue
			Juego.dinero -= 20
			m["pista"] = true
			await UI.decir(yo, PISTA[yo])
			if is_instance_valid(n.objetivo_npc):
				n.objetivo_npc.alcance *= .7
				UI.aviso("%s está en %s. Lo cogerás más distraído." % [n.nombre, Ciudad.barrio(n.objetivo_npc.global_position)])
		elif r.begins_with("¿Cómo"):
			m["vida"] = true
			await UI.conversar(VIDA[yo])
			Juego.fiarse(Ciudad.barrio(x.global_position), 1)
		elif r.begins_with("¿Por dónde"):
			if Juego.dinero < 10:
				UI.aviso("No te llega el dinero.", true)
				continue
			Juego.dinero -= 10
			m["polis"] = true
			await UI.decir(yo, PATRULLAS[yo])
			n.mapa_abierto(75.0)
		else:
			await Vecinos.charla_libre(x, "Trabajas de noche en la calle, eres adulta y no tienes pelos en la lengua, pero no hablas de sexo: cambias de tema. Te llamas %s. Te habla un hombre con capucha que no parece un cliente." % yo)
			return


## Va delante hasta la puerta; dentro está a tu lado. Una copa, un baile y una coartada.
static func _salir_con(n: Noche, x: Npc, d: Dictionary, baile: bool) -> void:
	var sala: Punto = n.get_meta("sala")
	var puerta: Vector3 = sala.global_position if baile else d.tienda + (sala.global_position - d.tienda).normalized() * .2
	x.set_meta("guia", true)
	await UI.decir(x.nombre, VAMOS[x.nombre])
	if not is_instance_valid(x):
		return
	x.quieto = false
	x.solo_cerca = false
	x.ruta = [Vector3(puerta.x, 0, puerta.z)] as Array[Vector3]
	x.i_ruta = 0
	x.vel = 1.35
	x.pausa_ruta = 30.0
	UI.aviso("Ve con %s hasta la puerta." % x.nombre)
	var t := 0.0
	while true:
		await n.tick
		if not is_instance_valid(x) or x.muerto or x.ko > 0.0 or x.pelea:
			if is_instance_valid(x):
				x.remove_meta("guia")
			return
		if Juego.bloqueado:
			continue
		t += n.get_process_delta_time()
		if t > 60.0 or n.perseguido() or x.huye or n.dentro:
			x.remove_meta("guia")
			x.quieto = true
			UI.aviso("%s se ha cansado de esperar." % x.nombre)
			return
		var l := Vector2(x.global_position.x - puerta.x, x.global_position.z - puerta.z).length()
		if l < 2.6 and n.jugador.coche == null and n.jugador.carga == null and n.jugador.global_position.distance_to(x.global_position) < 5.0:
			break
	x.quieto = true
	await Interior.entrar(n, d, "disco" if baile else "local", puerta)
	if n.dentro == null or not is_instance_valid(x):
		if is_instance_valid(x):
			x.remove_meta("guia")
		return
	x.mente.recuerdo["salido"] = true
	x.visible = false
	x.process_mode = Node.PROCESS_MODE_DISABLED
	_dentro(n, x, n.dentro, baile)


static func _dentro(n: Noche, x: Npc, i: Interior, baile: bool) -> void:
	var yo := x.nombre
	var c := i._persona("civil", Vector3(-3.3, 0, 2.6) if baile else Vector3(1.9, 0, 1.6), 0.0, x.get_meta("semilla"))
	c.nombre = yo
	c.mente.charla.condicion = func() -> bool: return false
	c.mirar_a(n.jugador.global_position, 1.0)
	var hecho := {}
	var q := Punto.crear("Estar con " + yo, 2.4, 0.0, Color.TRANSPARENT)
	q.prioridad = 4
	c.add_child(q)
	q.usado.connect(func() -> void:
		n.jugador.figura.baile = 0.0
		c.figura.baile = 0.0
		c.mirar_a(n.jugador.global_position, 1.0)
		var ops := ["Ahora vuelvo"]
		if not hecho.has("copa"):
			ops.append("Brindar (8 € por los dos)")
		if baile:
			ops.append("Sacarla a bailar")
		if not hecho.has("charla"):
			ops.append("Hablar un rato")
		if not hecho.is_empty():
			ops.append("Despedirte")
		var r: String = ops[await UI.elegir(yo, ops, "Tienes %d €" % Juego.dinero)]
		if not is_instance_valid(c) or not is_instance_valid(i):
			return
		if r.begins_with("Brindar"):
			if Juego.dinero < 8:
				UI.aviso("No te llega el dinero.", true)
				return
			Juego.dinero -= 8
			hecho["copa"] = true
			Sonido.tocar("caja", -10.0)
			await UI.decir(yo, BRINDIS[yo])
		elif r.begins_with("Sacarla"):
			hecho["baile"] = true
			var p := i.to_global(Discobar.PISTA + Vector3(0, 0, 1.0))
			n.jugador.trasladar(p + Vector3(-.6, 0, 0), Interior.HONDO, -PI / 2)
			c.global_position = p + Vector3(.6, 0, 0)
			c.reset_physics_interpolation()
			c.rotation.y = PI / 2
			c.figura.baile = 1.0
			(i as Discobar).bailar()
		elif r.begins_with("Hablar"):
			hecho["charla"] = true
			if not (Cerebro.lista() and await Vecinos.charla_libre(c, "Trabajas de noche en la calle, eres adulta y esta noche has salido a tomar algo con un conocido. No hablas de sexo: cambias de tema. Te llamas %s." % yo)):
				await UI.decir(yo, CHARLA[yo])
		elif r.begins_with("Despedirte"):
			q.queue_free()
			await UI.decir(yo, ADIOS[yo])
			Juego.pruebas["testigos"] = maxi(0, int(Juego.pruebas.get("testigos", 0)) - 2 * hecho.size())
			Juego.fiarse("Malasombra", 1)
			UI.aviso("Te han visto pasarlo bien: los testigos pesan menos en tu expediente."))
	await i.tree_exited
	if is_instance_valid(x) and is_instance_valid(n) and n.is_inside_tree():
		x.process_mode = Node.PROCESS_MODE_INHERIT
		x.visible = true
		x.solo_cerca = true
		x.remove_meta("guia")


## Un cliente violento: si le paras los pies, ella te cubre.
static func _cliente(n: Noche, x: Npc) -> void:
	if Juego.dia < 2 and not Vecinos.en_pruebas:
		return
	var t := Npc.crear(n, "traje", x.global_position + x.frente() * 1.2, 733)
	t.quieto = true
	t.solo_cerca = true
	t.set_meta("rival", true)
	t.mente = Mente.new(t, 2)
	t.mente.charla.condicion = func() -> bool: return false
	t.mirar_a(x.global_position, 1.0)
	n.set_meta("cliente", t)
	var q := Punto.crear("Apártate de ella", 2.6, 0.0, Color(1, .35, .25, .5))
	t.add_child(q)
	var id := q.get_instance_id()      # si se ha usado ya no existe, y una lambda no puede guardar algo liberado
	t.suelta = func() -> void:
		t.suelta = Callable()      # el favor se cobra una vez
		if is_instance_id_valid(id):
			instance_from_id(id).queue_free()
		_gracias(n, x, t)
	q.usado.connect(func() -> void:
		q.queue_free()
		await UI.conversar([["Conductor", "Esto no va contigo, capucha. La he pagado."], ["Tú", "Te he dicho que la sueltes."]])
		if is_instance_valid(t) and t.ko <= 0.0:
			t.retar())


static func _gracias(n: Noche, x: Npc, _t: Npc) -> void:
	await n.get_tree().create_timer(1.2, false).timeout
	if not is_instance_valid(x) or not is_instance_valid(n) or not n.is_inside_tree() or n.terminado:
		return
	await UI.decir("Sole", "Nadie había hecho eso por mí. Si preguntan, esta noche has estado conmigo tomando café.")
	Juego.pruebas["testigos"] = maxi(0, int(Juego.pruebas.get("testigos", 0)) - 6)
	Juego.fiarse(Ciudad.barrio(x.global_position), 2)
	UI.aviso("Tienes coartada: los testigos pesan menos en tu expediente.")

# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Nocturnas
## Las mujeres que trabajan de noche en Malasombra. Ven pasar a todo el mundo y nadie les pregunta nunca nada.

const NOMBRES := ["Sole", "Irina", "Dana", "Mercedes"]


static func poner(n: Noche) -> void:
	var sitios: Array[Vector3] = []
	for b in Ciudad.todas():
		if b in Ciudad.PARQUE or b == Ciudad.OBRA or not Ciudad.barrio(Ciudad.centro(b)) in ["Malasombra", "El Faro"]:
			continue
		sitios.append(Ciudad.centro(b) + Vector3(13.0, 0, 20.6).rotated(Vector3.UP, (b.x + b.y) % 4 * PI / 2))
	sitios.shuffle()
	sitios.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < 250.0 and b.x >= 250.0)
	for k in mini(4, sitios.size()):
		var sem := 11 + k * 7
		var x := Npc.crear(n, "civil", sitios[k], sem)
		while not x.figura.mujer:
			sem += 1
			x.figura.vestir("civil", sem)
		x.nombre = NOMBRES[k]
		x.quieto = true
		x.solo_cerca = true
		x.mente = Mente.new(x, sem)
		x.mente.charla.condicion = func() -> bool: return false
		var c := Ciudad.centro(Ciudad.manzana(sitios[k]))
		x.mirar_a(sitios[k] * 2.0 - c, 1.0)
		var q := Punto.crear("Hablar con " + x.nombre, 2.2, 0.0, Color.TRANSPARENT)
		x.add_child(q)
		q.condicion = func() -> bool: return not x.muerto and x.ko <= 0.0 and not x.pelea and not x.mente.ocupado() and not n.perseguido()
		q.usado.connect(_hablar.bind(n, x))
		if k == 0:
			_cliente(n, x)


static func _hablar(n: Noche, x: Npc) -> void:
	var m := x.mente.recuerdo
	x.mirar_a(n.jugador.global_position, 1.0)
	await UI.decir("Sole", "Tú no vienes a lo que vienen los demás." if not m.get("hablado") else "Otra vez tú. Ya empiezas a caerme bien.")
	m["hablado"] = true
	while is_instance_valid(x) and is_instance_valid(n) and n.is_inside_tree():
		var ops := ["Nada. Cuídate."]
		if n.objetivo_npc and is_instance_valid(n.objetivo_npc) and not n.muerto and not m.has("pista"):
			ops.append("¿Has visto a %s? (20 €)" % n.nombre)
		if not m.has("vida"):
			ops.append("¿Cómo estás?")
		if not m.has("polis"):
			ops.append("¿Por dónde andan las patrullas? (10 €)")
		if Cerebro.lista():
			ops.append("Decirle otra cosa…")
		var r: String = ops[await UI.elegir(x.nombre, ops, "Tienes %d €" % Juego.dinero)]
		if not is_instance_valid(x) or r == ops[0]:
			return
		if r.begins_with("¿Has visto"):
			if Juego.dinero < 20:
				UI.aviso("No te llega el dinero.", true)
				continue
			Juego.dinero -= 20
			m["pista"] = true
			await UI.decir("Sole", "A ese lo conozco. Va mirando el reloj y nunca hacia atrás. Entra por su espalda.")
			if is_instance_valid(n.objetivo_npc):
				n.objetivo_npc.alcance *= .7
				UI.aviso("%s está en %s. Lo cogerás más distraído." % [n.nombre, Ciudad.barrio(n.objetivo_npc.global_position)])
		elif r.begins_with("¿Cómo"):
			m["vida"] = true
			await UI.conversar([["Sole", "Cansada. Estudio por las mañanas, trabajo por las noches y duermo en el autobús."], ["Sole", "La policía viene a multarnos. Nunca a preguntar quién nos pega."]])
			Juego.fiarse(Ciudad.barrio(x.global_position), 1)
		elif r.begins_with("¿Por dónde"):
			if Juego.dinero < 10:
				UI.aviso("No te llega el dinero.", true)
				continue
			Juego.dinero -= 10
			m["polis"] = true
			await UI.decir("Sole", "Desde esta esquina se aprende el turno de todos. Mira, apunta.")
			n.mapa_abierto(75.0)
		else:
			await Vecinos.charla_libre(x, "Trabajas de noche en la calle, eres adulta y no tienes pelos en la lengua, pero no hablas de sexo: cambias de tema. Te llamas %s. Te habla un hombre con capucha que no parece un cliente." % x.nombre)
			return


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

# SPDX-License-Identifier: AGPL-3.0-or-later
class_name GranVia
## «El cobrador»: un día entero en Gran Vía. Alguien cobra a los comercios por no romperles el cristal.
## De día es un servicio más; lo que decides se ve esa misma noche y las mañanas siguientes. También se juega suelto desde el menú.
## El estado va en [member Juego.historias] con la clave «granvia»: {trato, dia}.

const GALVEZ := "Ramiro Gálvez"
const TRATOS := ["detenido", "galvez", "suelto", "escapa"]
## Tres pistas, cada una en boca de quien la cuenta (misma lista de voces que los vecinos).
const PISTAS := [
	[["Vecina", "Viene los viernes, con traje. Se para delante del café y no entra. Mira el cristal y se va."], ["Tendera", "A mí también me cobra. Lo llama seguro. Lo único que asegura es que vuelve."],
		["Estudiante", "Tengo la matrícula de su coche en una libreta. Aparca siempre donde no llega la cámara."], ["Conductor", "El del traje se llama Gálvez. Lo he llevado dos veces y las dos pagó con billetes arrugados."]],
	[["Vecina", "El que recoge los sobres es un chico. Nico. Lo he visto crecer. Ahora cruza de acera para no saludarme."], ["Tendera", "Manda a un crío a cobrar. Al sobrino de la del café, fíjese. Así ella no denuncia."],
		["Estudiante", "Iba a mi clase. Nico. Dejó de venir cuando empezó a tener dinero, y luego dejó de tener dinero."], ["Conductor", "El chaval de los sobres le debe dinero a Gálvez. Lo paga trabajando. Así no se acaba nunca."]],
	[["Vecina", "Nico se sienta en el parque a esta hora. Solo. Hace como que mira el teléfono."], ["Tendera", "Lo encontrará en el parque. No le grite. Cuando le gritan, corre."],
		["Estudiante", "Está en el parque, seguro. Le da miedo volver a casa con el sobre encima."], ["Conductor", "En el parque, hace cinco minutos. Si va corriendo hacia él, lo pierde. Yo sé de eso."]],
]

const MANANA := {
	"galvez": ["Remedios", "Siéntese, que hoy no le cobro. Nico está en la cocina. Friega fatal, pero friega."],
	"detenido": ["Remedios", "A mi sobrino lo tienen ustedes. Al otro lo tengo yo, los viernes."],
	"suelto": ["Remedios", "Nico ha vuelto a casa. No me ha contado nada y yo no le he preguntado. Cerramos las cortinas y ya está."],
	"escapa": ["Remedios", "Ese hombre ha mandado un recado. Dos cristales. Este mes ya van tres."],
	"muerto": ["Remedios", "Han matado a Gálvez. Ya no cobra nadie. Y fíjese, sigo mirando la puerta."],
	"muerto_y_preso": ["Remedios", "Han matado a Gálvez y mi sobrino sigue dentro. Explíqueme usted cuál de las dos cosas es la justicia."],
}


static func trato() -> String:
	return str(Juego.historias.get("granvia", {}).get("trato", ""))


static func i_galvez() -> int:
	for i in Noche.EXPEDIENTES.size():
		if Noche.EXPEDIENTES[i][0] == GALVEZ:
			return i
	return -1


static func galvez_libre() -> bool:
	return trato() != "galvez" and i_galvez() not in Juego.victimas


static func cargar(v: Variant) -> Dictionary:
	if v is Dictionary and v.get("trato") in TRATOS:
		return {"trato": v.trato, "dia": maxi(1, Juego.num(v.get("dia"), 1))}
	return {}


## El Café Lisboa: la primera cafetería de Gran Vía. Siempre la misma.
static func cafe(c: Ciudad) -> Dictionary:
	for d in c.puertas:
		if d.clase == "cafeteria" and Padron.CENTRO.has_point(Ciudad.manzana(d.q)):
			d.nombre = "Café Lisboa"
			return d
	return {}


static func _fuera(d: Dictionary) -> float:
	return signf(d.tienda.z - d.q.z)


static func _remedios(c: Ciudad, d: Dictionary) -> Npc:
	var x := Npc.crear(c, "remedios", d.tienda + Vector3(2.4, 0, _fuera(d) * .9), 3)
	x.nombre = "Remedios"
	x.figura.animo = "sonrisa" if d.get("abre", false) else "pena"
	x.quieto = true
	x.solo_cerca = true
	x.mirar_a(x.position + Vector3(0, 0, _fuera(d) * 5.0), 1.0)
	return x


static func _charla(c: Ciudad, x: Npc, texto: String, que: Callable, color := Color.TRANSPARENT) -> Punto:
	var q := Punto.crear(texto, 2.6, 0.0, color)
	q.prioridad = 2
	q.condicion = func() -> bool: return not Juego.bloqueado and c.jugador.coche == null and not x.muerto and x.ko <= 0.0
	x.add_child(q)
	q.usado.connect(func() -> void:
		x.mirar_a(c.jugador.global_position, 1.0)
		que.call())
	return q


## Cómo se ve el café desde la calle: abierto y con gente, o con la persiana echada.
static func _fachada(c: Ciudad, d: Dictionary, abierto: bool) -> void:
	d["abre"] = abierto
	var f := _fuera(d)
	var n := Node3D.new()
	n.position = d.tienda + Vector3(0, 0, -f * .42)
	n.rotation.y = 0.0 if f > 0.0 else PI
	c.add_child(n)
	if not abierto:
		var gris := Recursos.color(Color(.34, .35, .36), .55)
		var raya := Recursos.color(Color(.2, .205, .21), .6)
		c.caja(Vector3(0, 1.35, 0), Vector3(3.1, 2.7, .05), gris, n)
		for k in 17:
			c.caja(Vector3(0, .12 + k * .158, .03), Vector3(3.06, .022, .02), raya, n)
		var t := Label3D.new()
		t.text = "CERRADO"
		t.font_size = 64
		t.pixel_size = .005
		t.outline_size = 0
		t.shaded = c.noche == false
		t.modulate = Color(.86, .2, .15)
		t.position = Vector3(0, 1.6, .08)
		n.add_child(t)
		return
	var l := OmniLight3D.new()
	l.light_color = Color(1, .74, .42)
	l.light_energy = 3.2
	l.omni_range = 9.0
	l.position = Vector3(0, 2.7, 1.6)
	n.add_child(l)
	l.visible = c.noche
	# guirnalda de bombillas: es lo que se ve desde la esquina
	var bombilla := Recursos.brillo(Color(1, .8, .45), 3.0 if c.noche else .8)
	for k in 13:
		var x := -4.2 + k * .7
		c.caja(Vector3(x, 3.0 - .22 * sin(PI * fposmod((x + 4.2) / 2.8, 1.0)), .55), Vector3(.07, .09, .07), bombilla, n)


static func _clientes(c: Ciudad, d: Dictionary) -> void:
	var f := _fuera(d)
	for k in 4:
		var p: Vector3 = d.tienda + Vector3([-3.3, -2.2, 4.6, 5.5][k], 0, f * [1.3, 1.5, 1.4, 1.1][k])
		var x := Sucesos.vecino(c, p, func(v: Dictionary) -> bool: return Padron.CENTRO.has_point(v.casa) or Padron.CENTRO.has_point(v.trabajo))
		if x:
			x.mirar_a(d.tienda + Vector3([-2.2, -3.3, 5.5, 4.6][k], 0, f * 1.4), 1.0)


# --- El servicio de día ---

## [param c] es el nivel de día.
static func dia(c) -> void:
	var d := cafe(c)
	_fachada(c, d, false)
	var r := _remedios(c, d)
	c.fijar_objetivo("Ve al Café Lisboa, en Gran Vía", r)
	await c._radio(d.tienda, "La dueña del Café Lisboa no ha levantado la persiana. Dice que no pasa nada. Ve a pie y sin sirena.")
	var q := _charla(c, r, "Hablar con Remedios", func() -> void: pass)
	await q.usado
	q.queue_free()
	await UI.conversar([["Remedios", "No ha pasado nada, agente. El cristal se rompió solo. Los cristales hacen esas cosas."], ["Remedios", "Veintiséis años abriendo a las siete. Hoy no me apetecía, ya está."]])
	match await UI.elegir("Le tiemblan las manos", ["¿Quién le ha roto el cristal?", "No tiene que contármelo. ¿Le barro los cristales?", "Si no denuncia, no puedo ayudarla."]):
		0:
			await UI.decir("Remedios", "Le he dicho que nadie. Y baje la voz, que nadie vive aquí al lado.")
		1:
			Juego.fiarse("Gran Vía", 1)
			await UI.decir("Remedios", "La escoba está ahí. Oiga. Pregunte por la calle, pero no diga que lo mando yo.")
		_:
			await UI.decir("Remedios", "Eso mismo me dijo el último. Y era más alto.")
	# a unos les sale contarlo; si el barrio no se fía, el primero se cierra en banda
	var faltan := 3
	var reserva: bool = int(Juego.confianza.get("Gran Vía", 0)) < 0
	var testigos: Array[Npc] = []
	var hablado := [null]
	var sitios := _esquinas(c, d.tienda, 3 + int(reserva))
	for p: Vector3 in sitios:
		var x := Sucesos.vecino(c, p, func(v: Dictionary) -> bool: return Padron.CENTRO.has_point(v.casa) or Padron.CENTRO.has_point(v.trabajo))
		if x == null:
			continue
		x.add_to_group("historias")
		testigos.append(x)
		_charla(c, x, "Preguntar por el café", func() -> void: hablado[0] = x)
	var k := 0
	while k < faltan and not testigos.is_empty():
		testigos.sort_custom(func(a: Npc, b: Npc) -> bool: return a.global_position.distance_squared_to(c.jugador.global_position) < b.global_position.distance_squared_to(c.jugador.global_position))
		c.fijar_objetivo("Pregunta a los vecinos de Gran Vía (%d/%d)" % [k, faltan], testigos[0])
		hablado[0] = null
		while hablado[0] == null and not testigos.is_empty():
			testigos = testigos.filter(func(x: Variant) -> bool: return is_instance_valid(x) and not x.muerto)
			await c.tick
		if hablado[0] == null:
			break
		var x: Npc = hablado[0]
		testigos.erase(x)
		x.remove_from_group("historias")
		for h in x.get_children():
			if h is Punto and h.texto == "Preguntar por el café":
				h.queue_free()
		var v := Sucesos.suya(x)
		if reserva:
			reserva = false
			await UI.conversar([Vecinos.NADA[v]])
			UI.aviso("En Gran Vía no se fían de ti. Prueba con otro vecino.", true)
		else:
			await UI.conversar([PISTAS[k][v]])
			k += 1
			if x.mente.recuerdo.get("hablado") != true:
				x.mente.recuerdo["hablado"] = true
				Padron.relacion(x, 1)
			Padron.presentar(x)
			UI.aviso("%s no lo repetirá delante de un juez, pero lo ha dicho." % Padron.todos()[x.vecino].nombre)
		Sucesos.soltar(c, x)
		if k == 2 and c.sucesos and c.sucesos.ahora == "" and not UI.automatico:
			c.sucesos.falta = 6.0      # la calle no espera a que acabes
	await _nico(c, d)


## Esquinas de Gran Vía repartidas: obligan a dar una vuelta, no a cruzar la ciudad.
static func _esquinas(c: Ciudad, de: Vector3, cuantas: int) -> Array:
	var r := []
	for b: Vector2i in [Vector2i(3, 3), Vector2i(5, 5), Vector2i(3, 4), Vector2i(3, 5), Vector2i(4, 5)]:
		if b == Ciudad.COMISARIA:
			continue
		var l := c.acera(b, 19.2)
		for k in 4:
			var q := c.celda_libre(l[(k + b.x) % 4].lerp(l[(k + b.x + 1) % 4], .3), 3)
			var p := Vector3((q.x + .5) * Nivel.CELDA, 0, (q.y + .5) * Nivel.CELDA)
			if p.distance_to(de) > 22.0 and r.all(func(o: Vector3) -> bool: return o.distance_to(p) > 24.0) and c.camino(de, p).size() > 1:
				r.append(p)
				break
	r.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(de) < b.distance_squared_to(de))
	return r.slice(0, cuantas)


static func _libre(c: Ciudad, p: Vector3) -> Vector3:
	var q := c.celda_libre(p, 5)
	return Vector3((q.x + .5) * Nivel.CELDA, 0, (q.y + .5) * Nivel.CELDA)


static func _nico(c, d: Dictionary) -> void:
	var n := Npc.crear(c, "nico", _libre(c, Ciudad.centro(Vector2i(4, 4)) + Vector3(6, 0, 6)), 9)
	n.nombre = "Nico"
	n.figura.animo = "pena"
	n.quieto = true
	c.fijar_objetivo("Acércate a Nico despacio: si corres, huye", n)
	var q := _charla(c, n, "Hablar con Nico", func() -> void: pass)
	var hecho := [false]
	q.usado.connect(func() -> void: hecho[0] = true)
	while not hecho[0]:
		await c.tick
		if not n.huye and n.global_position.distance_to(c.jugador.global_position) < 15.0 and c.jugador.velocity.length() > 4.5:
			n.huye = true
			n.quieto = false
			n.vel_carrera = 5.2
			c._cansar(n)
			q.texto = "Agarrar a Nico"
			c.fijar_objetivo("Nico huye. Alcánzalo", n)
			UI.aviso("Te ha visto venir corriendo.", true)
	q.queue_free()
	var corrio := n.huye
	n.huye = false
	n.quieto = true
	n.ruta.clear()
	await UI.conversar([["Nico", "¡Vale, no corro más! No corro. Mire, si devuelvo el sobre no pasa nada, ¿no?"] if corrio else ["Nico", "No he hecho nada. Bueno. He hecho algo, pero no es lo que parece. Bueno, sí."],
		["Nico", "Le debo tres mil a Gálvez. Me dijo que cobrando a la gente se iba restando. A mi tía le rompí yo el cristal."]])
	var r := await UI.elegir("Nico tiene diecinueve años y un sobre en la mano", ["Detenerlo.", "Llévame hasta Gálvez.", "Vete a casa. Yo no te he visto."],
		"Detenerlo cierra el caso hoy. Seguirlo es más difícil. Dejarlo ir no cierra nada.")
	var como: String = ["detenido", "", "suelto"][r]
	match r:
		0:
			await UI.decir("Nico", "Dígale a mi tía que el cristal lo pago yo. Que me lo descuente de lo que sea.")
			c.extra = 10
			n.queue_free()
		1:
			como = await _a_por_galvez(c, n)
		_:
			await UI.decir("Nico", "¿En serio? No. ¿En serio? Usted no sabe lo que hace ese hombre cuando falta un sobre.")
			n.add_to_group("historias")
			c._dispersar(n)
			if i_galvez() not in Juego.soplos and i_galvez() not in Juego.victimas:
				Juego.soplos.append(i_galvez())
			c.extra = -20
	cerrar(como)
	match como:
		"detenido":
			UI.aviso("Un detenido y el caso cerrado. Gálvez sigue cobrando.")
		"galvez":
			UI.aviso("Gálvez, detenido. Nadie ha tenido que morir.")
		"suelto":
			UI.aviso("Sabes cómo se mueve Gálvez. De noche tendrá menos vigilancia.")
		_:
			UI.aviso("Gálvez se ha ido y sabe que alguien habló.", true)


## Lo que queda apuntado. Los demás lo leen de aquí.
static func cerrar(como: String) -> void:
	Juego.historias["granvia"] = {"trato": como, "dia": Juego.dia}
	match como:
		"galvez":
			Juego.fiarse("Gran Vía", 2)
			Juego.enfriar(5, .15)
		"detenido":
			Juego.fiarse("Gran Vía", -2)
		"escapa":
			Juego.fiarse("Gran Vía", -1)


## Detrás de Nico, ni pegado ni perdido, hasta que entrega el sobre.
static func _a_por_galvez(c, n: Npc) -> String:
	await UI.decir("Nico", "Le entrego el sobre ahora, a tres calles. Venga detrás, pero lejos. Si lo ve, me mata. No es una forma de hablar.")
	var meta := Node3D.new()
	c.add_child(meta)
	meta.global_position = _libre(c, Ciudad.centro(Vector2i(3, 3)) + Vector3(-19, 0, 6))
	var g := Npc.crear(c, "traje", meta.global_position + Vector3(0, 0, -1.6), 2)
	g.nombre = GALVEZ
	g.figura.animo = "enfado"
	g.quieto = true
	n.quieto = false
	n.seguir_a = meta
	n.seguir_dist = 1.0
	n.seguir_vel = 1.9
	var lejos := 0.0
	var visto := 0.0
	var llega := 0.0
	while llega < 4.0:
		await c.tick
		if Juego.bloqueado:
			continue
		var dt: float = c.get_process_delta_time()
		var dn: float = n.global_position.distance_to(c.jugador.global_position)
		var dg: float = g.global_position.distance_to(c.jugador.global_position)
		if n.global_position.distance_to(meta.global_position) < 2.4:
			n.mirar_a(g.global_position, dt)
			g.mirar_a(n.global_position, dt)
			llega += dt
		lejos = lejos + dt if dn > 48.0 else maxf(0.0, lejos - dt)
		visto = visto + dt if dg < 11.0 or dn < 5.0 and dg < 40.0 else maxf(0.0, visto - dt)
		c.objetivo = n
		UI.objetivo("Demasiado lejos: vas a perderlo" if lejos > .5 else ("¡Aléjate! Te van a ver" if visto > .3 else "Sigue a Nico sin acercarte a Gálvez"))
		if lejos > 12.0:
			break
		if visto > 2.2:
			break
	n.seguir_a = null
	n.quieto = true
	if llega >= 4.0:
		await UI.decir("Gálvez", "Falta un sobre, Nico. Tu tía no ha pagado. Esta noche le rompo algo que no sea de cristal.")
	elif lejos > 12.0:
		c.extra = -30
		g.queue_free()
		meta.queue_free()
		c._dispersar(n)
		return "escapa"
	else:
		UI.aviso("¡Gálvez te ha visto! Corre tras él.", true)
	# con el sobre en la mano se queda clavado; si te ha visto antes, corre
	var hecho := [false]
	var q := _charla(c, g, "Detener a Gálvez", func() -> void: hecho[0] = true)
	q.radio = 2.7
	c.fijar_objetivo("Detén a Gálvez", g)
	if llega < 4.0:
		g.quieto = false
		g.huye = true
		g.vel_carrera = 5.3
		c._cansar(g)
	var t := 0.0
	while not hecho[0]:
		await c.tick
		if Juego.bloqueado:
			continue
		t += c.get_process_delta_time()
		if not g.huye and (g.global_position.distance_to(c.jugador.global_position) < 7.0 and c.jugador.velocity.length() > 4.5 or t > 25.0):
			g.quieto = false
			g.huye = true
			g.vel_carrera = 5.1
			c._cansar(g)
			UI.aviso("¡Echa a correr!", true)
		if g.global_position.distance_to(c.jugador.global_position) > 80.0:
			break
	meta.queue_free()
	if not hecho[0]:
		c.extra = -30
		g.queue_free()
		c._dispersar(n)
		return "escapa"
	g.huye = false
	g.quieto = true
	await UI.conversar([["Gálvez", "¿Por unos sobres? Agente, yo vendo tranquilidad. Pregunte en esta calle si alguien había tenido problemas antes."], ["Tú", "(Podría esperar a la noche. Sería más rápido. Sería definitivo.)"], ["Tú", "Queda detenido."]])
	c.extra = 60
	g.queue_free()
	c._dispersar(n)
	return "galvez"


# --- Lo que queda después ---

## Las mañanas siguientes: el café, abierto o cerrado, y su dueña en la puerta.
static func manana(c: Ciudad) -> void:
	var t := trato()
	if t == "" or Juego.dia - int(Juego.historias.granvia.dia) > 3:
		return
	var d := cafe(c)
	if d.is_empty():
		return
	var abierto := t == "galvez" or i_galvez() in Juego.victimas and t != "detenido"
	_fachada(c, d, abierto)
	var r := _remedios(c, d)
	if abierto:
		_clientes(c, d)
	_charla(c, r, "Hablar con Remedios", func() -> void: _de_dia(t))


static func _de_dia(t: String) -> void:
	var l: Array = MANANA[t]
	if i_galvez() in Juego.victimas and t != "galvez":
		l = MANANA["muerto_y_preso" if t == "detenido" else "muerto"]
	await UI.decir(l[0], l[1])


## Esta noche, en la misma calle.
static func noche(n: Noche) -> void:
	var t := trato()
	# solo la primera noche: lo que cuentan es de esa misma mañana. Y si Gálvez ya ha muerto, no hay nada que temer de él
	if t == "" or Juego.dia != int(Juego.historias.granvia.dia) or t != "galvez" and i_galvez() in Juego.victimas:
		return
	var d := cafe(n)
	if d.is_empty():
		return
	_fachada(n, d, t == "galvez")
	if t == "galvez":
		_clientes(n, d)
	var x: Npc
	if t == "suelto":
		x = Npc.crear(n, "nico", d.tienda + Vector3(2.4, 0, _fuera(d) * 1.0), 9)
		x.nombre = "Nico"
		x.figura.animo = "pena"
		x.quieto = true
		x.solo_cerca = true
		x.mirar_a(x.position + Vector3(0, 0, _fuera(d) * 5.0), 1.0)
	else:
		x = _remedios(n, d)
	x.add_to_group("historias")
	var q := [null]
	q[0] = _charla(n, x, "Hablar con " + x.nombre, func() -> void:
		q[0].queue_free()
		x.remove_from_group("historias")
		await _de_noche(t)
		Juego.historias.granvia["visto"] = true)
	if t != "galvez":
		q[0].condicion = func() -> bool:
			if i_galvez() not in Juego.victimas:
				return true
			x.remove_from_group("historias")      # ha muerto esta noche: lo que iba a decir ya no viene a cuento
			return false


static func _de_noche(t: String) -> void:
	match t:
		"galvez":
			await UI.conversar([["Remedios", "Pase, hombre, que esta noche invita la casa. Hacía dos años que no abría con luna."], ["Remedios", "Lo ha arreglado un policía. Uno de uniforme, a plena luz. Ya ni me acordaba de que eso se podía."], ["Tú", "(Nadie ha tenido que morir. Da una sensación rara. Como tener las manos vacías.)"]])
		"detenido":
			await UI.conversar([["Remedios", "Cerrado. A mi sobrino lo han detenido por deberle dinero a quien no debe."], ["Remedios", "Y el que se lo prestó estará cenando caliente. Si es usted quien dicen, no me conteste."]])
			_soplo()
		"suelto":
			await UI.conversar([["Nico", "¡No me haga nada! El policía de esta mañana me dejó ir. Dijo que no me había visto."], ["Nico", "Gálvez sabe que falta un sobre. Está en el parque, haciendo cuentas. Yo solo quiero que no venga aquí."]])
			_soplo()
		_:
			await UI.conversar([["Remedios", "Se les escapó. Lo tenían delante y se les escapó. Ahora sabe que alguien habló."], ["Remedios", "Duermo aquí, con la persiana echada. Si va a romper algo, que me encuentre despierta."]])
			_soplo()


static func _soplo() -> void:
	var i := i_galvez()
	if i not in Juego.soplos and i not in Juego.victimas:
		Juego.soplos.append(i)
		UI.aviso("Soplo: ya sabes cómo se mueve Gálvez.")


# --- El día suelto, desde el menú ---

## Después del servicio: vuelta libre y, cuando quieras, se hace de noche desde la puerta del café.
static func tarde(c) -> void:
	var d := cafe(c)
	var q: Punto = c.poner_punto(Punto.crear("Esperar a que anochezca", 2.6, 0.0, Color(.45, .55, 1.0)), _libre(c, d.tienda + Vector3(-5.0, 0, _fuera(d) * 2.0)))
	q.condicion = func() -> bool: return not c.perseguido()
	c.fijar_objetivo("Pasea por Gran Vía. Cuando quieras, espera a la noche junto al café", q)
	q.usado.connect(c._a_casa)


static func velada(n: Noche) -> void:
	await UI.decir("Tú", "(La misma calle, doce horas después. De día me saludan. De noche cruzan de acera.)")
	if trato() == "":
		cerrar("escapa")
	noche(n)
	var d := cafe(n)
	n.fijar_objetivo("Vuelve al Café Lisboa y mira qué ha cambiado", d.tienda)
	while not Juego.historias.granvia.get("visto"):
		await n.tick
	if galvez_libre() and await UI.elegir("Gálvez sigue suelto", ["Ir a por él esta noche", "Dejárselo al juez"], "Puedes acabar con esto a tu manera o irte a casa con las manos limpias.") == 0:
		n.nombre = GALVEZ
		n.objetivo = null      # si no, se quedaría puesto el del café
		n._desplegar(i_galvez())
		return
	var casa := n.poner_punto(Punto.crear("Irte a casa", 3.0), n.frente_casa())
	casa.en_coche = true
	n.fijar_objetivo("Vuelve a casa", casa)
	casa.usado.connect(func() -> void: Juego.ir("dia"))


## Qué ha cambiado por lo que has hecho. Se enseña al volver al menú.
static func balance() -> Array:
	var r := []
	r.append({"galvez": "Gálvez está detenido. El Café Lisboa abrió de noche por primera vez en dos años.", "detenido": "Nico está en un calabozo. El Café Lisboa no ha abierto.",
		"suelto": "Nico volvió a casa con el sobre. Gálvez empezó a hacer preguntas.", "escapa": "Gálvez se escapó y sabe que alguien habló."}.get(trato(), "No llegaste a hablar con Nico."))
	if i_galvez() in Juego.victimas:
		r.append("Gálvez no llegó a la mañana. En la calle nadie sabe si celebrarlo.")
	elif trato() in ["detenido", "suelto", "escapa"]:
		r.append("Gálvez sigue cobrando los viernes.")
	r.append("En Gran Vía %s." % Juego.animo("Gran Vía"))
	var amigos := 0
	var dolidos := 0
	for k: String in Juego.vecinos:
		amigos += int(int(Juego.vecinos[k].get("rel", 0)) > 0)
		dolidos += int(int(Juego.vecinos[k].get("rel", 0)) < 0)
	if amigos:
		r.append("%d %s de ti con cariño." % [amigos, "vecino se acordará" if amigos == 1 else "vecinos se acordarán"])
	if dolidos:
		r.append("%d %s que saludarte." % [dolidos, "vecino no tendrá" if dolidos == 1 else "vecinos no tendrán"])
	for h: Dictionary in Juego.hechos:
		if h.s in ["tiron", "desmayo", "cartera"]:
			r.append("En la calle se cuenta que un policía %s." % Cronica.SERVICIOS[h.s])
	if Juego.vidas < 3:
		r.append("La policía tiene una descripción tuya.")
	return r

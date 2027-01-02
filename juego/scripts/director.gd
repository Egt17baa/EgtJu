# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Director
## Decide qué toca hoy mirando lo que ya ha pasado: qué servicios salen y quién te busca por la calle.
## No inventa nada por su cuenta: lee la crónica, la confianza y la hora, y lo que se decide vuelve a la crónica.

# --- Servicios ---

const LUGAR := {"rescate": "Playa de Levante", "playa": "Playa de Levante", "senderista": "Valle", "aereo": "Valle", "busqueda": "Valle",
	"socorro": "Playa de Levante", "toallas": "Playa de Levante", "cepos": "Valle", "fogatas": "Valle"}


## Cuánto pega hoy un servicio. 1 es lo normal; 0, que hoy no tiene sentido.
static func puntuar(id: String, lluvia: bool) -> float:
	var p := 1.0
	var noche := Cronica.sonado([], Cronica.TOPE).filter(func(h: Dictionary) -> bool: return h.n and Cronica.edad(h) <= 2)
	match id:
		"escena", "testigos":      # sin crimen no hay escena
			p = 3.0 if noche.any(func(h: Dictionary) -> bool: return h.t in ["crimen", "caida"]) else .2
		"proteccion":
			p = 2.0 if noche.any(func(h: Dictionary) -> bool: return h.t == "asalto") else 1.0
		"paseo":      # cuando el barrio desconfía, tu jefe te manda a dar la cara
			p = 2.5 if Juego.confianza.values().any(func(c: Variant) -> bool: return int(c) < 0) else 1.0
		"patrulla", "control":
			p = 1.0 + 1.5 * _tension()
		"accidente", "herido":
			p = 2.5 if lluvia else 1.0
		"rescate", "playa", "socorro", "toallas":
			p = .25 if lluvia else 1.3
		"aereo", "busqueda":
			p = .5 if lluvia else 1.0
		"fogatas", "musico":      # lloviendo no arde nada ni hay quien toque en la calle
			p = .1 if lluvia else 1.0
		"averia":
			p = 2.0 if lluvia else 1.0
		"desahucio", "silencio":
			p = 1.5 if Juego.confianza.values().any(func(c: Variant) -> bool: return int(c) < 0) else 1.0
		"granvia":      # una vez, y mientras haya a quién perseguir
			p = 0.0 if Juego.dia < 2 or GranVia.trato() != "" or not GranVia.galvez_libre() else 6.0
		"multas":
			p = 1.0 - .7 * _tension()
	return p


static func _tension() -> float:
	return clampf(Juego.total_pruebas() / float(Juego.LIMITE_PRUEBAS), 0.0, 1.0)


## Escoge [param cuantos] sin repetir, con más posibilidades para lo que viene a cuento.
static func repartir(ids: Array, cuantos: int, lluvia: bool, azar: RandomNumberGenerator) -> Array:
	var quedan := ids.duplicate()
	var r := []
	while r.size() < cuantos and not quedan.is_empty():
		var total := 0.0
		for id: String in quedan:
			total += puntuar(id, lluvia)
		var x := azar.randf() * total
		var elegido: String = quedan[-1]
		for id: String in quedan:
			x -= puntuar(id, lluvia)
			if x <= 0.0:
				elegido = id
				break
		quedan.erase(elegido)
		r.append(elegido)
	return r


# --- Gente que te busca ---

## Quién es, cómo viste, dónde para y cuánto hay que esperar entre una escena y la siguiente.
const GENTE := {
	"vega": {"nombre": "Vega", "ropa": "civil", "semilla": 1, "barrio": "Gran Vía", "aviso": "Una periodista pregunta por ti en %s."},
	"leo": {"nombre": "Leo", "ropa": "leo", "semilla": 4, "barrio": "Malasombra", "aviso": "Un chaval merodea por %s. Hay pintura fresca en la pared."},
	"amparo": {"nombre": "Amparo", "ropa": "amparo", "semilla": 7, "barrio": "Gran Vía", "aviso": "Una mujer mayor espera a un policía en %s."},
}
const REY := "Julio Rey"


static func estado(quien: String) -> Dictionary:
	if not Juego.historias.get(quien) is Dictionary:
		Juego.historias[quien] = {"paso": 0, "desde": 2}
	return Juego.historias[quien]


static func rey_muerto() -> bool:
	return Juego.victimas.any(func(i: Variant) -> bool: return int(i) >= 0 and int(i) < Noche.EXPEDIENTES.size() and Noche.EXPEDIENTES[int(i)][0] == REY)


## Quién te busca hoy, o "". Uno al día: el que lleva más tiempo esperando o al que le acaba de pasar algo.
static func quien_toca() -> String:
	var mejor := ""
	var puntos := 0.0
	for q: String in GENTE:
		var e := estado(q)
		if int(e.paso) > 2 or Juego.dia < int(e.desde):
			continue
		if q == "amparo" and int(e.paso) == 0 and rey_muerto():
			continue      # ya no hay a quien denunciar
		var p := 1.0 + .5 * (Juego.dia - int(e.desde)) + .3 * int(e.paso)
		if q == "vega":
			if int(e.paso) == 0 and Juego.victimas.is_empty():
				continue      # aún no hay noticia
			p += 1.0
		elif q == "amparo" and rey_muerto():
			p += 2.0
		if p > puntos:
			puntos = p
			mejor = q
	return mejor


## La escena que toca: [lo que se dice, pregunta, opciones]. Depende de lo decidido antes y de lo que has hecho de noche.
static func escena(quien: String) -> Array:
	var e := estado(quien)
	match [quien, int(e.paso)]:
		["vega", 0]:
			return [[["Vega", "Vega, del Diario de la Ciudad. Llevo tres noches sin dormir por culpa de un muerto. Bueno, de varios."], ["Vega", "Una pregunta y me voy: ¿qué siente un policía cuando el asesino le hace el trabajo?"]],
				"¿Qué le dices a Vega?", ["Nadie me hace el trabajo. Lo detendré.", "Sin comentarios.", "A veces, alivio."]]
		["vega", 1]:
			return [[["Vega", "Tengo una foto. Movida, de noche, un tipo con capucha. Podría ser cualquiera."], ["Vega", "Podría ser usted, mire. Es broma. No se ha reído."]],
				"¿Qué haces con la foto?", ["Llévesela a la inspectora Duarte.", "No la publique todavía. Por favor.", "Le cambio la foto por otra historia: " + REY + "."]]
		["vega", 2]:
			if e.get("trato") == "rey":
				return [[["Vega", "Salió en portada. Cuatrocientos jubilados y un nombre en grande. Mi jefe me odia. Es un buen día."], ["Vega", "La foto sigue en mi cajón. No la he borrado. Tampoco la he vuelto a mirar."]],
					"¿Cómo te despides de ella?", ["Siga haciendo eso. Hace falta.", "Debería borrarla.", "¿Por qué la guarda?"]]
			if e.get("trato") == "calla":
				return [[["Vega", "No la publiqué. He estado pensando en por qué me lo pidió por favor."], ["Vega", "La gente que no tiene nada que perder no pide las cosas por favor."]],
					"¿Qué le contestas?", ["Protegía la investigación.", "Protegía a alguien.", "Publíquela si quiere."]]
			return [[["Vega", "Duarte tiene la foto en la pared. Ha puesto un hilo rojo y un signo de interrogación."], ["Vega", "Me dio las gracias. Hacía años que un policía no me daba las gracias."]],
				"¿Qué le contestas?", ["Hizo lo correcto.", "Ojalá sirva de algo.", "¿Se ve la cara?"]]
		["leo", 0]:
			return [[["Leo", "¡Eh, eh, que no es lo que parece! Vale, sí es lo que parece. Es una capucha. La pinta todo el mundo."], ["Leo", "¿Me va a detener por un dibujo? Ese tío hace más que ustedes."]],
				"Leo tiene quince años y las manos negras de pintura.", ["Te acompaño a casa.", "Dame el bote y vete.", "¿Sabes lo que le hace a la gente?"]]
		["leo", 1]:
			return [[["Leo", "Usted otra vez. Oiga, no mire ahora. Los del coche gris quieren que les lleve una mochila."], ["Leo", "Pagan bien. Y no me han dicho qué hay dentro, que es lo que peor suena."]],
				"¿Qué haces?", ["Hablar con tu madre, hoy mismo.", "Conozco a alguien que necesita ayuda en casa. Pagando." if int(estado("amparo").paso) > 0 else "Buscarte algo honrado. Pagando.", "No es asunto mío."]]
		["leo", 2]:
			if e.get("trato") == "solo":
				return [[["Leo", "Me puse una capucha. Salí a buscar a los del coche gris, como él. Duré cuatro minutos."], ["Leo", "Tres costillas. El médico dice que tuve suerte. ¿Usted cree que él tiene suerte o que no le duele?"]],
					"Leo se ríe y se arrepiente de reírse.", ["Le duele.", "No vuelvas a intentarlo.", "Lo siento. Debí ayudarte."]]
			return [[["Leo", "He pintado otra cosa. Venga, mire. Es mi calle, pero con las luces encendidas."], ["Leo", "La capucha la he tapado. No sé. Ya no me salía."]],
				"¿Qué le dices?", ["Es lo mejor que he visto en meses.", "¿Por qué la has tapado?", "Fírmalo. Que sepan que es tuyo."]]
		["amparo", 0]:
			return [[["Amparo", "Acérquese, agente, que esto no se cuenta a voces. Firmé un papel. Me dijo que era para arreglar el ascensor."], ["Amparo", "Era mi piso. Cuarenta y un años fregando ese suelo y lo firmé con un bolígrafo de propaganda."]],
				"El papel lleva el sello de %s." % REY, ["Lo denunciamos ahora mismo.", "Ese hombre ya tiene muchas denuncias.", "Yo me encargo de él."]]
		["amparo", 1]:
			if rey_muerto():
				return [[["Amparo", "Lo han matado. Me llamó mi hija, contenta. Yo no supe qué cara poner."], ["Amparo", "¿Sabe qué pasa ahora con mi piso? Nada. Los muertos no firman."]],
					"¿Qué le dices?", ["Lo siento. De verdad.", "Era un mal hombre.", "Hay otra manera. Busquemos los papeles."]]
			var recibos := ["Amparo", "Tengo los recibos de toda la vida en una caja de galletas. ¿Eso vale para algo?"]
			return [[["Amparo", "Ha venido un señor muy educado a decirme que retire la denuncia. Educado como una puerta que se cierra."], recibos] if e.get("trato") == "denuncia" else [recibos],
				"¿Qué haces con la caja?", ["Llevarla al juzgado.", "Dársela a la prensa.", "Guárdela. Lo arreglaré a mi manera."]]
		["amparo", 2]:
			if e.get("trato") == "papeles":
				return [[["Amparo", "Me han devuelto las llaves. Las mismas. Todavía abren raro, hay que levantar un poco la puerta."], ["Amparo", "Le he hecho rosquillas. No me diga que no puede aceptar regalos, que son de ayer."]],
					"Las llaves eran lo único que quería." if rey_muerto() else "Nadie ha tenido que morir para esto.", ["Coger una rosquilla.", "Cuídese, Amparo.", "Gracias a usted."]]
			return [[["Amparo", "Me voy con mi hija. Tiene un sofá. Dicen que es cómodo; lo dicen los que no duermen en él."], ["Amparo", "Usted quiso ayudarme, eso lo sé. Pero me quedé esperando la parte en que me ayudaba."]],
				"¿Qué le dices?", ["No decir nada.", "Lo intenté.", "Tiene razón."]]
	return []


## Lo que contesta y lo que cambia. Devuelve [frases, aviso].
static func decidir(quien: String, op: int, barrio: String) -> Array:
	var e := estado(quien)
	var paso := int(e.paso)
	e.paso = paso + 1
	e.desde = Juego.dia + 2
	match [quien, paso, op]:
		["vega", 0, 0]:
			Juego.fiarse(barrio, 1)
			return [[["Vega", "Lo apunto tal cual. Dentro de un año se lo leo en voz alta."]], "Tu promesa sale en el periódico. %s se fía más de ti." % barrio]
		["vega", 0, 1]:
			return [[["Vega", "Eso también es un comentario. Solo que más corto."]], ""]
		["vega", 0, 2]:
			Juego.sumar_prueba("testigos", 3)
			return [[["Vega", "Alivio. Vaya. No esperaba que lo dijera usted y no un vecino."]], "Vega no lo publica, pero no lo olvida."]
		["vega", 1, 0]:
			e.trato = "duarte"
			Juego.sumar_prueba("camaras", 5)
			Juego.fiarse(barrio, 1)
			return [[["Vega", "¿En serio? Pensé que me la quitaría de las manos. Me cae usted mejor que hace un minuto."]], "La foto llega a Duarte. Más pruebas, y más confianza en %s." % barrio]
		["vega", 1, 1]:
			e.trato = "calla"
			return [[["Vega", "Por favor. Hm. De acuerdo. Pero me debe una explicación, y yo cobro con intereses."]], "La foto se queda en un cajón."]
		["vega", 1, 2]:
			e.trato = "rey"
			if int(estado("amparo").paso) == 2 and not rey_muerto():
				estado("amparo").trato = "papeles"      # con el escándalo en portada, el juzgado se mueve
			Cronica.anotar("servicio", barrio, {"s": "prensa"})
			return [[["Vega", "Ese estafador... Llevo meses detrás de él y nadie quería hablar. Trato hecho."]], "Vega investigará a %s. La foto puede esperar." % REY]
		["vega", 2, _]:
			return _adios_vega(str(e.get("trato", "duarte")), op)
		["leo", 0, 0]:
			e.cerca = true
			Juego.fiarse(barrio, 1)
			return [[["Leo", "Como me vea mi madre bajar de un coche de policía, prefiero el calabozo."]], "En %s han visto cómo lo tratas." % barrio]
		["leo", 0, 1]:
			return [[["Leo", "Quédeselo. Era el negro. Me quedan todos los demás."]], ""]
		["leo", 0, 2]:
			e.cerca = true
			return [[["Leo", "Lo sé. Lo que no sé es por qué a nadie le da pena. Ni siquiera a mí."]], ""]
		["leo", 1, 0], ["leo", 1, 1]:
			e.trato = "ayuda"
			Juego.fiarse(barrio, 1)
			Cronica.anotar("servicio", barrio, {"s": "leo"})
			if op == 0:
				return [[["Leo", "Me va a matar. Pero ella avisa antes, eso sí."]], "El coche gris se va sin mochila."]
			return [[["Leo", "¿Trabajar? ¿Trabajar de trabajar? Bueno. Vale. Pero sin chaleco de esos."]], "El coche gris se va sin mochila."]
		["leo", 1, 2]:
			e.trato = "solo"
			return [[["Leo", "Ya. Tranquilo. Eso mismo dijeron los otros."]], "Leo se sube la capucha y se va."]
		["leo", 2, 0], ["leo", 2, 1], ["leo", 2, 2]:
			if e.get("trato") == "solo":
				Cronica.anotar("fallo", barrio, {"s": "leo"})
				return [[["Leo", "Ya. Bueno. Dígaselo si lo coge: que lo copia gente que no sabe."]], "Lo que haces de noche no se queda en la noche."]
			Juego.fiarse(barrio, 1)
			Juego.enfriar(4, .1)
			return [[["Leo", "No se ponga sentimental, que lleva uniforme."]], "%s habla bien de ti." % barrio]
		["amparo", 0, 0]:
			e.trato = "denuncia"
			Juego.fiarse(barrio, 1)
			return [[["Amparo", "Pues vamos. Espere, que me peino. A un juzgado no se va de cualquier manera."]], "Denuncia presentada contra %s." % REY]
		["amparo", 0, 1]:
			return [[["Amparo", "Muchas. Sí. Entonces será que le gustan."]], ""]
		["amparo", 0, 2]:
			var i := _rey()
			if i >= 0 and i not in Juego.victimas and i not in Juego.soplos:
				Juego.soplos.append(i)
			return [[["Amparo", "¿Encargarse cómo? No, no me lo diga. Tiene usted unos ojos muy cansados."]], "Sabes dónde encontrar a %s de noche." % REY]
		["amparo", 1, 0]:
			if rey_muerto():
				e.trato = "nada"
				return [[["Amparo", "Ya lo veo. Lo siente usted como si lo hubiera conocido."]], ""]
			e.trato = "papeles"
			return [[["Amparo", "Tenga. Las galletas ya no están, eso se lo digo antes de que mire."]], "Cuarenta y un años de recibos van camino del juzgado."]
		["amparo", 1, 1]:
			if rey_muerto():
				e.trato = "nada"
				return [[["Amparo", "Lo era. Y ahora es un muerto. Ninguna de las dos cosas me paga el alquiler."]], ""]
			e.trato = "papeles"
			return [[["Amparo", "¿A la prensa? ¿Con foto? Entonces sí que me peino."]], "Vega tendrá con qué escribir." if int(estado("vega").paso) > 0 else "Alguien en el Diario sabrá qué hacer con esto."]
		["amparo", 1, 2]:
			if rey_muerto():      # aún queda el camino largo
				e.trato = "papeles"
				return [[["Amparo", "Tengo una caja de galletas llena de recibos. Si eso es otra manera, es suya."]], "Cuarenta y un años de recibos van camino del juzgado."]
			e.trato = "nada"
			return [[["Amparo", "A su manera. Ya. Mi marido también decía eso, y luego llamábamos al fontanero."]], ""]
		["amparo", 2, _]:
			if e.get("trato") == "papeles":
				Juego.fiarse(barrio, 2)
				Juego.enfriar(6, .2)
				Cronica.anotar("servicio", barrio, {"s": "amparo"})
				return [[["Amparo", "Coja dos. Está usted en los huesos."]], "Amparo ha recuperado su casa. En %s lo sabe todo el mundo." % barrio]
			return [[["Amparo", "Cuídese, hijo. Alguien tendrá que hacerlo."]], "Amparo deja el barrio."]
	return [[], ""]


static func _adios_vega(trato: String, op: int) -> Array:
	match [trato, op]:
		["rey", 0]:
			Juego.enfriar(5, .15)
			return [[["Vega", "Eso pienso hacer. Y usted duerma, que tiene cara de trabajar de noche."]], "La prensa mira a otro lado. La investigación se enfría un poco."]
		["rey", 1]:
			Juego.sumar_prueba("testigos", 4)
			return [[["Vega", "Debería. Qué curioso que le importe."]], "Ahora Vega tiene una pregunta nueva."]
		["rey", 2]:
			return [[["Vega", "Por si un día necesito acordarme de que pude publicarla y no quise."]], ""]
		["calla", 0]:
			Juego.sumar_prueba("testigos", 3)
			return [[["Vega", "He hablado con Duarte. No sabía nada de ninguna foto. Así que la investigación, no."]], "Te ha pillado en una mentira. Lo apunta."]
		["calla", 1]:
			return [[["Vega", "Ya. Si algún día quiere contarlo bien, sabe dónde estoy. Yo no duermo."]], ""]
		["calla", 2]:
			Juego.sumar_prueba("camaras", 6)
			return [[["Vega", "Mañana, entonces. Página tres. Que cada uno mire la foto y vea a quien quiera."]], "La foto se publica."]
		[_, 2]:
			Juego.sumar_prueba("testigos", 2)
			return [[["Vega", "No. Solo los ojos. Duarte dice que con unos ojos ya se empieza."]], "Preguntar por la cara no ha sido buena idea."]
	return [[["Vega", "Servirá. Tarde, como casi todo, pero servirá."]], ""]


static func _rey() -> int:
	for i in Noche.EXPEDIENTES.size():
		if Noche.EXPEDIENTES[i][0] == REY:
			return i
	return -1


static func cargar(v: Variant) -> Dictionary:
	var r := {}
	if v is Dictionary:
		for q: String in GENTE:
			if v.get(q) is Dictionary:
				var d: Dictionary = v[q]
				r[q] = {"paso": clampi(Juego.num(d.get("paso"), 0), 0, 3), "desde": maxi(1, Juego.num(d.get("desde"), 2))}
				if d.get("trato") is String:
					r[q]["trato"] = d.trato
		var g := GranVia.cargar(v.get("granvia"))
		if not g.is_empty():
			r["granvia"] = g
	return r


# --- En la calle ---

## Coloca a quien toque en su barrio, en la acera más cercana al jugador. Es optativo: puedes irte a casa sin verlo.
static func sacar(c: Ciudad) -> Npc:
	var quien := quien_toca()
	if quien == "":
		return null
	var g: Dictionary = GENTE[quien]
	var aqui := c.jugador.global_position
	var mejor := Vector3.INF
	for b: Vector2i in Ciudad.todas():
		if Ciudad.barrio(Ciudad.centro(b)) != g.barrio or b in Ciudad.PARQUE or b in [Ciudad.COMISARIA, Ciudad.CASA, Ciudad.PUERTO, Ciudad.BOSQUE, Ciudad.OBRA]:
			continue
		for p: Vector3 in c.acera(b, 19.0):
			var q := c.celda_libre(p, 4)
			var s := Vector3((q.x + .5) * Nivel.CELDA, 0, (q.y + .5) * Nivel.CELDA)
			if s.distance_to(aqui) > 14.0 and s.distance_squared_to(aqui) < mejor.distance_squared_to(aqui):
				mejor = s
	if mejor == Vector3.INF:
		return null
	var n := Npc.crear(c, g.ropa, mejor, g.semilla)
	n.nombre = g.nombre
	n.quieto = true
	n.add_to_group("historias")
	var q := Punto.crear("Hablar con %s" % g.nombre if int(estado(quien).paso) > 0 else "Acercarte", 2.8, 0.0, Color(.72, .5, 1.0))
	q.prioridad = 2
	q.condicion = func() -> bool: return not Juego.bloqueado and c.jugador.coche == null and not n.muerto and n.ko <= 0.0
	n.add_child(q)
	q.usado.connect(func() -> void: _charla(c, n, q, quien))
	UI.aviso(g.aviso % g.barrio)
	return n


static func _charla(c: Ciudad, n: Npc, q: Punto, quien: String) -> void:
	if q.is_queued_for_deletion():
		return
	q.queue_free()
	n.remove_from_group("historias")
	n.mirar_a(c.jugador.global_position, 1.0)
	c.jugador.figura.rotation.y = n.rotation.y + PI
	var aqui: String = GENTE[quien].barrio
	var x := escena(quien)
	await UI.conversar(x[0])
	var r := decidir(quien, await UI.elegir(x[1], x[2]), aqui)
	if not r[0].is_empty():
		await UI.conversar(r[0])
	if r[1] != "":
		UI.aviso(r[1])
	Juego.pasar(.5)

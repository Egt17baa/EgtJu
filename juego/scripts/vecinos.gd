# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Vecinos
## Conversaciones con la gente de la calle: opinan, recuerdan, sueltan pistas y se forman una idea de ti.
## Con la IA puesta, habla ella; sin ella, frases escritas. En los dos casos funciona sin conexión y no envía nada a ningún sitio.

const OTRA_VOZ := {"Vecina": "Portera", "Tendera": "Panadera", "Estudiante": "Becario", "Conductor": "Taxista"}
const NOCHE_TEMAS := ["¿Ha visto pasar a alguien?", "¿Qué hace en la calle a estas horas?", "¿No le da miedo el Justiciero?", "Nada. Buenas noches."]
const NOCHE_HOLA := [["Vecina", "¿Qué quiere? Llevo las llaves en la mano, se lo aviso."], ["Tendera", "Está cerrado. Y yo también, a estas horas."], ["Estudiante", "Tío, qué susto. ¿Siempre te acercas así?"], ["Conductor", "No llevo suelto. Ni ganas de charla."]]
const NOCHE_OTRA := [["Vecina", "¿Otra vez usted? Me está poniendo nerviosa."], ["Tendera", "Ya le he dicho lo que sabía. Buenas noches."], ["Estudiante", "Vale, esto empieza a ser raro."], ["Conductor", "Mire, amigo, cada uno por su acera."]]
const NOCHE_VISTO := [["Vecina", "Una patrulla, hace cinco minutos. Y a usted, que no me gusta nada."], ["Tendera", "Gente con prisa. De noche todo el mundo camina como si debiera dinero."], ["Estudiante", "A un tipo con traje y a dos que lo seguían. No he preguntado."], ["Conductor", "Veo de todo y no recuerdo nada. Así llevo treinta años al volante."]]
const NOCHE_HORAS := [["Vecina", "Vengo de cuidar a mi hermana. Y a usted qué le importa."], ["Tendera", "Sacar la basura. Es mi única salida del día, no me la estropee."], ["Estudiante", "No puedo dormir. Camino hasta que se me pasa."], ["Conductor", "Buscar dónde aparcar. Cuarenta minutos llevo."]]
const NOCHE_MIEDO := [["Vecina", "Me da más miedo la gente que se tapa la cara."], ["Tendera", "Yo no he hecho nada malo. Nada gordo, vaya."], ["Estudiante", "Dicen que lleva capucha. Como tú. Bueno, me voy a ir yendo."], ["Conductor", "Ese solo mata a quien se lo busca. O eso me repito."]]

const TEMAS := ["¿Ha visto algo raro estos días?", "¿Qué piensa del Justiciero?", "¿Qué se cuenta por el barrio?", "¿Cómo va la vida por aquí?", "¿Adónde va cuando quiere desconectar?", "¿Y a usted qué le quita el sueño?", "Nada más. Buen día."]
const IA := "Que me conteste la IA… (se descarga una vez)"
const RESPUESTAS := ["Nadie tiene derecho a decidir quién muere.", "A veces la ley llega tarde.", "Si supiera quién es, ¿lo denunciaría?"]
## Frases que se locutan. Cada personaje piensa a su manera.
const HOLA := [["Vecina", "Dígame, agente. Yo desde la ventana lo veo todo."], ["Tendera", "Pase, pase. Hoy no entra ni el frío."], ["Estudiante", "¿He hecho algo? Es broma. Bueno, casi."], ["Conductor", "Rápido, que tengo el coche en doble fila."]]
const OTRA_VEZ := [["Vecina", "Usted otra vez. Empiezo a pensar que le caigo bien."], ["Tendera", "¿Se le ha olvidado algo, agente?"], ["Estudiante", "Hola de nuevo. He seguido dándole vueltas a lo que hablamos."], ["Conductor", "¿Otra vez? Al final me va a tocar invitarle a comer."]]
const MOLESTO := [["Vecina", "Antes me ha empujado. Con el uniforme puesto, además."], ["Tendera", "Usted casi me tira al suelo. No tengo nada que decirle."], ["Estudiante", "¿Ahora pregunta? Hace un minuto me ha arrollado."], ["Conductor", "Primero me empuja y luego quiere charlar. Adiós."]]
const SOPLO := [["Vecina", "Hay un hombre que pasa cada noche a la misma hora. Saluda a todos y nadie le devuelve el saludo."], ["Tendera", "Uno viene a comprar con dos tipos que no pagan. Me sé sus horarios mejor que los míos."],
	["Estudiante", "Apunto matrículas, es una manía. Hay una que se repite donde no debería."], ["Conductor", "Anoche llevé a un pez gordo. Iba hablando por teléfono y yo no soy sordo."]]
const NADA := [["Vecina", "Raro, lo de siempre: que nadie pregunta hasta que hay un muerto."], ["Tendera", "Lo raro sería una semana tranquila."], ["Estudiante", "Nada concreto. Pero el silencio también es un dato, ¿no?"], ["Conductor", "Yo miro la carretera. Lo demás no lo veo."]]
const JUSTICIA := [["Vecina", "Mi madre decía que la venganza es una deuda que siempre paga otro. Yo no le aplaudo."], ["Tendera", "El último le rompió los dientes a una clienta mía. No voy a llorar. Pero tampoco duermo."],
	["Estudiante", "Si acierta siempre, asusta. Y si un día se equivoca, ¿quién lo juzga a él?"], ["Conductor", "Lo llaman justiciero porque mata a gente que no cae bien. Espere a que le toque a uno que sí."]]
const CONTRA := [["Vecina", "Eso es. Y dígalo más alto, que parece que da vergüenza."], ["Tendera", "Ya. Eso lo dice quien llega después, con la cinta amarilla."], ["Estudiante", "De acuerdo. Pero entonces alguien tiene que hacer que la ley funcione."], ["Conductor", "Por fin uno que no se hace el duro."]]
const FAVOR := [["Vecina", "No me gusta oír eso de alguien que lleva pistola."], ["Tendera", "Llega tarde o no llega. Me alegra que alguien de dentro lo reconozca."], ["Estudiante", "Eso es justo lo que pensaría él. Interesante que lo diga usted."], ["Conductor", "Oiga, eso suena raro viniendo de un policía. Muy raro."]]
const DENUNCIA := [["Vecina", "Claro que sí. Y luego rezaría por él."], ["Tendera", "Depende de a quién hubiera matado esa noche. Qué cosa más fea acabo de decir."], ["Estudiante", "Sí. Porque si no lo hago, la siguiente muerte es un poco mía."], ["Conductor", "¿Y que mañana venga a por mí? Yo no sé nada de nadie."]]
const BARRIO := [["Vecina", "Antes las puertas estaban abiertas. Ahora hay tres cerrojos y cada uno cree que el peligro es el vecino."], ["Tendera", "Vendo menos pan y más linternas. Con eso se lo digo todo."],
	["Estudiante", "El alquiler ha matado más vida en esta calle que cualquier asesino. Pero eso no sale en las noticias."], ["Conductor", "La ciudad se entiende de noche. De día todos fingen que van a algún sitio."]]
const LUGARES := [["Vecina", "A la playa, al otro lado del puente. A mi edad ya solo me mojo los pies, pero me los mojo."], ["Tendera", "Al parque, con el termo y sin el teléfono. Una hora. Es mi lujo."],
	["Estudiante", "Al Salto del Ciervo. Subes el sendero, te sientas arriba y la ciudad parece de mentira."], ["Conductor", "Al pantalán. Un amigo me deja la lancha y apago el motor en mitad del estrecho. Silencio."]]
const SUENO := [["Vecina", "Que llamen al timbre de madrugada. Desde lo de mi vecino, no abro ni a mi hijo."], ["Tendera", "Las facturas. Los asesinos matan a uno; el banco, a la calle entera."],
	["Estudiante", "Pensar que me he cruzado con él. Que quizá me ha dado los buenos días."], ["Conductor", "Una noche llevé a un hombre que no dijo nada en todo el viaje. Dejó el asiento mojado. Agua, me dije. Era agua."]]
const GRABO_SI := [["Vecina", "Mi nieto me puso una cámara en la ventana. Tenga, lléveselo. Confío en usted."], ["Tendera", "Algo grabé con el móvil. Se lo paso y lo borro, que no quiero líos."], ["Estudiante", "Tengo un vídeo, sí. Se lo doy a usted antes que a la prensa."], ["Conductor", "La cámara del coche lo pilló. Quédese la tarjeta y yo no he estado aquí."]]
const GRABO_NO := [["Vecina", "Eso ya se lo daré a la inspectora. A usted no lo conozco tanto."], ["Tendera", "Prefiero hablarlo en comisaría, con un abogado delante."], ["Estudiante", "¿Por qué lo pide usted y no el grupo especial? Mejor se lo llevo a ellos."], ["Conductor", "¿Y qué gano yo? No, no. Esto lo entrego donde toca."]]

## De qué se habla: una frase por tipo de hecho. El hecho exacto sale escrito debajo.
const RUMOR := {
	"crimen": [["Vecina", "Otro muerto. Esta mañana había menos gente en la cola del pan y nadie decía por qué."], ["Tendera", "Han matado a uno. Y lo peor es que la mitad de mis clientes sonreía."], ["Estudiante", "Otro más. He puesto un mapa en la pared y no me gusta la forma que tiene."], ["Conductor", "Anoche cayó otro. Hoy todos los viajeros miran quién se sienta detrás."]],
	"desaparicion": [["Vecina", "Falta uno del barrio. Su persiana lleva bajada desde anoche."], ["Tendera", "Hay uno que no aparece. Me debía dinero, así que lo busco más que nadie."], ["Estudiante", "Alguien ha desaparecido. Lo raro es que nadie ha puesto un cartel."], ["Conductor", "Uno no ha vuelto a casa. Yo no lo llevé, que conste."]],
	"caida": [["Vecina", "Se cayó de una azotea, dicen. Una no se cae así como así."], ["Tendera", "Lo de la azotea. Oí el golpe desde la cama y pensé que era la basura."], ["Estudiante", "¿Un accidente en una azotea? He mirado esa barandilla. Me llega por el pecho."], ["Conductor", "Uno se fue de la azotea abajo. Ahora aparco lejos de las fachadas."]],
	"asalto": [["Vecina", "A un vecino lo atacó uno con capucha. Uno normal, de los que saludan."], ["Tendera", "Le pegaron a uno de aquí que no había hecho nada. De eso no se ríe nadie."], ["Estudiante", "Un encapuchado atacó a un cualquiera. Entonces, ¿quién está a salvo?"], ["Conductor", "Ese de la capucha ya pega a quien se cruza. Yo esta noche no salgo."]],
	"agresion": [["Vecina", "Un policía le levantó la mano a un vecino. Lo vi yo, a mí no me lo han contado."], ["Tendera", "Dicen que uno de los suyos anda pegando a la gente. Usted sabrá."], ["Estudiante", "Hay un vídeo de un policía pegando a alguien. Está movido, pero se entiende."], ["Conductor", "Uno de uniforme repartiendo golpes. Y luego quieren que paremos en los controles."]],
	"requisa": [["Vecina", "Un policía se llevó el coche de un vecino. Dijo que era urgente. Siempre es urgente."], ["Tendera", "Le quitaron el coche a un cliente mío. Vino a pie y de muy mal humor."], ["Estudiante", "¿Es legal que un policía te quite el coche? Lo he buscado. Depende."], ["Conductor", "A un compañero le quitaron el coche con la compra dentro. Yo ya cierro por dentro."]],
	"servicio": [["Vecina", "Hablan bien de un policía, mire qué cosa. Ya era hora de contar algo bueno."], ["Tendera", "Uno de los suyos hizo algo decente por aquí. Le he guardado una barra, por si pasa."], ["Estudiante", "La policía ha ayudado de verdad a alguien. He tenido que leerlo dos veces."], ["Conductor", "Dicen que un agente se portó. Si fue usted, la próxima carrera la pago yo."]],
	"fallo": [["Vecina", "Llamaron a la policía y salió mal. La próxima vez llamarán al cura."], ["Tendera", "Vinieron, hicieron ruido y se fueron. Aquí nos quedamos los mismos con lo mismo."], ["Estudiante", "El aviso del otro día acabó mal. Nadie explica por qué, y eso también se apunta."], ["Conductor", "La policía llegó y fue peor. No lo digo yo, lo dice el asiento de atrás."]],
	"": [["Vecina", "Nada nuevo. Y cuando no hay nada nuevo, yo duermo con un ojo abierto."], ["Tendera", "Tranquilidad. No la nombre muy alto, que se asusta."], ["Estudiante", "Días sin noticias. Empiezo a echar de menos quejarme."], ["Conductor", "Poca cosa. Atascos, obras, el de siempre vendiendo relojes."]],
}

static var en_pruebas := false
static var cuenta := 0           ## Conversaciones terminadas.


## La frase que le corresponde a esta persona.
static func suya(k: int, frases: Array) -> Array:
	return frases[k] if k < 4 else [OTRA_VOZ[frases[k - 4][0]], frases[k - 4][1]]


## De 0 a 3, quién es; de 4 a 7, lo mismo dicho por otra persona con otra voz.
static func cual(n: Npc) -> int:
	return (0 if n.figura.mujer else 2) + n.voz + 4 * n.timbre


static func disponible(n: Npc) -> bool:
	return n.ko <= 0.0 and not n.pelea and not n.muerto and not n.huye and n.mente != null and n.mente.que not in ["escapar", "llamar", "cruzar"] and (en_pruebas or not UI.automatico)


## La primera vez que hablas con alguien cuenta, y el barrio se fía más; o menos, si antes lo has empujado.
static func _contar(m: Mente, aqui: String) -> void:
	if not m.recuerdo.get("hablado"):
		m.recuerdo["hablado"] = true
		cuenta += 1
		Juego.fiarse(aqui, -1 if m.recuerdo.get("empujado") else 1)
		Padron.relacion(m.n, 1)
		Padron.presentar(m.n)
	m.recuerdo.erase("empujado")


static func hablar(n: Npc) -> void:
	var m := n.mente
	var k := cual(n)   # se guarda: quien habla puede irse a mitad de frase
	var aqui := Ciudad.barrio(n.global_position)
	m.olvidar()
	m.que = "mirar"
	m.t = 3.0
	m.foco = n.nivel.jugador.global_position
	n.mirar_a(m.foco, 1.0)
	n.nivel.jugador.figura.rotation.y = n.rotation.y + PI
	if n.nivel.noche:      # de noche no hablas como policía
		if not (Cerebro.lista() and await charla_libre(n)) and is_instance_valid(n):
			await _de_noche(n, k)
		return
	if Cerebro.lista() and await charla_libre(n) or not is_instance_valid(n):
		return
	if m.recuerdo.get("empujado"):
		m.recuerdo.erase("empujado")
		Juego.fiarse(aqui, -1)
		await UI.conversar([suya(k, MOLESTO)])
		return
	await UI.conversar([suya(k, OTRA_VEZ if m.recuerdo.get("hablado") else HOLA)])
	_contar(m, aqui)
	var dicho := []
	while is_instance_valid(n):
		var ops: Array = TEMAS.filter(func(x: String) -> bool: return not m.recuerdo.has(x))
		var graba := aqui == Juego.ultimo_barrio and not m.recuerdo.has("graba") and ("testigos" in Juego.pistas or "camaras" in Juego.pistas)
		if graba:
			ops.push_front("¿Grabó algo la otra noche?")
		if Cerebro.hay_motor() and Cerebro.elegido() == "" and not Cerebro.tiene("completa") and not Cerebro.tiene("ligera") and Cerebro.descargando == "" and not UI.automatico:
			ops.insert(ops.size() - 1, IA)
		var q: String = ops[await UI.elegir("Hablar", ops, "Confianza en %s: %s" % [aqui, Juego.animo(aqui)])]
		if not is_instance_valid(n) or q == TEMAS[-1]:
			return
		if q == IA:
			if await UI.elegir("Vecinos con inteligencia artificial", ["Descargar ahora (%.1f GB, mejor con wifi)" % (Cerebro.MODELOS[Cerebro.adecuada()].bytes / 1e9), "Ahora no"], Ajustes.que_ia() + " Se descarga una vez y después funciona dentro del aparato, sin conexión: lo que escribas no sale de él.") == 0:
				Cerebro.descargar_jugando()
			return
		m.recuerdo[q] = true
		dicho.append(q)
		Persona.apuntar(n, dicho, "bien")
		match q:
			"¿Grabó algo la otra noche?":
				m.recuerdo["graba"] = true
				if Juego.confianza.get(aqui, 0) >= 2:
					await UI.conversar([suya(k, GRABO_SI)])
					var p := "testigos" if "testigos" in Juego.pistas else "camaras"
					Juego.pistas.erase(p)
					UI.aviso("Pista eliminada: " + Juego.CATEGORIAS[p])
				else:
					await UI.conversar([suya(k, GRABO_NO)])
					UI.aviso("Aún no se fía de ti. Habla con más gente del barrio.")
			"¿Ha visto algo raro estos días?":
				var libres: Array = range(Noche.EXPEDIENTES.size()).filter(func(i: int) -> bool: return Noche.disponible(i) and i not in Juego.soplos)
				if not libres.is_empty() and Juego.soplos.size() < 3 and (randf() < .45 + .15 * Juego.confianza.get(aqui, 0) or en_pruebas):
					await UI.conversar([suya(k, SOPLO)])
					var i: int = libres.pick_random()
					Juego.soplos.append(i)
					UI.aviso("Soplo: ya sabes cómo se mueve %s. De noche tendrá menos vigilancia." % Noche.EXPEDIENTES[i][0])
				else:
					await UI.conversar([suya(k, NADA)])
			"¿Qué piensa del Justiciero?":
				await UI.conversar([suya(k, JUSTICIA)])
				var r := await UI.elegir("¿Qué le dices?", RESPUESTAS)
				await UI.conversar([suya(k, [CONTRA, FAVOR, DENUNCIA][r])])
				var quien: String = HOLA[k % 4][0]
				if r == 0:
					Juego.fiarse(aqui, 1)
				elif r == 1:
					if quien == "Tendera":
						Juego.fiarse(aqui, 1)
					elif Juego.confianza.get(aqui, 0) < 3:
						Juego.fiarse(aqui, -1)
						Juego.sumar_prueba("testigos", 2)
						UI.aviso("Ese comentario le ha extrañado. Puede que lo cuente.", true)
			"¿Adónde va cuando quiere desconectar?":
				await UI.conversar([suya(k, LUGARES)])
			"¿Y a usted qué le quita el sueño?":
				await UI.conversar([suya(k, SUENO)])
				if randf() < .5:
					Juego.fiarse(aqui, 1)
			"¿Qué se cuenta por el barrio?":
				var h := rumor(n, aqui)
				await UI.conversar([suya(k, RUMOR[h.get("t", "")])])
				if not h.is_empty():
					UI.aviso("Se comenta: %s%s." % [Cronica.contar(h), " (se lo contó %s)" % h.de if h.get("de", "") != "" else ""])
			_:
				await UI.conversar([suya(k, BARRIO)])


## Un encapuchado que pregunta de noche: contestan, pero con prisa y sin quitarte ojo.
static func _de_noche(n: Npc, k: int) -> void:
	var m := n.mente
	await UI.conversar([suya(k, NOCHE_OTRA if m.recuerdo.get("noche") else NOCHE_HOLA)])
	m.recuerdo["noche"] = true
	while is_instance_valid(n):
		var ops: Array = NOCHE_TEMAS.filter(func(x: String) -> bool: return not m.recuerdo.has(x))
		var q: String = ops[await UI.elegir("Hablar", ops)]
		if not is_instance_valid(n) or q == NOCHE_TEMAS[-1]:
			return
		m.recuerdo[q] = true
		await UI.conversar([suya(k, [NOCHE_VISTO, NOCHE_HORAS, NOCHE_MIEDO][NOCHE_TEMAS.find(q)])])


## Lo más sonado de lo que esta persona sabe. Vacío si no hay nada.
static func rumor(n: Npc, aqui: String) -> Dictionary:
	if n.vecino < 0:
		var s := Cronica.sonado([aqui], 1)
		return s[0].duplicate() if not s.is_empty() else {}
	var e := Padron.enterado(Padron.todos()[n.vecino], 1)
	if e.is_empty():
		return {}
	var h: Dictionary = e[0][0].duplicate()
	h["de"] = e[0][1]
	return h


## Las reglas deciden qué sabe esta persona; la IA solo lo cuenta a su manera. Devuelve la nota que se le pasa.
static func _saber(n: Npc, t: String, aqui: String) -> String:
	var m := n.mente
	var x := t.to_lower()
	var es := func(l: Array) -> bool: return l.any(func(p: String) -> bool: return x.contains(p))
	if n.nivel.noche:
		return ""
	if es.call(["grab", "vídeo", "video", "cámara", "camara"]) and not m.recuerdo.has("graba") and ("testigos" in Juego.pistas or "camaras" in Juego.pistas):
		m.recuerdo["graba"] = true
		if Juego.confianza.get(aqui, 0) >= 2:
			var p := "testigos" if "testigos" in Juego.pistas else "camaras"
			Juego.pistas.erase(p)
			UI.aviso("Pista eliminada: " + Juego.CATEGORIAS[p])
			return "Sí grabaste algo la otra noche y se lo entregas al agente porque te fías de él."
		UI.aviso("Aún no se fía de ti. Habla con más gente del barrio.")
		return "Grabaste algo la otra noche, pero no te fías: dile que se lo darás a otro policía."
	if es.call(["raro", "visto", "vio ", "sospech", "extrañ"]) and not m.recuerdo.has(TEMAS[0]):
		m.recuerdo[TEMAS[0]] = true
		var libres: Array = range(Noche.EXPEDIENTES.size()).filter(func(i: int) -> bool: return Noche.disponible(i) and i not in Juego.soplos)
		if not libres.is_empty() and Juego.soplos.size() < 3 and (randf() < .5 + .15 * Juego.confianza.get(aqui, 0) or en_pruebas):
			var i: int = libres.pick_random()
			Juego.soplos.append(i)
			UI.aviso("Soplo: ya sabes cómo se mueve %s. De noche tendrá menos vigilancia." % Noche.EXPEDIENTES[i][0])
			return "Has visto varias noches a %s, un tipo peligroso; cuéntale a qué hora pasa y por dónde." % Noche.EXPEDIENTES[i][0]
		return "No has visto nada que le sirva."
	return ""


static func _ideas(n: Npc, suyas: Array, aqui: String) -> Array:
	var r: Array = suyas.duplicate()
	var m := n.mente
	if not n.nivel.noche:
		if aqui == Juego.ultimo_barrio and not m.recuerdo.has("graba") and ("testigos" in Juego.pistas or "camaras" in Juego.pistas):
			r.push_front("¿Grabó algo la otra noche?")
		elif not m.recuerdo.has(TEMAS[0]):
			r.push_front(TEMAS[0])
	if r.size() < 3:
		r.append("¿Qué piensa del Justiciero?")
	return r.slice(0, 3)


## El modelo a veces dice que va a pegarte por una pregunta cualquiera. Nadie llega a las manos sin haberse enfadado antes.
static func _animo_posible(n: Npc, animo: String) -> String:
	var m: Dictionary = n.mente.recuerdo
	return "enfado" if animo == "pelea" and int(m.get("enfado", 0)) == 0 and not m.has("golpeado") else animo


## Conversación abierta con la IA del aparato: escribes lo que quieras y te contesta a su manera.
## Devuelve si la IA ha podido ponerse a ello; si no, quien llama sigue con las frases escritas.
static func charla_libre(n: Npc, extra := "") -> bool:
	var f := Cerebro.ficha(n)
	var quien: String = n.nombre if n.nombre != "" else f.nombre
	var aqui := Ciudad.barrio(n.global_position)
	var previa_ia := Cerebro.saludo_de(n, extra)
	var mia: int = Cerebro.charla if not previa_ia.is_empty() else Cerebro.abrir()
	UI.vivo(quien, previa_ia.get("texto", ""))
	var lista := not previa_ia.is_empty() or await Cerebro.presentar(n, extra)
	if Cerebro.charla != mia:      # lo dejó a medias o ya está en otro sitio
		return true
	if not lista:
		UI.callar_vivo()
		if Cerebro.descargando == "":      # si está bajando Qwen, ya lo ha dicho
			UI.aviso("No queda memoria para la IA: cierra otras aplicaciones. De momento hablan con sus frases de siempre." if Cerebro.sin_memoria else "La IA no ha podido cargar. De momento hablan con sus frases de siempre.", true)
		return false
	# saluda ella: ni la primera frase está escrita
	var r: Array = ["", "", []]
	if previa_ia.is_empty():
		r = await Cerebro.preguntar(Cerebro.SALUDO, func(x: String) -> void: UI.vivo(quien, x))
	else:      # lo venía pensando desde que te paraste a su lado
		while previa_ia.r == null and Cerebro.charla == mia:
			UI.vivo(quien, previa_ia.texto)
			await UI.get_tree().process_frame
		if previa_ia.r != null:
			r = previa_ia.r
	if Cerebro.charla != mia:
		return true
	UI.callar_vivo()
	if is_instance_valid(n) and not n.nivel.noche:
		_contar(n.mente, aqui)
	var dicho: String = r[0]
	var ideas := _ideas(n, r[2], aqui) if is_instance_valid(n) else []
	if is_instance_valid(n):
		Sonido.leer.call_deferred(dicho, n)      # después de abrir el diálogo, que al empezar calla lo anterior
	var subio := false
	var mio := []
	var previa := Persona.antes(n) if is_instance_valid(n) else ""
	for turno in 12:
		if not is_instance_valid(n) or n.muerto:
			return true
		var t := await UI.preguntar(quien, dicho if dicho != "" else "%s, %d años. Le has parado en la calle." % [(f.oficio as String).capitalize() if extra == "" else "Te mira de arriba abajo", f.edad], ideas)
		Sonido.callar()
		if t == "" or not is_instance_valid(n) or Cerebro.charla != mia:
			return true
		mio.append(t)
		Persona.apuntar(n, mio, "bien" if subio else "")
		UI.vivo(quien, "")
		var nota := _saber(n, t, aqui)
		var chisme := ""
		if nota == "":
			nota = Persona.pista(n, t, previa)
			chisme = "" if nota.contains("habláis") or nota.contains("hablasteis") else nota      # de la charla anterior no se remata
		r = await Cerebro.preguntar(t if nota == "" else "%s\n(Contéstale contando esto, que es verdad: %s)" % [t, nota], func(x: String) -> void: UI.vivo(quien, x))
		if Cerebro.charla != mia:
			return true
		UI.callar_vivo()
		if not is_instance_valid(n):
			return true
		ideas = _ideas(n, r[2], aqui)
		dicho = Persona.rematar(r[0], chisme) if r[0] != "" else "(No contesta.)"
		Sonido.leer.call_deferred(dicho, n)
		n.figura.mirada = 0.0
		match _animo_posible(n, r[1]):
			"bien":
				if not subio:
					subio = true
					Padron.relacion(n, 1)
					Persona.apuntar(n, mio, "bien")
					Juego.fiarse(aqui, 1)
			"enfado":
				n.mente.recuerdo["enfado"] = int(n.mente.recuerdo.get("enfado", 0)) + 1
				Persona.apuntar(n, mio, "mal")
				if n.mente.recuerdo["enfado"] == 2:
					Padron.relacion(n, -1)
					Juego.fiarse(aqui, -1)
					await UI.decir(quien, dicho, [])
					UI.aviso("Se da la vuelta y se va.", true)
					return true
			"miedo", "pelea":
				await UI.decir(quien, dicho, [])
				if is_instance_valid(n):
					if _animo_posible(n, r[1]) == "pelea" and n.mente.caracter != "miedoso":
						n.retar()
					elif not n.fijo:
						n.mente.percibe("raro" if n.nivel.noche else "alboroto", n.nivel.jugador.global_position)
				return true
	return true

# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Vecinos
## Conversaciones con la gente de la calle: opinan, recuerdan, sueltan pistas y se forman una idea de ti.
## Con la IA puesta, habla ella; sin ella, frases escritas. En los dos casos funciona sin conexión y no envía nada a ningún sitio.

const TEMAS := ["¿Ha visto algo raro estos días?", "¿Qué piensa del Justiciero?", "¿Cómo va la vida por aquí?", "¿Adónde va cuando quiere desconectar?", "¿Y a usted qué le quita el sueño?", "Nada más. Buen día."]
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

static var en_pruebas := false
static var cuenta := 0           ## Conversaciones terminadas.


## La frase que le corresponde a esta persona.
static func suya(k: int, frases: Array) -> Array:
	return frases[k]


static func disponible(n: Npc) -> bool:
	return (not n.nivel.noche or n.fijo and Cerebro.lista()) and n.ko <= 0.0 and not n.pelea and not n.muerto and not n.huye and n.mente != null and n.mente.que not in ["escapar", "llamar", "cruzar"] and (en_pruebas or not UI.automatico)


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
	var k := (0 if n.figura.mujer else 2) + n.voz   # se guarda: quien habla puede irse a mitad de frase
	var aqui := Ciudad.barrio(n.global_position)
	m.olvidar()
	m.que = "mirar"
	m.t = 3.0
	m.foco = n.nivel.jugador.global_position
	n.mirar_a(m.foco, 1.0)
	n.nivel.jugador.figura.rotation.y = n.rotation.y + PI
	if n.nivel.noche:      # de noche no hablas como policía
		await charla_libre(n)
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
				var libres: Array = range(Noche.EXPEDIENTES.size()).filter(func(i: int) -> bool: return i not in Juego.victimas and i not in Juego.soplos)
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
				var quien: String = suya(k, HOLA)[0]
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
			_:
				await UI.conversar([suya(k, BARRIO)])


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
		var libres: Array = range(Noche.EXPEDIENTES.size()).filter(func(i: int) -> bool: return i not in Juego.victimas and i not in Juego.soplos)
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


## Conversación abierta con la IA del aparato: escribes lo que quieras y te contesta a su manera.
## Devuelve si la IA ha podido ponerse a ello; si no, quien llama sigue con las frases escritas.
static func charla_libre(n: Npc, extra := "") -> bool:
	var f := Cerebro.ficha(n)
	var quien: String = n.nombre if n.nombre != "" else f.nombre
	var aqui := Ciudad.barrio(n.global_position)
	var mia: int = Cerebro.abrir()
	UI.vivo(quien, "")
	var lista := await Cerebro.presentar(n, extra)
	if Cerebro.charla != mia:      # lo dejó a medias o ya está en otro sitio
		return true
	if not lista:
		UI.callar_vivo()
		if Cerebro.descargando == "":      # si está bajando Qwen, ya lo ha dicho
			UI.aviso("No queda memoria para la IA: cierra otras aplicaciones. De momento hablan con sus frases de siempre." if Cerebro.sin_memoria else "La IA no ha podido cargar. De momento hablan con sus frases de siempre.", true)
		return false
	# saluda ella: ni la primera frase está escrita
	var r: Array = await Cerebro.preguntar("Buenas. ¿Tiene un momento?", func(x: String) -> void: UI.vivo(quien, x))
	if Cerebro.charla != mia:
		return true
	UI.callar_vivo()
	if is_instance_valid(n) and not n.nivel.noche:
		_contar(n.mente, aqui)
	var dicho: String = r[0]
	var ideas := _ideas(n, r[2], aqui) if is_instance_valid(n) else []
	var subio := false
	for turno in 12:
		if not is_instance_valid(n) or n.muerto:
			return true
		var t := await UI.preguntar(quien, dicho if dicho != "" else "%s, %d años. Le has parado en la calle." % [(f.oficio as String).capitalize() if extra == "" else "Te mira de arriba abajo", f.edad], ideas)
		if t == "" or not is_instance_valid(n) or Cerebro.charla != mia:
			return true
		UI.vivo(quien, "")
		var nota := _saber(n, t, aqui)
		r = await Cerebro.preguntar(t if nota == "" else "%s\n(Contéstale contando esto, que es verdad: %s)" % [t, nota], func(x: String) -> void: UI.vivo(quien, x))
		if Cerebro.charla != mia:
			return true
		UI.callar_vivo()
		if not is_instance_valid(n):
			return true
		ideas = _ideas(n, r[2], aqui)
		dicho = r[0] if r[0] != "" else "(No contesta.)"
		n.figura.mirada = 0.0
		match r[1]:
			"bien":
				if not subio:
					subio = true
					Juego.fiarse(aqui, 1)
			"enfado":
				n.mente.recuerdo["enfado"] = int(n.mente.recuerdo.get("enfado", 0)) + 1
				if n.mente.recuerdo["enfado"] == 2:
					Juego.fiarse(aqui, -1)
					await UI.decir(quien, dicho, [])
					UI.aviso("Se da la vuelta y se va.", true)
					return true
			"miedo", "pelea":
				await UI.decir(quien, dicho, [])
				if is_instance_valid(n):
					if r[1] == "pelea" and n.mente.caracter != "miedoso":
						n.retar()
					elif not n.fijo:
						n.mente.percibe("raro" if n.nivel.noche else "alboroto", n.nivel.jugador.global_position)
				return true
	return true

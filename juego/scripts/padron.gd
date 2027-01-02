# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Padron
## Vecinos que duran: quiénes son, dónde viven y trabajan, a qué hora y con quién se tratan. Salen enteros de la semilla de la partida;
## solo se guarda lo que han vivido contigo. Ninguno se simula: dónde está cada uno se calcula cuando hace falta.

const CUANTOS := 120
const CENTRO := Rect2i(3, 3, 3, 3)        ## Gran Vía: aquí vive o trabaja uno de cada tres.
const TURNOS := [[8.0, 15.0], [9.0, 18.0], [14.0, 21.5], [7.0, 14.0]]
const DE_NOCHE := ["taxista", "camarera", "camarero", "músico callejero", "enfermera"]
const APEGO := ["llevas aquí toda la vida", "te mudaste hace dos años", "naciste en esta misma calle", "quieres irte en cuanto puedas", "no lo cambiarías por ningún otro"]
const LAZOS := ["familia", "amistad", "trabajo"]

static var _lista: Array[Dictionary] = []
static var _de := -1


static func todos() -> Array[Dictionary]:
	if _de != Juego.semilla:
		_de = Juego.semilla
		_censar()
	return _lista


static func _censar() -> void:
	_lista = []
	var r := RandomNumberGenerator.new()
	r.seed = _de * 31 + 7
	var habitables := Ciudad.todas().filter(func(b: Vector2i) -> bool: return b not in Ciudad.PARQUE and b != Ciudad.OBRA)
	var centro := habitables.filter(func(b: Vector2i) -> bool: return CENTRO.has_point(b))
	var sitio := func(en_centro: bool) -> Vector2i:
		var l: Array = centro if en_centro else habitables
		return l[r.randi() % l.size()]
	var usados := {}
	for i in CUANTOS:
		var look := i % Figura.ROPAS.calle.size()
		var mujer: bool = Figura.ROPAS.calle[look] in Figura.MUJERES
		var nombres: Array = Persona.NOMBRES_M if mujer else Persona.NOMBRES_H
		var oficio: String = (Persona.OFICIOS_M if mujer else Persona.OFICIOS_H)[r.randi() % 10]
		var v := {"id": i, "look": look, "mujer": mujer, "nombre": nombres[r.randi() % nombres.size()], "edad": r.randi_range(21, 62), "oficio": oficio, "secreto": Persona.SECRETOS[r.randi() % Persona.SECRETOS.size()],
			"caracter": Mente.CARACTERES[r.randi() % Mente.CARACTERES.size()], "voz": r.randi() % 2, "apego": APEGO[r.randi() % APEGO.size()], "opina": r.randi_range(-2, 2), "talla": r.randf_range(.96, 1.03),
			"casa": sitio.call(i % 3 == 0), "trabajo": sitio.call(i % 3 == 1), "ocio": Vector2i.ZERO, "turno": TURNOS[r.randi() % TURNOS.size()], "trasnocha": r.randf() < .12, "lazos": []}
		if oficio in ["jubilado", "jubilada"]:
			v.edad = r.randi_range(65, 79)
			v.turno = [0.0, 0.0]
		elif oficio in DE_NOCHE and r.randf() < .5:
			v.turno = [19.0, 27.0]
		# dos con el mismo nombre confundirían: se busca otro
		for k in nombres.size():
			if not usados.has([v.nombre, v.casa]):
				break
			v.nombre = nombres[(nombres.find(v.nombre) + 1) % nombres.size()]
		usados[[v.nombre, v.casa]] = true
		v.ocio = Ciudad.PARQUE[r.randi() % Ciudad.PARQUE.size()] if r.randf() < .35 else sitio.call(r.randf() < .5)
		_lista.append(v)
	for i in CUANTOS:
		var v := _lista[i]
		if i % 4 == 1:      # viven juntos
			v.casa = _lista[i - 1].casa
			_unir(v, _lista[i - 1], 0)
		if i % 3 == 0:
			var o := _lista[(i + 7 + r.randi() % 40) % CUANTOS]
			o.ocio = v.ocio      # quedan en el mismo sitio
			_unir(v, o, 1)
		if i % 5 == 2:
			var o := _lista[(i + 50 + r.randi() % 30) % CUANTOS]
			o.trabajo = v.trabajo
			if o.turno[1] > 0.0 and v.turno[1] > 0.0:
				o.turno = v.turno
			_unir(v, o, 2)


static func _unir(a: Dictionary, b: Dictionary, lazo: int) -> void:
	if a.id == b.id or a.lazos.any(func(l: Array) -> bool: return l[0] == b.id):
		return
	a.lazos.append([b.id, lazo])
	b.lazos.append([a.id, lazo])


## Dónde está a esa hora. Devuelve [qué hace, manzana, si se le puede ver en la calle].
static func sitio(v: Dictionary, hora: float) -> Array:
	var h := hora if hora >= 6.0 else hora + 24.0
	if v.turno[1] > 0.0 and h >= v.turno[0] and h < v.turno[1]:
		var descanso := absf(h - (v.turno[0] + v.turno[1]) / 2.0) < .5
		return ["descanso" if descanso else "trabajo", v.trabajo, true]
	if h >= 22.0 or h < 8.0 and v.turno[1] > 0.0 and v.turno[0] > 8.0:
		return ["paseo", v.ocio, true] if v.trasnocha else ["casa", v.casa, false]
	if h >= 20.5:
		return ["casa", v.casa, h < 21.5]
	# el rato libre: un poco en el barrio y otro donde queda con los suyos
	return ["paseo", v.ocio, true] if int(h / 2.0 + v.id) % 2 == 0 else ["barrio", v.casa, true]


## A quién le toca estar en la calle cerca de [param b], con el cuerpo que hay disponible. -1 si a nadie.
static func quien(look: int, b: Vector2i, fuera: Dictionary, hora: float) -> int:
	var l := todos()
	var desde := randi() % CUANTOS
	for k in CUANTOS:
		var v := l[(desde + k) % CUANTOS]
		if v.look != look or fuera.has(v.id):
			continue
		var s := sitio(v, hora)
		if s[2] and absi(s[1].x - b.x) <= 1 and absi(s[1].y - b.y) <= 1:
			return v.id
	return -1


## El peatón pasa a ser ese vecino, con todo lo que recuerda de ti.
static func encarnar(n: Npc, id: int) -> void:
	var v := todos()[id]
	n.vecino = id
	n.voz = v.voz
	n.timbre = id / 2 % 2
	n.figura.modelo.scale = Vector3.ONE * v.talla
	var m := n.mente
	m.caracter = v.caracter
	if not Juego.vecinos.has(str(id)):
		Juego.vecinos[str(id)] = {}
	m.recuerdo = Juego.vecinos[str(id)]
	if int(m.recuerdo.get("visto", 0)) != Juego.dia:      # otro día: hay cosas nuevas que preguntarle y el empujón ya pasó
		for k: String in Vecinos.TEMAS + Vecinos.NOCHE_TEMAS + ["noche", "graba", "empujado", "enfado", "asaltado"]:
			m.recuerdo.erase(k)
		m.recuerdo["visto"] = Juego.dia
	presentar(n)


## Si ya os conocéis, lo sabes por su nombre.
static func presentar(n: Npc) -> void:
	n.mente.charla.texto = "Hablar con %s" % todos()[n.vecino].nombre if n.vecino >= 0 and n.mente.recuerdo.get("hablado") else "Hablar"


## De -5 a 5: lo que esta persona siente por el agente.
static func relacion(n: Npc, cuanto := 0) -> int:
	var x := clampi(int(n.mente.recuerdo.get("rel", 0)) + cuanto, -5, 5)
	if cuanto != 0:
		n.mente.recuerdo["rel"] = x
		n.figura.animo = "sonrisa" if cuanto > 0 else "enfado"
	return x


static func lazo(a: Npc, b: Npc) -> bool:
	return a.vecino >= 0 and b.vecino >= 0 and todos()[a.vecino].lazos.any(func(l: Array) -> bool: return l[0] == b.vecino)


## Lo que le ha llegado: lo grave lo sabe toda la ciudad; lo demás, quien vive o trabaja allí, y al día siguiente, los suyos.
## Devuelve parejas [hecho, quién se lo contó o ""].
static func enterado(v: Dictionary, cuantos := 4) -> Array:
	var mios := [Ciudad.barrio(Ciudad.centro(v.casa)), Ciudad.barrio(Ciudad.centro(v.trabajo))]
	var r := []
	for h: Dictionary in Cronica.sonado([], Cronica.TOPE):
		if h.b in mios or Cronica.TIPOS[h.t][0] >= 4:
			r.append([h, ""])
		elif Cronica.edad(h) >= 1:
			for l: Array in v.lazos:
				var o := todos()[l[0]]
				if h.b in [Ciudad.barrio(Ciudad.centro(o.casa)), Ciudad.barrio(Ciudad.centro(o.trabajo))]:
					r.append([h, o.nombre])
					break
		if r.size() >= cuantos:
			break
	return r


## Qué piensa del Justiciero, de -2 a 2: lo suyo de siempre, movido por lo que ha pasado cerca.
static func opinion(v: Dictionary) -> int:
	var o := float(v.opina)
	for x: Array in enterado(v, 6):
		match x[0].t:
			"crimen", "caida":
				o += -.7 if v.caracter == "miedoso" else .4      # a unos los asusta; a otros les parece que limpia la calle
			"asalto":
				o -= 1.2      # pegar a un vecino cualquiera no es justicia
			"servicio":
				o -= .3      # si la policía funciona, hace menos falta
			"agresion", "requisa", "fallo":
				o += .4
	return clampi(roundi(o), -2, 2)


## Cómo está hoy.
static func animo(v: Dictionary, rel: int) -> String:
	var a := Cronica.miedo(Ciudad.barrio(Ciudad.centro(v.casa)))
	if a > .55 and v.caracter != "valiente":
		return "asustado"
	if rel <= -2:
		return "resentido"
	return "inquieto" if a > .25 else ("contento" if rel >= 2 or (v.id + Juego.dia) % 3 == 0 else "tranquilo")


static func cargar(v: Variant) -> Dictionary:
	var r := {}
	if v is Dictionary:
		for k in v:
			if str(k).is_valid_int() and int(k) >= 0 and int(k) < CUANTOS and v[k] is Dictionary:
				var m: Dictionary = v[k]
				for c: String in ["rel", "visto", "golpeado", "asaltado", "enfado"]:
					if m.has(c):
						m[c] = Juego.num(m[c], -1 if c in ["golpeado", "asaltado"] else 0)
				if m.get("ultima") is Dictionary:
					m.ultima["dia"] = Juego.num(m.ultima.get("dia"), 1)
				r[str(int(k))] = m
	return r


## Para el guardado: quien no ha vivido nada contigo no ocupa.
static func resumen() -> Dictionary:
	var r := {}
	for k: String in Juego.vecinos:
		var x: Dictionary = Juego.vecinos[k]
		if x.size() > 1:
			r[k] = x
	return r

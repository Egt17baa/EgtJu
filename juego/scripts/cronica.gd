# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Cronica
## Lo que ha pasado en la ciudad y lo que deja detrás. Los demás sistemas anotan aquí o preguntan aquí; no hablan entre ellos.
## De noche nunca se apunta quién fue: la gente sabe qué ocurrió, no que fuiste tú.

const TOPE := 80
## tipo -> [gravedad, días que se comenta, miedo que deja, lo que cambia la confianza en ti]
const TIPOS := {
	"crimen": [5, 6, 3, 0], "desaparicion": [3, 5, 1, 0], "caida": [5, 5, 2, 0], "asalto": [3, 3, 2, 0],
	"agresion": [3, 4, 1, -1], "requisa": [1, 2, 0, -1], "servicio": [2, 3, -1, 1], "fallo": [2, 3, 0, 0],
}
const FRASES := {
	"crimen": "{cuando} mataron a {q} en {b}", "desaparicion": "{cuando} desapareció {q}; la última vez estaba en {b}",
	"caida": "{cuando} {q} se mató al caer al vacío en {b}: unos dicen accidente y otros no", "asalto": "{cuando} un encapuchado atacó a un vecino en {b}",
	"agresion": "{cuando} un policía de uniforme pegó a un vecino en {b}", "requisa": "{cuando} un policía le quitó el coche a un vecino en {b}",
	"servicio": "{cuando} un policía {s} en {b}", "fallo": "{cuando} la policía acudió a un aviso en {b} y no salió bien",
}
const SERVICIOS := {
	"patrulla": "patrulló las calles difíciles", "ladron": "atrapó a un ladrón a la carrera", "testigos": "fue preguntando a los testigos", "persecucion": "paró a un coche a la fuga",
	"herido": "llevó a un herido al hospital a tiempo", "vigilancia": "siguió a un sospechoso", "atraco": "detuvo a dos atracadores", "multas": "puso multas a los mal aparcados",
	"escena": "estuvo buscando pruebas del último crimen", "negociacion": "convenció a un hombre para que soltara a su rehén", "accidente": "auxilió a los heridos de un accidente",
	"extraviado": "llevó a casa a un anciano perdido", "paquete": "desalojó la calle por un paquete sospechoso", "proteccion": "protegió a un testigo", "alarma": "siguió el rastro de un ladrón",
	"control": "montó un control de carretera", "convoy": "escoltó un furgón blindado", "pelea": "separó a dos que se iban a pegar", "paseo": "hizo la ronda a pie hablando con la gente",
	"incendio": "sacó a los vecinos de un portal lleno de humo", "rescate": "salvó a un bañista", "bronca": "calmó una bronca de bar", "senderista": "encontró a un senderista perdido",
	"aereo": "rescató a un escalador en helicóptero", "fugitivo": "cazó a un fugitivo en el aeropuerto", "playa": "pilló a un ladrón de bolsos en la playa", "contrabando": "paró una lancha de contrabando",
	"prensa": "destapó en el periódico a un estafador de jubilados", "leo": "apartó a un chaval de una banda", "amparo": "ayudó a una mujer mayor a recuperar su piso",
	"tiron": "recuperó un bolso robado", "desmayo": "atendió a alguien que se había desmayado", "cartera": "devolvió una cartera perdida", "granvia": "fue a por quien cobra a los comercios",
	"tejado": "detuvo a un ladrón en una azotea", "busqueda": "encontró una avioneta perdida",
	"pasaporte": "descubrió un pasaporte falso en la terminal", "maleta": "encontró al dueño de una maleta abandonada", "embarque": "habló con un pasajero que no quería volar",
	"pista": "limpió la pista del aeropuerto con un avión encima", "socorro": "se tiró al mar a por un hombre", "toallas": "puso paz en la playa por una sombrilla",
	"tesoro": "siguió las pistas de un mensaje en una botella", "averia": "sacó un coche averiado del puente", "deriva": "remolcó un velero a la deriva",
	"cepos": "quitó los cepos del valle", "fogatas": "apagó tres fogatas en el valle", "musico": "se paró a escuchar a un músico",
	"silencio": "encontró a una mujer mayor caída en su casa", "desahucio": "estuvo en un desahucio", "impago": "arregló lo de un cliente que no pagaba",
	"billetes": "pilló a quien pasaba billetes falsos", "cadena": "buscó por media ciudad una cadena perdida",
}


## Apunta un hecho y aplica sus consecuencias. [param datos]: q (nombre), s (servicio), p (se sabe ya).
static func anotar(tipo: String, barrio: String, datos := {}) -> Dictionary:
	if int(TIPOS[tipo][3]) < 0 and Juego.fase == "dia":
		Juego.limpio = 0.0
		Juego.lios += 1
	var h := {"t": tipo, "b": barrio, "d": Juego.dia, "n": Juego.fase == "noche", "q": str(datos.get("q", "")), "s": str(datos.get("s", "")), "p": datos.get("p", true) == true}
	Juego.hechos.append(h)
	if Juego.hechos.size() > TOPE:      # se olvida antes lo leve y lo viejo
		var peor: Dictionary = Juego.hechos[0]
		for x: Dictionary in Juego.hechos:
			if peso(x) < peso(peor):
				peor = x
		Juego.hechos.erase(peor)
	var c: int = TIPOS[tipo][3]
	if c != 0:
		Juego.fiarse(barrio, c)
	return h


## Ha aparecido el cuerpo de quien se daba por desaparecido.
static func aparece(quien: String) -> void:
	for h: Dictionary in Juego.hechos:
		if h.t == "desaparicion" and h.q == quien:
			h.t = "crimen"


## Lo de anoche se sabe por la mañana, aunque nadie lo viera.
static func se_sabe(h: Dictionary) -> bool:
	return h.p or Juego.dia > int(h.d)


static func edad(h: Dictionary) -> int:
	return maxi(0, Juego.dia - int(h.d))


## Cuánto se habla de ello todavía.
static func peso(h: Dictionary) -> float:
	var x: Array = TIPOS[h.t]
	return x[0] * clampf(1.0 - edad(h) / (x[1] + 1.0), 0.0, 1.0)


## De 0 a 1: lo asustado que está un barrio. Lo de otros barrios llega amortiguado y todo se va pasando.
static func miedo(barrio: String) -> float:
	var s := 0.0
	for h: Dictionary in Juego.hechos:
		if se_sabe(h):
			var x: Array = TIPOS[h.t]
			s += x[2] * clampf(1.0 - edad(h) / (x[1] + 1.0), 0.0, 1.0) * (1.0 if h.b == barrio else .35)
	return clampf(s / 7.0, 0.0, 1.0)


## De qué se habla: lo más sonado primero.
static func sonado(barrios: Array, cuantos := 3) -> Array:
	var r: Array = Juego.hechos.filter(func(h: Dictionary) -> bool: return se_sabe(h) and peso(h) > 0.0 and (barrios.is_empty() or h.b in barrios))
	r.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return peso(a) > peso(b))
	return r.slice(0, cuantos)


static func cuando(h: Dictionary) -> String:
	var e := edad(h)
	if h.n:
		return ["Hace un rato", "Anoche", "Anteanoche"][e] if e < 3 else "Hace %d noches" % e
	return ["Hoy", "Ayer", "Anteayer"][e] if e < 3 else "Hace %d días" % e


static func contar(h: Dictionary) -> String:
	return (FRASES[h.t] as String).format({"cuando": cuando(h), "q": h.q if h.q != "" else "un hombre", "b": h.b, "s": SERVICIOS.get(h.s, "acudió a un aviso")})


static func cargar(v: Variant) -> Array:
	var r := []
	if v is Array:
		for h in v:
			if h is Dictionary and TIPOS.has(h.get("t")) and h.get("b") is String:
				r.append({"t": h.t, "b": h.b, "d": maxi(1, Juego.num(h.get("d"), 1)), "n": h.get("n") == true, "q": str(h.get("q", "")), "s": str(h.get("s", "")), "p": h.get("p") == true})
	return r.slice(-TOPE)

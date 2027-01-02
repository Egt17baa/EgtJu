# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## Lo que se puede probar sin abrir la ciudad ni tener los modelos: qué IA se elige según la memoria, el relevo y la resolución dinámica.

const GB := 1000000000
var mal := 0


func _ready() -> void:
	_rodar.call_deferred()


func _ok(que: String, bien: bool, dato: Variant = "") -> void:
	print("  ", "bien  " if bien else "FALLO ", que, "" if bien else "  " + str(dato))
	mal += int(not bien)


func _rodar() -> void:
	UI.automatico = true
	Juego.persistir = false
	_memoria()
	_seleccion()
	await _relevo()
	_escala()
	_cronica()
	_padron()
	_social()
	_director()
	_hora()
	_enfriar()
	print("RESULTADO modulos ", "OK" if mal == 0 else "FALLO")
	get_tree().quit(mal)


func _memoria() -> void:
	_ok("lee MemAvailable", Memoria.leer("MemTotal: 9 kB\nMemAvailable:    2048 kB\n", "MemAvailable") == 2097152)
	_ok("y no otras líneas", Memoria.leer("MemTotal:    2048 kB", "MemAvailable") == 0 and Memoria.leer("", "MemTotal") == 0)
	_ok("da una cifra en este equipo", Memoria.libre() > 0 and Memoria.total() > Memoria.libre(), [Memoria.libre(), Memoria.total()])
	if OS.get_name() == "Linux":      # las otras dos vías, que son las de Android
		var bien := Memoria.total()
		for via in [1, 2]:
			Memoria._via = via
			_ok("vía %d" % via, Memoria.total() == bien and Memoria._via == via, Memoria._via)
		Memoria._via = 0


func _seleccion() -> void:
	var m: Dictionary = Cerebro.MODELOS
	var los_dos := ["completa", "ligera"]
	_ok("con memoria de sobra, Gemma", Memoria.elegir(los_dos, m, 8 * GB) == "completa")
	_ok("si Gemma va justa y Qwen no, Qwen", Memoria.elegir(los_dos, m, int(3.5 * GB)) == "ligera")
	_ok("si solo está Gemma y cabe justa, Gemma", Memoria.elegir(["completa"], m, int(3.5 * GB)) == "completa")
	_ok("si solo está Gemma y no cabe, ninguna", Memoria.elegir(["completa"], m, 2 * GB) == "")
	_ok("Qwen justa antes que nada", Memoria.elegir(los_dos, m, int(1.7 * GB)) == "ligera")
	_ok("sin memoria, ninguna", Memoria.elegir(los_dos, m, GB) == "")
	_ok("si el sistema no lo dice, la elegida", Memoria.elegir(los_dos, m, 0) == "completa")
	_ok("sin candidatas, ninguna", Memoria.elegir([], m, 8 * GB) == "")
	Memoria.forzada = int(1.2 * GB)
	_ok("no se ofrece bajar Gemma si no cabría", Cerebro.adecuada() == "ligera")
	Memoria.forzada = 8 * GB
	_ok("y sí con memoria, salvo en aparatos pequeños", Cerebro.adecuada() == ("completa" if Memoria.total() >= 7 * GB else "ligera"))


## Con archivos rotos: ninguno carga, pero se prueban los dos y nada se queda colgado.
func _relevo() -> void:
	if not Cerebro.hay_motor():
		print("  (sin motor de IA: relevo no probado)")
		return
	for k: String in ["a", "b"]:
		var f := FileAccess.open("user://roto_%s.gguf" % k, FileAccess.WRITE)
		f.store_string("esto no es un modelo")
		f.close()
	Cerebro.rutas_prueba = {"completa": "user://roto_a.gguf", "ligera": "user://roto_b.gguf"}
	Cerebro._ajustes["ia"] = "completa"
	Memoria.forzada = GB
	var pedidas := Cerebro.descargando
	_ok("por adelantar no carga ni descarga nada", not await Cerebro.preparar(false) and Cerebro.descargando == pedidas, Cerebro.descargando)
	_ok("sin memoria no intenta cargar", not await Cerebro.preparar() and Cerebro.sin_memoria)
	_ok("y no culpa a los modelos", not Cerebro.fallo and not Cerebro.descartada("completa") and not Cerebro.descartada("ligera") and Cerebro.lista())
	Memoria.forzada = int(3.5 * GB)
	_ok("con la memoria justa le tocaría a Qwen", Cerebro._cabe() == "ligera", Cerebro._cabe())
	Memoria.forzada = 8 * GB
	_ok("con memoria le toca a Gemma", Cerebro._cabe() == "completa", Cerebro._cabe())
	_ok("dos archivos rotos: no carga", not await Cerebro.preparar())
	_ok("ha probado los dos y lo sabe", Cerebro.fallo and Cerebro.descartada("completa") and Cerebro.descartada("ligera") and not Cerebro._cargando)
	_ok("los vecinos vuelven a sus frases", not Cerebro.lista())
	Cerebro.perdonar()
	_ok("y se puede reintentar", Cerebro.lista())
	Cerebro._ajustes["ia"] = ""
	_ok("desactivada no carga ninguna", not Cerebro.lista())
	Cerebro.rutas_prueba = {}
	Cerebro._ajustes.erase("ia")
	Memoria.forzada = -1
	for k: String in ["a", "b"]:
		DirAccess.remove_absolute("user://roto_%s.gguf" % k)


## Hace pasar [param seg] segundos en un aparato que tarda [param cpu] s en la lógica y [param gpu] s en dibujar a resolución completa.
func _jugar(e: Escala, seg: float, cpu: float, gpu: float) -> void:
	while seg > 0.0:
		var dt := maxf(1.0 / minf(e.limite(), e.pantalla), maxf(cpu, gpu * e.escala * e.escala))
		e.medir(dt)
		seg -= dt


func _nueva(fps: int, hz: float, tope := 1.0) -> Escala:
	var e := Escala.new()
	e.pantalla = hz
	e.elegir_fps(fps)
	e.elegir_tope(tope)
	return e


## Cuántas veces cambia la resolución en ese rato.
func _cambios(e: Escala, segundos: int, cpu: float, gpu: float) -> int:
	var n := 0
	var antes := e.escala
	for k in segundos * 2:
		_jugar(e, .5, cpu, gpu)
		if e.escala != antes:
			n += 1
			antes = e.escala
	return n


func _escala() -> void:
	var e := _nueva(120, 120)
	_jugar(e, 300, .004, .007)
	_ok("si da 120, se queda en 120 a resolución completa", e.limite() == 120 and e.escala == 1.0, e.escala)
	e = _nueva(120, 120)
	_jugar(e, 60, .004, .0115)
	_ok("si falta gráfica, baja resolución y mantiene 120", e.limite() == 120 and e.escala < 1.0 and e.escala >= .8, e.escala)
	e = _nueva(120, 120)
	_jugar(e, 30, .0125, .005)
	_ok("si falta procesador, fija 60 sin perder resolución", e.limite() == 60 and e.escala == 1.0, [e.limite(), e.escala])
	_jugar(e, 400, .004, .005)
	_ok("y cuando puede, vuelve a 120", e.limite() == 120 and e.escala == 1.0, [e.limite(), e.escala])
	e = _nueva(60, 120)
	_jugar(e, 60, .005, .022)
	_ok("a 60 baja lo justo", 1.0 / (.022 * e.escala * e.escala) > 50.0 and e.escala > .7, e.escala)
	_jugar(e, 400, .005, .010)
	_ok("y recupera la resolución", e.escala == 1.0, e.escala)
	e = _nueva(60, 60)
	_jugar(e, 20, .030, .010)
	_ok("si a 60 el límite es el procesador, no empobrece la imagen", e.escala == 1.0, e.escala)
	e = _nueva(60, 60, .7)
	_jugar(e, 14, .030, .010)
	_ok("ni aunque llegue antes al mínimo", e.escala == .7, e.escala)
	e = _nueva(60, 60, .55)
	_jugar(e, 12, .030, .010)
	_ok("ni en calidad «Bajos»", e.escala == .55, e.escala)
	e = _nueva(120, 60)
	_jugar(e, 60, .004, .010)
	_ok("una pantalla de 60 no pide 120", e.escala == 1.0 and not e.a_60, e.escala)
	e = _nueva(120, 120, .55)
	_jugar(e, 30, .004, .050)
	_ok("si ni al mínimo llega a 120, fija 60", e.limite() == 60, e.escala)
	e = _nueva(60, 60)
	for k in 40:
		_jugar(e, 1.0, .004, .010)
		e.medir(.6)
	_ok("los tirones de carga no bajan la resolución", e.escala == 1.0, e.escala)
	e = _nueva(60, 60)
	_ok("si el límite es el procesador, en diez minutos apenas toca la resolución", _cambios(e, 600, .030, .010) <= 15)
	e = _nueva(60, 60)
	_jugar(e, 60, .005, .022)
	var c := _cambios(e, 600, .005, .022)
	_ok("si va justa de gráfica, encuentra su punto y se queda", c <= 8, c)
	_ok("en menús y pausa, 60", _nueva(120, 120).limite(false) == 60)


func _cronica() -> void:
	Juego._de_cero()
	Juego.fase = "noche"
	Juego.dia = 2
	var h := Cronica.anotar("desaparicion", "La Torre", {"q": "Andrés Lobo", "p": false})
	_ok("lo de esta noche aún no se sabe", not Cronica.se_sabe(h) and Cronica.sonado([]).is_empty() and Cronica.miedo("La Torre") == 0.0)
	Juego.fase = "dia"
	Juego.dia = 3
	_ok("por la mañana sí", Cronica.contar(h) == "Anoche desapareció Andrés Lobo; la última vez estaba en La Torre", Cronica.contar(h))
	var antes := Cronica.miedo("La Torre")
	Cronica.aparece("Andrés Lobo")
	_ok("si aparece el cuerpo, es un crimen y da más miedo", h.t == "crimen" and Cronica.miedo("La Torre") > antes)
	_ok("más miedo donde pasó que lejos", Cronica.miedo("La Torre") > Cronica.miedo("Colina Sur") and Cronica.miedo("Colina Sur") > 0.0)
	antes = Cronica.miedo("La Torre")
	Juego.dia = 6
	_ok("el miedo se va pasando", Cronica.miedo("La Torre") < antes)
	Juego.dia = 12
	_ok("y se olvida", Cronica.miedo("La Torre") == 0.0 and Cronica.sonado([]).is_empty())
	Cronica.anotar("requisa", "Gran Vía")
	_ok("quitar un coche cuesta confianza", Juego.confianza["Gran Vía"] == -1, Juego.confianza)
	Cronica.anotar("servicio", "Gran Vía", {"s": "incendio"})
	_ok("y ayudar la devuelve", Juego.confianza["Gran Vía"] == 0, Juego.confianza)
	for t: String in Cronica.TIPOS:
		_ok("se puede contar: " + t, not Cronica.contar({"t": t, "b": "La Torre", "d": 12, "n": false, "q": "", "s": "", "p": true}).contains("{"))
	for s: String in preload("res://scripts/dia.gd").SERVICIOS:
		_ok("hay frase para " + s, Cronica.SERVICIOS.has(s))
	Cronica.anotar("crimen", "La Torre", {"q": "Uno"})
	for k in 200:
		Cronica.anotar("requisa", "El Pinar")
	_ok("hay un tope y lo grave no se pierde", Juego.hechos.size() == Cronica.TOPE and Juego.hechos.any(func(x: Dictionary) -> bool: return x.t == "crimen" and x.q == "Uno"))
	_ok("sobrevive al guardado", Cronica.cargar(JSON.parse_string(JSON.stringify(Juego.hechos))) == Juego.hechos)
	_ok("y a un guardado estropeado", Cronica.cargar([3, {"t": "nada"}, {"t": "crimen"}, null]).is_empty() and Cronica.cargar("x").is_empty())


func _padron() -> void:
	Juego._de_cero()
	Juego.semilla = 77
	var a := Padron.todos().duplicate(true)
	Juego.semilla = 78
	var b := Padron.todos().duplicate(true)
	Juego.semilla = 77
	_ok("la misma partida, la misma gente", Padron.todos() == a and a != b and a.size() == Padron.CUANTOS)
	_ok("las casas y los trabajos existen", a.all(func(v: Dictionary) -> bool: return Ciudad.existe(v.casa) and Ciudad.existe(v.trabajo) and Ciudad.existe(v.ocio)))
	_ok("los lazos son de ida y vuelta", a.all(func(v: Dictionary) -> bool: return v.lazos.all(func(l: Array) -> bool: return l[0] != v.id and a[l[0]].lazos.any(func(m: Array) -> bool: return m[0] == v.id))))
	_ok("casi todos tienen a alguien", a.filter(func(v: Dictionary) -> bool: return not v.lazos.is_empty()).size() > 80)
	var tajo := a.filter(func(v: Dictionary) -> bool: return Padron.sitio(v, 11.0)[0] in ["trabajo", "descanso"]).size()
	_ok("a las once trabaja más que a las diez de la noche", tajo > 40 and tajo > 2 * a.filter(func(v: Dictionary) -> bool: return Padron.sitio(v, 22.0)[0] in ["trabajo", "descanso"]).size(), tajo)
	_ok("de madrugada casi nadie está en la calle", a.filter(func(v: Dictionary) -> bool: return Padron.sitio(v, 27.5)[2]).size() < 30, a.filter(func(v: Dictionary) -> bool: return Padron.sitio(v, 27.5)[2]).size())
	# un rumor: pasa algo leve donde vive un amigo, y al día siguiente ya lo sabe
	Juego.dia = 3
	var boca: Dictionary = a.filter(func(v: Dictionary) -> bool: return v.lazos.size() == 1 and Ciudad.barrio(Ciudad.centro(a[v.lazos[0][0]].casa)) not in [Ciudad.barrio(Ciudad.centro(v.casa)), Ciudad.barrio(Ciudad.centro(v.trabajo))])[0]
	var amigo: Dictionary = a[boca.lazos[0][0]]
	Juego.hechos = []
	Cronica.anotar("servicio", Ciudad.barrio(Ciudad.centro(amigo.casa)), {"s": "incendio"})
	_ok("el mismo día no le ha llegado", Padron.enterado(boca).is_empty() and Padron.enterado(amigo).size() == 1)
	Juego.dia = 4
	var r := Padron.enterado(boca)
	_ok("al siguiente sí, y sabe por quién", r.size() == 1 and r[0][1] == amigo.nombre, r)
	Juego.vecinos = {"3": {"visto": 2}, "5": {"visto": 2, "hablado": true, "rel": 2}}
	var v := Padron.cargar(JSON.parse_string(JSON.stringify(Padron.resumen())))
	_ok("se guarda solo a quien conoces", v.size() == 1 and v["5"].hablado == true and int(v["5"].rel) == 2, v)
	_ok("un guardado raro no rompe", Padron.cargar({"999": {}, "x": {}, "4": 3}).is_empty() and Padron.cargar(null).is_empty())


## Lo que un vecino cuenta sale de los hechos, y su opinión también.
func _social() -> void:
	Juego._de_cero()
	Juego.semilla = 77
	Juego.dia = 3
	var v: Dictionary = Padron.todos().filter(func(x: Dictionary) -> bool: return x.caracter != "miedoso" and x.opina == 0)[0]
	var suyo := Ciudad.barrio(Ciudad.centro(v.casa))
	_ok("sin hechos, piensa lo suyo", Padron.opinion(v) == 0, Padron.opinion(v))
	Juego.hechos = []
	Cronica.anotar("asalto", suyo)
	_ok("si atacan a un vecino, al Justiciero lo quiere menos", Padron.opinion(v) == -1, Padron.opinion(v))
	Juego.hechos = []
	for i in 3:
		Cronica.anotar("fallo", suyo)
	_ok("si la policía falla, lo entiende más", Padron.opinion(v) == 1, Padron.opinion(v))
	_ok("hay frases para cada hecho y cada voz", Cronica.TIPOS.keys().all(func(t: String) -> bool: return Vecinos.RUMOR.has(t) and Vecinos.RUMOR[t].size() == 4) and Vecinos.RUMOR[""].size() == 4)
	var n := Npc.new()
	n.mente = Mente.new(n, 1)
	n.vecino = v.id
	n.mente.recuerdo = {}
	_ok("sin haber hablado no hay última vez", Persona.antes(n) == "")
	n.mente.recuerdo["ultima"] = {"dia": 1, "temas": ["el Justiciero"], "fin": "mal"}
	var t := Persona.antes(n)
	_ok("recuerda cuándo, de qué y cómo acabó", "hace 2 días" in t and "el Justiciero" in t and "mal" in t, t)
	n.mente.recuerdo = {"ultima": {"temas": 4}}
	_ok("un recuerdo raro no rompe", Persona.antes(n) != "")
	Juego.hechos = []
	Cronica.anotar("crimen", suyo, {"q": "Nadie Conocido"})
	Juego.dia = 4
	var r := Vecinos.rumor(n, suyo)
	_ok("el rumor es el hecho, no un invento", r.get("q") == "Nadie Conocido" and r.b == suyo, r)
	var dato := "Anoche mataron a Nadie Conocido en Gran Vía"
	_ok("si la IA lo cuenta, no se repite", Persona.rematar("Anoche cayó Nadie Conocido.", dato) == "Anoche cayó Nadie Conocido.")
	_ok("si se va por las ramas, lo cuentan las reglas", Persona.rematar("Hace viento.", dato) == "Hace viento. En fin: anoche mataron a Nadie Conocido en Gran Vía.", Persona.rematar("Hace viento.", dato))
	_ok("la IA recibe lo mismo", Persona.hechos(n, suyo).any(func(x: String) -> bool: return "Nadie Conocido" in x))
	for p in n.get_property_list():      # lo que cuelga de él fuera del árbol no se va solo
		if not p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			continue
		var o: Variant = n.get(p.name)
		if o is Node and is_instance_valid(o) and o != n and o.get_parent() == null:
			o.free()
	n.free()


## El director mira lo que ha pasado, y todas las decisiones posibles llevan a algún sitio.
func _director() -> void:
	Juego._de_cero()
	Juego.dia = 3
	var azar := RandomNumberGenerator.new()
	azar.seed = 5
	_ok("sin crimen casi no toca escena del crimen", Director.puntuar("escena", false) < .5)
	Juego.hechos = [{"t": "crimen", "b": "Gran Vía", "d": 2, "n": true, "q": "X", "s": "", "p": true}]
	_ok("con un crimen reciente, sí", Director.puntuar("escena", false) > 2.0)
	_ok("si llueve no hay bañistas", Director.puntuar("rescate", true) < Director.puntuar("rescate", false))
	var r := Director.repartir(["a", "b", "c"], 2, false, azar)
	_ok("dos servicios distintos", r.size() == 2 and r[0] != r[1], r)
	var mudas := 0
	var hablado := {}
	for rey in [false, true]:
		for k in 27:
			for orden: Array in [["vega", "leo", "amparo"], ["amparo", "leo", "vega"]]:
				Juego._de_cero()
				Juego.victimas = [0]
				var ops := [k % 3, k / 3 % 3, k / 9 % 3]
				for paso in 3:
					if rey and paso == 1:
						Juego.victimas = [0, Director._rey()]
					Juego.dia += 2
					for q: String in orden:
						var e := Director.escena(q)
						var d := Director.decidir(q, ops[paso], Director.GENTE[q].barrio) if e.size() == 3 and e[2].size() == 3 else [[], ""]
						mudas += int(d[0].is_empty())
						for f: Array in (e[0] if not e.is_empty() else []) + d[0]:
							hablado[f[1]] = true
				mudas += int(Director.quien_toca() != "")
	_ok("ninguna rama de las historias se queda muda", mudas == 0, mudas)
	var fuente := FileAccess.get_file_as_string("res://scripts/director.gd")
	var escritas := {}
	var re := RegEx.create_from_string("\\[\"(Vega|Leo|Amparo)\", \"([^\"]+)\"\\]")
	for m in re.search_all(fuente):
		escritas[m.get_string(2)] = true
	var nunca := escritas.keys().filter(func(t: String) -> bool: return not hablado.has(t))
	_ok("y no hay frases que nunca salgan", escritas.size() > 40 and nunca.is_empty(), nunca)
	var v := Director.cargar(JSON.parse_string(JSON.stringify(Juego.historias)))
	Juego._de_cero()
	Juego.dia = 9
	Juego.victimas = [Director._rey()]
	Director.estado("vega").paso = 3
	Director.estado("leo").paso = 3
	_ok("Amparo no denuncia a un muerto", Director.quien_toca() == "", Director.quien_toca())
	Director.estado("amparo").merge({"paso": 2, "trato": "papeles"}, true)
	_ok("ni se le dice que nadie ha muerto", not "morir" in Director.escena("amparo")[1], Director.escena("amparo")[1])
	Juego.victimas = []
	Director.estado("amparo").merge({"paso": 1, "trato": ""}, true)
	_ok("sin denuncia nadie pide que la retire", Director.escena("amparo")[0].size() == 1)
	Director.estado("amparo").trato = "denuncia"
	_ok("y con denuncia, sí", Director.escena("amparo")[0].size() == 2)
	_ok("las historias se guardan", v.size() == 3 and v.vega.paso == 3 and v.amparo.trato is String, v)
	_ok("unas historias rotas no rompen", Director.cargar({"vega": 3, "leo": {"paso": 99}}).leo.paso == 3 and Director.cargar(null).is_empty())
	var roto := {"paso": null, "desde": [], "trato": "denuncia"}
	_ok("ni unos números que no lo son", Director.cargar({"amparo": roto}).amparo.paso == 0 and GranVia.cargar({"trato": "suelto", "dia": {}}).dia == 1 and Cronica.cargar([{"t": "crimen", "b": "x", "d": null}])[0].d == 1)
	_ok("ni en lo que recuerdan los vecinos", Padron.cargar({"3": {"rel": [], "visto": null, "ultima": {"dia": "x"}}})["3"].rel == 0)


func _enfriar() -> void:
	Juego._de_cero()
	Juego.fase = "dia"
	Juego.hora = 8.0
	Juego.pruebas = {"testigos": 50, "coartada": 8, "patron": 7, "cuerpo": 6, "camaras": 10}
	Juego.limpio = 0.0
	Juego.pasar(.5)
	_ok("media hora no basta", Juego.total_pruebas() == 81)
	Juego.pasar(3.6)
	_ok("cada hora limpia baja un poco", Juego.total_pruebas() in range(72, 76), Juego.total_pruebas())
	Juego.pasar(.8)
	Juego.sumar_prueba("testigos", 3)
	var t := Juego.total_pruebas()
	Juego.pasar(.9)
	_ok("si la lías, vuelve a empezar la cuenta", Juego.total_pruebas() == t)
	_ok("un buen servicio baja más", Juego.enfriar(6, .2) >= 9)
	for k in 60:
		Juego.enfriar(6, .2)
	_ok("los crímenes, los cuerpos y las cámaras no se olvidan", Juego.total_pruebas() == 23 and Juego.pruebas.patron == 7, Juego.pruebas)
	Juego.pruebas.testigos = 60
	Juego.hora = 8.0
	Juego.aflojado = 0
	Juego.limpio = 0.0
	for k in 110:
		Juego.pasar(.1)
	_ok("un día entero quieto baja cuatro veces y no más", Juego.pruebas.testigos in range(48, 53), Juego.pruebas.testigos)
	Juego.hora = 19.9
	Juego.pruebas.testigos = 20
	Juego.pasar(50.0)
	_ok("esperar de brazos cruzados al final del turno no sirve", Juego.pruebas.testigos == 20)
	Juego.fase = "noche"
	Juego.hora = 21.0
	Juego.pasar(5.0)
	_ok("de noche no baja", Juego.pruebas.testigos == 20)


func _hora() -> void:
	var m := Clima.luz_a(12.0)
	_ok("a mediodía, la luz de siempre", m[0].is_equal_approx(Color(1, .95, .88)) and m[1] == 1.0 and m[2].is_equal_approx(Color.WHITE), m)
	var salto := 0.0
	var antes := Clima.luz_a(7.0)
	for k in 140:
		var l := Clima.luz_a(7.0 + k * .1)
		salto = maxf(salto, maxf(absf(l[0].b - antes[0].b), absf(l[1] - antes[1])))
		antes = l
	_ok("la luz cambia sin saltos", salto < .03, salto)
	_ok("al caer la tarde, más cálida y más baja", antes[0].b < .6 and antes[1] < .8, antes)
	_ok("la Gran Vía suena más que El Pinar", Sonido.bullicio("Gran Vía", 12.0) > Sonido.bullicio("El Pinar", 12.0) + 5.0)
	_ok("de madrugada se apaga", Sonido.bullicio("Gran Vía", 27.0) < Sonido.bullicio("Gran Vía", 21.5) - 5.0)
	for q: Vector3 in [Vector3(20, 0, 31), Vector3(-70, 0, 12), Vector3(3, 0, -45)]:
		var e := Transicion.calle(q)
		var n := Ciudad.cruce(Vector2i(roundi(q.x / Ciudad.PASO + 4.5), roundi(q.z / Ciudad.PASO + 4.5)))
		_ok("la cámara del cambio de turno sube por el centro de la calle", is_equal_approx(e[0].x, n.x) or is_equal_approx(e[0].z, n.z))
	_ok("las terrazas se callan tras un susto y luego vuelven", Rincones.gente(20.0, 0.0, 90.0) == 0.0 and Rincones.gente(20.0, 0.0, 0.0) == 1.0)
	_ok("de madrugada no queda nadie en la terraza", Rincones.gente(27.0, 0.0, 0.0) == 0.0 and Rincones.gente(24.5, 0.0, 0.0) > 0.0)
	_ok("lloviendo hay menos gente fuera", Rincones.gente(20.0, 1.0, 0.0) < .3)
	_ok("a la hora de la siesta baja", Sonido.bullicio("Gran Vía", 15.0) < Sonido.bullicio("Gran Vía", 12.0))

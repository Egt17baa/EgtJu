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

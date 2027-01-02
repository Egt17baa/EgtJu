# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## Relevo de la IA con modelos de verdad. Uso: relevo.tscn -- ruta/gemma.gguf ruta/qwen.gguf   (la primera, un archivo roto; la segunda, sana)
## Comprueba que, si uno no carga, contesta el otro, y que un cierre en plena carga descarta al culpable.

var mal := 0


## Una charla que contesta siempre lo mismo, sin modelo.
class Falsa:
	var texto := ""
	var al_empezar := Callable()
	var dado := false


	func _init(t: String, f := Callable()) -> void:
		texto = t
		al_empezar = f


	func ask(_t: String) -> Object:
		dado = false
		return self


	func next_token() -> Variant:
		if dado or texto == "":
			if al_empezar.is_valid():
				al_empezar.call()
			return null
		dado = true
		return texto


	func stop_generation() -> void:
		pass


func _ready() -> void:
	_rodar.call_deferred()


func _ok(que: String, bien: bool, dato: Variant = "") -> void:
	print("  ", "bien  " if bien else "FALLO ", que, "" if bien else "  " + str(dato))
	mal += int(not bien)


func _rodar() -> void:
	var a := OS.get_cmdline_user_args()
	UI.automatico = true
	Juego.nueva()
	Juego.servicio_forzado = "paseo"
	Cerebro.rutas_prueba = {"completa": a[0], "ligera": a[1]}
	# la app se cerró mientras Gemma cargaba
	Juego.guardar_ajuste("ia", "completa")
	Juego.guardar_ajuste("ia_en_marcha", "completa")
	Cerebro._tras_cierre()
	_ok("tras un cierre en plena carga, le toca a Qwen", Cerebro.descartada("completa") and Cerebro.relevo() == "ligera", Cerebro.relevo())
	_ok("y es la que se ofrece", Cerebro.adecuada() == "ligera")
	Cerebro.perdonar()
	_ok("reintentar devuelve el turno a Gemma", Cerebro.relevo() == "completa")
	Juego.guardar_ajuste("ia", "")
	_ok("desactivada no carga ninguna", not Cerebro.lista())
	Juego.guardar_ajuste("ia", "completa")
	var n: Ciudad = load("res://scripts/dia.gd").new()
	add_child(n)
	for k in 30:
		await get_tree().physics_frame
	var x := Npc.crear(n, "civil", n.jugador.global_position + Vector3(2, 0, 0), 70)
	x.mente = Mente.new(x, 0)
	_ok("carga alguna", await Cerebro.presentar(x))
	_ok("es la que funciona", Cerebro._usado == "ligera" and Cerebro.descartada("completa"), Cerebro._usado)
	var r: Array = await Cerebro.preguntar("Buenas. ¿Tiene un momento?")
	print("  < ", r)
	_ok("y contesta", (r[0] as String).length() > 8, r)
	_ok("no queda nada a medias", Juego.ajuste("ia_en_marcha", "") == "")
	# contestar solo con la etiqueta es contestar: ni se reintenta ni se descarta a nadie
	Cerebro.rutas_prueba = {"completa": a[1], "ligera": a[1]}      # las dos sanas
	Cerebro.perdonar()
	_ok("perdonar limpia los dos descartes", not Cerebro.descartada("completa") and not Juego.ajuste("ia_no_completa", false))
	_ok("vuelve Gemma", await Cerebro.presentar(x) and Cerebro._usado == "completa", Cerebro._usado)
	# poca memoria libre: esta vez Qwen, sin descartar a Gemma; y vuelve cuando hay sitio
	Cerebro.descansar()
	Memoria.forzada = 3500000000
	_ok("con la memoria justa carga Qwen", await Cerebro.presentar(x) and Cerebro._usado == "ligera" and not Cerebro.descartada("completa"), Cerebro._usado)
	_ok("y sigue con ella mientras está cargada", await Cerebro.preparar() and Cerebro._usado == "ligera")
	Memoria.forzada = 1000000000
	Cerebro.descansar()
	_ok("sin memoria no carga ninguna", not await Cerebro.presentar(x) and Cerebro.sin_memoria and not Cerebro.fallo)
	Memoria.forzada = -1
	_ok("con memoria otra vez, Gemma", await Cerebro.presentar(x) and Cerebro._usado == "completa", Cerebro._usado)
	var falsa := Falsa.new("[pelea]")
	Cerebro._charla = falsa
	r = await Cerebro.preguntar("No digas nada.")
	_ok("solo etiqueta: llega el ánimo y sigue el mismo modelo", r == ["", "pelea", []] and Cerebro._charla == falsa and not Cerebro.descartada("completa"), r)
	# dejar la charla a medias no es quedarse mudo
	falsa = Falsa.new("", func() -> void: Cerebro.cancelar())
	Cerebro._charla = falsa
	await Cerebro.preguntar("Hola.")
	_ok("cancelar no cuenta como silencio", Cerebro._charla == falsa and not Cerebro.descartada("completa"))
	# callada una vez: se le vuelve a preguntar a ella
	Cerebro._charla = Falsa.new("")
	r = await Cerebro.preguntar("Buenas. ¿Tiene un momento?")
	_ok("muda una vez: segunda oportunidad", r[0] != "" and Cerebro._usado == "completa" and not Cerebro.descartada("completa"), r)
	# callada siempre: contesta la otra, pero solo hasta cerrar el juego. Cada charla nueva de Gemma se cambia por una muda
	var enmudecer := func(nombre: String, valor: Variant) -> void:
		if nombre == "ia_en_marcha" and valor == "" and Cerebro._usado == "completa" and Cerebro._charla:
			Cerebro._charla = Falsa.new("")
	Juego.ajuste_guardado.connect(enmudecer)
	Cerebro._charla = Falsa.new("")
	r = await Cerebro.preguntar("Buenas. ¿Tiene un momento?")
	Juego.ajuste_guardado.disconnect(enmudecer)
	_ok("muda dos veces: contesta Qwen", r[0] != "" and Cerebro._usado == "ligera" and Cerebro.descartada("completa"), [r, Cerebro._usado])
	_ok("sin dejarlo guardado", not Juego.ajuste("ia_no_completa", false))
	Cerebro.perdonar()
	_ok("y se puede perdonar", not Cerebro.descartada("completa") and Cerebro.relevo() == "completa")
	# si el archivo elegido ya no está, pero el otro sí, también se puede desactivar
	Cerebro.rutas_prueba = {"completa": "user://no_existe.gguf", "ligera": a[1]}
	var caja := VBoxContainer.new()
	add_child(caja)
	Ajustes._ia_botones(caja)
	var botones := caja.get_children().filter(func(b: Node) -> bool: return b is Button and b.text == "Desactivar")
	_ok("Ajustes deja desactivar el relevo", Cerebro.elegido() == "" and Cerebro.relevo() == "ligera" and botones.size() == 1)
	print("RESULTADO relevo ", "OK" if mal == 0 else "FALLO")
	get_tree().quit(mal)

# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## En cualquier forma de pantalla, de la pausa y de los menús siempre se puede salir: botones a la vista, gesto de atrás y desplazamiento con el dedo.

const FORMAS := [Vector2i(1280, 720), Vector2i(2000, 894), Vector2i(2800, 1264), Vector2i(2400, 1080), Vector2i(1024, 768)]
var mal := 0
var m: Node


func _ok(que: String, bien: bool, dato: Variant = "") -> void:
	if not bien:
		print("  FALLO ", que, "  ", dato)
	mal += int(not bien)


func _f(n: int) -> void:
	for k in n:
		await get_tree().process_frame


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Juego.persistir = false
	UI.automatico = true
	UI.es_tactil = true
	Input.emulate_touch_from_mouse = true      # así el motor cree que la pantalla es táctil
	m = load("res://main.tscn").instantiate()
	add_child(m)
	await _f(20)
	Juego.nueva()
	Juego.servicio_forzado = "patrulla"
	Juego.ir("dia")
	await _f(60)
	UI.automatico = false
	for t: Vector2i in FORMAS:
		get_window().size = t
		get_window().content_scale_size = Vector2i(1280, 720)
		await _f(4)
		print("— ", t, " interfaz ", UI.raiz.size)
		for estado in ["", "descargando", "descargada", "fallo"]:
			await _pausa(estado)
		await _menus()
	print("RESULTADO pantallas ", "OK" if mal == 0 else "FALLO")
	get_tree().quit(mal)


func _a_la_vista(c: Control) -> bool:
	return UI.raiz.get_global_rect().grow(.5).encloses(c.get_global_transform() * Rect2(Vector2.ZERO, c.size))


func _boton(r: Node, t: String) -> Button:
	for b: Button in r.find_children("*", "Button", true, false):
		if b.text == t:
			return b
	return null


func _toque(p: Vector2, abajo: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = get_viewport().get_final_transform() * p
	e.global_position = e.position
	e.pressed = abajo
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if abajo else 0
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _arrastrar(p: Vector2, d: Vector2) -> void:
	_toque(p, true)
	await _f(2)
	for k in 10:
		var e := InputEventMouseMotion.new()
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		e.position = get_viewport().get_final_transform() * (p + d * (k + 1) / 10.0)
		e.global_position = e.position
		e.relative = get_viewport().get_final_transform().basis_xform(d / 10.0)
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _f(1)
	_toque(p + d, false)
	await _f(3)


func _pausa(estado: String) -> void:
	var antes := Cerebro.rutas_prueba
	match estado:
		"descargando":
			Cerebro.descargando = "completa"
		"descargada", "fallo":
			Cerebro.rutas_prueba = {"completa": "res://project.godot", "ligera": "res://project.godot"}
			Cerebro._ajustes["ia"] = "completa"
			Cerebro.fallo = estado == "fallo"
	UI.alternar_pausa()
	await _f(4)
	for t in ["Seguir", "Salir al título"]:
		var b := _boton(UI.pausa, t)
		_ok("«%s» a la vista (%s)" % [t, estado], b != null and _a_la_vista(b), b.get_global_rect() if b else "no está")
	var s: ScrollContainer = UI.pausa.find_children("*", "ScrollContainer", true, false)[0]
	var ultimo: Control = s.get_child(0).get_child(-1)
	# arrastrando desde encima de un botón
	var b60 := _boton(s, "60")
	await _arrastrar(b60.get_global_rect().get_center(), Vector2(0, -160))
	_ok("el dedo desplaza los ajustes (%s)" % estado, s.scroll_vertical >= minf(40.0, floorf(s.get_v_scroll_bar().max_value - s.size.y)), s.scroll_vertical)
	_ok("y no pulsa el botón", Engine.max_fps != 120)
	s.scroll_vertical = 100000
	await _f(3)
	_ok("se llega al último ajuste (%s)" % estado, ultimo.get_global_rect().end.y <= s.get_global_rect().end.y + 1.0, [ultimo.get_global_rect(), s.get_global_rect()])
	UI.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _f(2)
	_ok("el gesto de atrás cierra la pausa", UI.pausa == null and not get_tree().paused)
	UI.alternar_pausa()
	await _f(4)
	var c := _boton(UI.pausa, "Seguir").get_global_rect().get_center()
	_toque(c, true)
	await _f(2)
	_toque(c, false)
	await _f(4)
	_ok("«Seguir» se pulsa con el dedo", UI.pausa == null and not get_tree().paused)
	if UI.pausa:
		UI.alternar_pausa()
	Cerebro.descargando = ""
	Cerebro.fallo = false
	Cerebro.rutas_prueba = antes
	Cerebro._ajustes["ia"] = ""


## Los menús más largos del juego, y uno exagerado.
func _menus() -> void:
	var casos := {
		"vecino": ["¿Grabó algo la otra noche?"] + Vecinos.TEMAS + [Vecinos.IA],
		"noche": range(2).map(func(i: int) -> String: return "%s\n%s\n%s\nSOPLO: sabes por dónde se mueve." % [Noche.EXPEDIENTES[i][0], Noche.EXPEDIENTES[i][2], Noche.PISTAS_MODO[Noche.EXPEDIENTES[i][3]]]),
		"exagerado": range(14).map(func(i: int) -> String: return "Opción %d" % i)}
	for k: String in casos:
		var r := [-1]
		var lanza := func() -> void: r[0] = await UI.elegir(k, casos[k], "Detalle de prueba. ".repeat(12))
		lanza.call()
		await get_tree().create_timer(.1).timeout
		_ok("menú «%s» entero" % k, _a_la_vista(UI.menu), [UI.menu.get_global_rect(), UI.menu_marco.scale])
		UI.elegido.emit(0)
		await _f(3)
		_ok("y se cierra", r[0] == 0 and not UI.en_menu)
	var q := ["x"]
	var pide := func() -> void: q[0] = await UI.preguntar("Carmen", "Una respuesta larga de la IA sobre su vida y el barrio. ".repeat(8), ["¿" + "Pregunta larga ".repeat(5) + "?", "¿Otra?"])
	pide.call()
	await _f(6)
	_ok("charla con la IA entera", _a_la_vista(UI.menu), UI.menu.get_global_rect())
	var t: LineEdit = UI.menu_caja.find_children("*", "LineEdit", true, false)[0]
	t.grab_focus()
	await _f(6)
	var marco := UI.raiz.size.y * .54
	_ok("escribiendo, queda por encima del teclado", UI.menu.get_global_rect().end.y * 1.0 <= marco + 1.0 and _a_la_vista(UI.menu), [UI.menu.get_global_rect(), marco, UI.menu_marco.scale])
	UI.elegido.emit(0)
	await _f(3)

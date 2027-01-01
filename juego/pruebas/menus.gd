# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## Encadena menús pulsando de verdad los botones (ratón, dedo y teclado), como al elegir víctima y luego equipo.
## Con la versión final y MALLOC_PERTURB_=165, usar un botón ya destruido cierra el juego.

var elegidas: Array[int] = []


func _ready() -> void:
	Juego.persistir = false
	_cadena()
	for k in 90:
		await _f(3)
		if not UI.en_menu:
			break
		var botones: Array[Button] = []
		for h in UI.menu_caja.get_children():
			if h is Button and not h.is_queued_for_deletion():
				botones.append(h)
		_pulsar(botones[k % botones.size()], k % 3)
	await _f(5)
	var bien := elegidas.size() == 30 and not UI.en_menu and await _residual()
	print("RESULTADO menus ", "OK" if bien else "MAL", " ", elegidas.size())
	get_tree().quit(0 if bien else 1)


## La pulsación de más al pasar un diálogo no elige en el menú que sale detrás.
func _residual() -> bool:
	var bien := true
	for como in 3:
		var r := [-1]
		var hablar := func() -> void:
			await UI.decir("", "Prueba.", [])
			r[0] = await UI.elegir("¿Qué camino tomas?", ["Uno", "Dos"])
		hablar.call()
		await _f(2)
		UI.lb_texto.visible_ratio = 1.0
		var e := InputEventKey.new()
		e.keycode = KEY_SPACE
		e.physical_keycode = KEY_SPACE
		for k in 2:
			e.pressed = k == 0
			Input.parse_input_event(e.duplicate())
			Input.flush_buffered_events()
		await _f(3)
		var b: Button = UI.menu_caja.get_children().filter(func(h: Node) -> bool: return h is Button)[1]
		_pulsar(b, como)
		await _f(5)
		var solo: bool = r[0] == -1 and UI.en_menu
		await get_tree().create_timer(.6).timeout
		_pulsar(b, como)
		await _f(5)
		print("  modo %d: la primera se ignora %s, la segunda elige %d" % [como, solo, r[0]])
		bien = bien and solo and r[0] == 1
	return bien


func _f(n: int) -> void:
	for k in n:
		await get_tree().process_frame


func _cadena() -> void:
	for k in 30:
		elegidas.append(await UI.elegir("Menú %d" % k, ["Uno", "Dos\ncon dos líneas", "Tres"], "Detalle"))


func _pulsar(b: Button, como: int) -> void:
	var p := get_viewport().get_final_transform() * b.get_global_rect().get_center()      # en píxeles de la ventana, que sin pantalla es diminuta
	for baja in [true, false]:
		if como == 0:
			b.grab_focus()
			var e := InputEventKey.new()
			e.keycode = KEY_ENTER
			e.physical_keycode = KEY_ENTER
			e.pressed = baja
			Input.parse_input_event(e)
		elif como == 1:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.position = p
			e.global_position = p
			e.pressed = baja
			Input.parse_input_event(e)
		else:
			var e := InputEventScreenTouch.new()
			e.position = p
			e.pressed = baja
			Input.parse_input_event(e)
		Input.flush_buffered_events()

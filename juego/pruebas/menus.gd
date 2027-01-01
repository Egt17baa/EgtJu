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
	print("RESULTADO menus ", "OK" if elegidas.size() == 30 and not UI.en_menu else "MAL", " ", elegidas.size())
	get_tree().quit(0 if elegidas.size() == 30 else 1)


func _f(n: int) -> void:
	for k in n:
		await get_tree().process_frame


func _cadena() -> void:
	for k in 30:
		elegidas.append(await UI.elegir("Menú %d" % k, ["Uno", "Dos\ncon dos líneas", "Tres"], "Detalle"))


func _pulsar(b: Button, como: int) -> void:
	var p := b.get_global_rect().get_center()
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

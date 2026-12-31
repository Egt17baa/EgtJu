# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## Comprueba los controles táctiles con toques simulados.
## Uso: godot --headless --fixed-fps 60 --path juego pruebas/toques.tscn

var mal := 0


func _comprobar(que: String, ok: bool) -> void:
	print("  ", "ok   " if ok else "FALLO", " ", que)
	mal += 0 if ok else 1


func _toque(i: int, p: Vector2, abajo: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = abajo
	Input.parse_input_event(e)
	await _f(3)


func _arrastre(i: int, p: Vector2, r: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = p
	e.relative = r
	Input.parse_input_event(e)
	await _f(3)


func _f(n: int) -> void:
	for k in n:
		await get_tree().physics_frame


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Juego.persistir = false
	UI.automatico = true
	UI.es_tactil = true
	var m: Node = load("res://main.tscn").instantiate()
	add_child(m)
	await _f(20)
	Juego.ruta = "bueno"
	Juego.ir("granja")
	await _f(40)
	var j: Jugador = m.nivel.jugador
	var b: Dictionary = UI.tactil.botones
	print("ventana ", get_window().size, " interfaz ", UI.raiz.size)
	var x := get_viewport().get_final_transform() * UI.raiz.get_global_transform_with_canvas()
	_comprobar("controles visibles", UI.tactil.visible)
	var a := j.global_position
	await _toque(0, x * Vector2(150, 500), true)
	await _arrastre(0, x * Vector2(150, 420), Vector2(0, -80))
	await _f(40)
	_comprobar("el joystick mueve", j.global_position.distance_to(a) > 1.0)
	var g := j.guinada
	await _toque(1, x * Vector2(800, 300), true)
	await _arrastre(1, x * Vector2(900, 300), Vector2(100, 0))
	_comprobar("la cámara gira mientras se camina", absf(j.guinada - g) > 0.1)
	await _toque(2, x * b["agachar"][0], true)
	_comprobar("sigilo", j.agachado)
	await _toque(2, x * b["agachar"][0], false)
	await _toque(0, x * Vector2(150, 420), false)
	_comprobar("al soltar se detiene", Juego.mover == Vector2.ZERO)
	await _toque(3, x * b["accion"][0], true)
	_comprobar("acción pulsada", Input.is_action_pressed("accion"))
	await _toque(4, x * b["pausa"][0], true)
	_comprobar("pausa", get_tree().paused and UI.pausa != null)
	_comprobar("la pausa suelta los botones", not Input.is_action_pressed("accion"))
	UI.alternar_pausa()
	await _f(3)
	_comprobar("se reanuda", not get_tree().paused)
	print("RESULTADO toques ", "OK" if mal == 0 else "FALLO")
	get_tree().quit(mal)

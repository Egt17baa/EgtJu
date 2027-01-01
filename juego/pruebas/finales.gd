# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## Los finales con guardado de verdad. Lanzar con XDG_DATA_HOME en una carpeta vacía: escribe la partida y los ajustes.
## Uso: XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 --path juego pruebas/finales.tscn

var mal := 0


func _comprobar(que: String, ok: bool) -> void:
	print("  ", "ok   " if ok else "FALLO", " ", que)
	mal += 0 if ok else 1


func igual_a(b: PackedByteArray) -> bool:
	return FileAccess.get_file_as_bytes(Juego.ARCHIVO) == b


func _f(n: int) -> void:
	for k in n:
		await get_tree().process_frame


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if FileAccess.file_exists(Juego.ARCHIVO) or FileAccess.file_exists(Juego.AJUSTES):
		print("RESULTADO finales FALLO: ya hay datos guardados, usa una carpeta vacía")
		get_tree().quit(1)
		return
	UI.automatico = true
	var menu: Control = load("res://scripts/menu.gd").new()
	add_child(menu)
	var botones := func() -> int:
		menu.abrir("Finales")
		return menu.caja.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Jugar este final").size()
	var sin_archivo := func() -> bool: return not FileAccess.file_exists(Juego.ARCHIVO)
	_comprobar("sin partida ya se pueden jugar los dos", botones.call() == 2)
	# una partida a medias: jugar los finales desde el menú no cambia ni un byte
	Juego.nueva()
	Juego.dinero = 777
	Juego.ir("noche")
	var antes := FileAccess.get_file_as_bytes(Juego.ARCHIVO)
	var igual := func() -> bool: return FileAccess.get_file_as_bytes(Juego.ARCHIVO) == antes and not antes.is_empty()
	Juego.fase = "titulo"
	_comprobar("con una partida a medias, también", botones.call() == 2)
	Juego.ir_a_final("malo")
	_comprobar("empieza de cero, sin cargarla", Juego.fase == "venganza" and Juego.ruta == "malo" and Juego.dinero == 80 and Juego.traidores_muertos == 0)
	Juego.traidores_muertos = 2
	Juego.guardar()      # lo que hace venganza.gd con cada traidor
	Juego.ir("fin_malo")
	_comprobar("y no la toca mientras se juega", igual.call())
	UI.responder = func(_t: String, _o: Array) -> int: return 1
	await Juego.terminar()
	_comprobar("al acabar uno se pasa al otro, aún sin tocarla", Juego.fase == "granja" and Juego.repaso and Juego.final_visto("malo") and not Juego.final_visto("bueno") and igual.call())
	await Juego.terminar()
	_comprobar("con los dos vistos vuelve al menú y la partida sigue igual", Juego.fase == "titulo" and Juego.final_visto("bueno") and igual.call())
	_comprobar("continuar la recupera y vuelve a guardar", Juego.continuar() and Juego.fase == "noche" and Juego.dinero == 777 and not Juego.repaso)
	# un final de verdad sí acaba la partida; el otro, detrás, es repaso
	menu.queue_free()
	var c := ConfigFile.new()
	c.save(Juego.AJUSTES)
	Juego.ruta = "bueno"
	Juego.ir("granja")
	_comprobar("la partida de verdad se guarda", not igual.call())
	await Juego.terminar()
	_comprobar("al terminarla se borra, y el otro final no la resucita", Juego.fase == "venganza" and Juego.repaso and sin_archivo.call())
	Juego.guardar()
	Juego.nueva()
	_comprobar("una nueva vuelve a guardar", not Juego.repaso and Juego.resumen().get("fase") == "dia")
	_comprobar("los ajustes no dejan restos", not FileAccess.file_exists(Juego.AJUSTES + ".tmp"))
	# con el juego entero: pausar y salir al menú a mitad de un final
	Juego.ir("noche")
	antes = FileAccess.get_file_as_bytes(Juego.ARCHIVO)
	var m: Node = load("res://main.tscn").instantiate()
	add_child(m)
	await _f(40)
	Juego.ir_a_final("malo")
	await _f(60)
	UI.alternar_pausa()
	await _f(3)
	for b: Button in UI.pausa.find_children("*", "Button", true, false):
		if b.text == "Salir al título":
			b.pressed.emit()
			break
	Juego.guardar()      # el nivel aún vive mientras se funde a negro
	_comprobar("salir al menú a mitad no la toca", igual_a(antes))
	await _f(60)
	_comprobar("y en la portada se acaba el repaso", Juego.fase == "titulo" and not Juego.repaso and igual_a(antes))
	m.queue_free()
	print("RESULTADO finales ", "OK" if mal == 0 else "FALLO")
	get_tree().quit(mal)

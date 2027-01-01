# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## Los finales con guardado de verdad. Lanzar con XDG_DATA_HOME en una carpeta vacía: escribe la partida y los ajustes.
## Uso: XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 --path juego pruebas/finales.tscn

var mal := 0


func _comprobar(que: String, ok: bool) -> void:
	print("  ", "ok   " if ok else "FALLO", " ", que)
	mal += 0 if ok else 1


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
	_comprobar("sin haber escapado no se pueden elegir", not Juego.puede_decidir() and botones.call() == 0)
	Juego.nueva()
	Juego.dinero = 777
	Juego.ir("noche")
	_comprobar("ni a mitad de partida", not Juego.puede_decidir())
	Juego.ruta = "bueno"
	Juego.ir("granja")
	_comprobar("una partida ya en la granja puede volver a decidir", Juego.puede_decidir() and botones.call() == 2)
	Juego.fase = "titulo"
	Juego.dinero = 0
	Juego.ir_a_final("malo")
	_comprobar("y conserva lo que llevaba", Juego.fase == "venganza" and Juego.ruta == "malo" and Juego.dinero == 777 and Juego.traidores_muertos == 0)
	# acaba el malo y pide ver el otro
	Juego.fase = "fin_malo"
	UI.responder = func(_t: String, _o: Array) -> int: return 1
	await Juego.terminar()
	_comprobar("al acabar uno se pasa al otro", Juego.fase == "granja" and Juego.final_visto("malo") and not Juego.final_visto("bueno"))
	await Juego.terminar()
	_comprobar("con los dos vistos vuelve al menú", Juego.fase == "titulo" and Juego.final_visto("bueno") and Juego._leer().is_empty())
	_comprobar("y se pueden repetir", Juego.puede_decidir() and botones.call() == 2)
	Juego.nueva()
	_comprobar("sin pisar una partida nueva a medias", not Juego.puede_decidir() and botones.call() == 0)
	print("RESULTADO finales ", "OK" if mal == 0 else "FALLO")
	get_tree().quit(mal)

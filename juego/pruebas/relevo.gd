# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## Relevo de la IA con modelos de verdad. Uso: relevo.tscn -- ruta/gemma.gguf ruta/qwen.gguf   (cualquiera de las dos puede ser un archivo roto)
## Comprueba que, si uno no carga, contesta el otro, y que un cierre en plena carga descarta al culpable.

var mal := 0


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
	Cerebro._ready()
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
	print("RESULTADO relevo ", "OK" if mal == 0 else "FALLO")
	get_tree().quit(mal)

# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## Tiempo por fotograma quitando efectos de uno en uno. Uso: xvfb-run godot --path juego pruebas/coste.tscn -- [dia@lluvia]
## Sin tarjeta gráfica los valores absolutos no dicen nada; sirve la comparación.

func _ready() -> void:
	Juego.persistir = false
	UI.automatico = true
	var a := OS.get_cmdline_user_args()
	var f: String = a[0] if a.size() else "dia@lluvia"
	Clima.forzado = f.get_slice("@", 1)
	RenderingServer.render_loop_enabled = false
	var m: Node = load("res://main.tscn").instantiate()
	add_child(m)
	await _f(5)
	Juego.ir(f.get_slice("@", 0))
	await _f(40)
	var n: Nivel = m.nivel
	n.jugador.global_position = Ciudad.centro(Vector2i(3, 4)) + Vector3(28, 0, 10)
	n.jugador.guinada = -.5
	await _f(20)
	var c := n.clima
	# QUITA=hierba,sonda...: para lo que ni siquiera deja llegar al primer fotograma
	for q in OS.get_environment("QUITA").split(",", false):
		if q == "cielo":
			n.entorno.background_mode = Environment.BG_COLOR
		elif q == "suelo":
			for x: MeshInstance3D in n.find_children("*", "MeshInstance3D", false, false):
				x.visible = false
		else:
			c.get(q).visible = false
	RenderingServer.render_loop_enabled = true
	for i in 3:
		var t := Time.get_ticks_msec()
		await get_tree().process_frame
		print("COSTE arranque ", Time.get_ticks_msec() - t)
	await _mide("todo")
	for par: Array in [["hierba", c.hierba], ["sonda", c.sonda], ["gotas", c.gotas], ["salpica", c.salpica], ["pantalla", c.capa]]:
		if par[1] == null:
			continue
		c.set_process(false)
		par[1].visible = false
		await _mide("sin " + par[0])
	n.sol.shadow_enabled = false
	await _mide("sin sombras")
	n.entorno.glow_enabled = false
	await _mide("sin brillo")
	n.entorno.background_mode = Environment.BG_COLOR
	await _mide("sin cielo")
	get_tree().quit()


func _f(k: int) -> void:
	for i in k:
		await get_tree().process_frame


func _mide(que: String) -> void:
	await _f(2)
	var t := Time.get_ticks_msec()
	await _f(2)
	print("COSTE %-14s %d ms" % [que, (Time.get_ticks_msec() - t) / 2])

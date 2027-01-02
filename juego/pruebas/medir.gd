# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## Coste de CPU por sistema y memoria al cambiar de nivel, sin dibujar. Sirve para comparar antes y después en la misma máquina.
## Uso: CALIDAD=3 godot --headless --fixed-fps 60 --path juego pruebas/medir.tscn -- [cpu|memoria|dibujo]
## «dibujo» cuenta llamadas y triángulos: necesita xvfb-run, --rendering-method mobile y no --headless

const PASOS := 300


func _ready() -> void:
	_rodar.call_deferred()


func _rodar() -> void:
	var a := OS.get_cmdline_user_args()
	UI.automatico = true
	Juego.persistir = false
	Clima.forzado = "despejado"
	Clima.calidad_forzada = int(OS.get_environment("CALIDAD")) if OS.has_environment("CALIDAD") else 2
	if a.is_empty() or a[0] == "cpu":
		for fase: String in ["dia", "noche"]:
			await _cpu(fase)
	if a.is_empty() or a[0] == "memoria":
		await _memoria()
	if "dibujo" in a:
		await _dibujo()
	get_tree().quit()


## Lo que se manda a la gráfica desde tres sitios, quitando cosas de una en una.
func _dibujo() -> void:
	UI.es_tactil = true
	RenderingServer.render_loop_enabled = false      # exige --fixed-fps: solo se dibuja al medir
	get_viewport().disable_3d = true
	for fase: String in ["dia", "noche"]:
		var n := await _abrir(fase)
		for sitio: Array in [["centro", Ciudad.centro(Vector2i(3, 4)) + Vector3(28, 0, 10), -.5], ["orilla", Vector3(250, 0, -60), 1.2]]:
			n.jugador.trasladar(sitio[1])
			n.jugador.guinada = sitio[2]
			for k in 60:
				await get_tree().physics_frame
			await _cuenta("%s %s" % [fase, sitio[0]])
			if sitio[0] == "centro":
				n.sol.shadow_enabled = false
				await _cuenta("   sin sombra del sol")
				for g: Array in [["hierba", [n.clima.hierba] if n.clima.hierba else []], ["personas", get_tree().get_nodes_in_group("npcs")], ["vehículos", get_tree().get_nodes_in_group("coches")], ["luces", n.find_children("*", "OmniLight3D", true, false) + n.find_children("*", "SpotLight3D", true, false)], ["rótulos y textos", n.find_children("*", "Label3D", true, false)]]:
					for x: Node3D in g[1]:
						x.visible = false
						x.set_physics_process(false)
					await _cuenta("   y sin " + g[0])
				break
		n.queue_free()
		await get_tree().process_frame


func _cuenta(que: String) -> void:
	RenderingServer.render_loop_enabled = true
	get_viewport().disable_3d = false
	for k in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	print("DIBUJO %-26s llamadas %5d  objetos %5d  triángulos %7d  texturas %4d MB" % [que, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1e6])
	RenderingServer.render_loop_enabled = false
	get_viewport().disable_3d = true


func _abrir(fase: String) -> Ciudad:
	seed(7)
	Juego.nueva()
	Juego.servicio_forzado = "paseo"
	var n: Ciudad = load("res://scripts/%s.gd" % fase).new()
	n.azar.seed = 7
	add_child(n)
	for k in 90:
		await get_tree().physics_frame
	return n


## Milisegundos por paso: pasos de física y el resto del fotograma, todo lo que corre en el hilo principal.
func _tramo() -> float:
	var t := Time.get_ticks_usec()
	for k in PASOS:
		await get_tree().physics_frame
	return (Time.get_ticks_usec() - t) / 1000.0 / PASOS


func _cpu(fase: String) -> void:
	var n := await _abrir(fase)
	var gente := get_tree().get_nodes_in_group("npcs")
	var coches := get_tree().get_nodes_in_group("coches")
	print("CPU %s: %d personas, %d vehículos, %d nodos" % [fase, gente.size(), coches.size(), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	var todo := await _tramo()
	print("  todo              %.2f ms" % todo)
	var antes := todo
	for g: Array in [["personas", gente], ["vehículos", coches], ["jugador", [n.jugador]], ["interfaz", [UI, UI.minimapa, UI.tactil]], ["clima", [n.clima]], ["ciudad", [n]]]:
		for x: Node in g[1]:
			if is_instance_valid(x):
				x.set_physics_process(false)
				x.set_process(false)
		var t := await _tramo()
		print("  %-17s %.2f ms" % [g[0], antes - t])
		antes = t
	print("  resto             %.2f ms" % antes)
	for g: Node in [UI, UI.minimapa, UI.tactil]:
		g.set_process(true)
	n.queue_free()
	await get_tree().process_frame


func _memoria() -> void:
	for vuelta in 4:
		for fase: String in ["dia", "noche"]:
			var t := Time.get_ticks_msec()
			var n: Ciudad = await _abrir(fase)
			t = Time.get_ticks_msec() - t
			var dentro := OS.get_static_memory_usage()
			n.queue_free()
			for k in 10:
				await get_tree().process_frame
			print("MEMORIA %d %s: dentro %.1f MB, al salir %.1f MB, objetos %d, nodos sueltos %d, abrir %d ms" % [vuelta, fase, dentro / 1e6, OS.get_static_memory_usage() / 1e6,
				Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), t])

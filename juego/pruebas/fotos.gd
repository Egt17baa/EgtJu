# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## Capturas de cada nivel. Uso: xvfb-run godot --path juego pruebas/fotos.tscn -- <carpeta> [nivel...]

var principal: Node


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	Juego.persistir = false
	UI.automatico = true
	if OS.has_environment("CALIDAD"):
		Clima.calidad_forzada = int(OS.get_environment("CALIDAD"))
	principal = load("res://main.tscn").instantiate()
	add_child(principal)
	await _espera(10)
	for f in a.slice(1):
		await _nivel(f, a[0])
	get_tree().quit()


## Sin GPU, dibujar solo los últimos fotogramas ahorra casi todo el tiempo (la lógica sigue corriendo).
func _espera(n: int, dibuja := 4) -> void:
	print("  t=", Time.get_ticks_msec())
	for i in n:
		RenderingServer.render_loop_enabled = i >= n - dibuja
		get_viewport().disable_3d = i < n - dibuja      # con recursos pendientes dibuja igualmente
		await get_tree().process_frame


func _foto(ruta: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ruta)
	print("FOTO ", ruta.get_file(), " dibujos=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " triangulos=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " vram_MB=", int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0))


func _nivel(f: String, c: String) -> void:
	if f == "titulo":
		UI.automatico = false
		Juego.ir("titulo")
		await _espera(180)
		await _foto(c + "/titulo.png")
		UI.automatico = true
		return
	if f == "patrullas":
		Clima.forzado = "despejado"
		Juego.ir("dia")
		await _espera(200, 0)
		var d: Ciudad = principal.nivel
		d.jugador.global_position = Ciudad.centro(Ciudad.COMISARIA) + Vector3(-16.5, 0, -19.6)
		d.jugador.guinada = -1.15
		await _espera(20, 2)
		await _foto(c + "/patrullas.png")
		return
	if f == "trabajos":
		await _trabajos(c)
		return
	var tiempo := f.get_slice("@", 1) if "@" in f else "despejado"      # dia@lluvia
	f = f.get_slice("@", 0)
	Juego.ruta = "bueno" if f in ["error", "granja"] else "malo"
	Juego.zona_prision = 0
	if f in ["traicion", "error", "fin_malo"]:
		UI.automatico = false
		Juego.pruebas = {"camaras": 30}
		Juego.ir(f)
		await _espera(240)
		await _foto(c + "/%s.png" % f)
		UI.automatico = true
		return
	var caso := f.get_slice(":", 1) if ":" in f else ""
	f = f.get_slice(":", 0)
	if f == "dia" and caso:
		Juego.servicio_forzado = caso
	if f == "noche" and caso:      # noche:3 -> expediente 3
		Juego.dia = 2
		Juego.victimas = range(Noche.EXPEDIENTES.size()).filter(func(i: int) -> bool: return i != int(caso))
	Clima.forzado = tiempo
	Juego.ir(f)
	await _espera(30)
	var n: Nivel = principal.nivel
	var j := n.jugador
	if f == "prision":
		j.global_position = Vector3(-29, 0, 6)
		j.guinada = 0.2
	if f == "granja":
		j.global_position = Vector3(3, 0, 2)
		j.guinada = 0.4
	await _espera(25)
	if not OS.has_environment("SOLO2"):      # ahorra tiempo cuando solo interesa la calle
		await _foto(c + "/%s%s_%s_1.png" % [f, caso, tiempo])
	if caso:
		if n.objetivo:
			var o := n.posicion_objetivo()
			j.global_position = o + Vector3(1.5, 0, 6)
			j.guinada = 0.15
			for v in get_tree().get_nodes_in_group("vigilantes"):
				v.vigila = false
			await _espera(20)
			await _foto(c + "/%s%s_%s_2.png" % [f, caso, tiempo])
		return
	if n is Ciudad:
		j.global_position = Ciudad.centro(Vector2i(3, 4)) + Vector3(19.3, 0, 15) if f != "noche" else n.objetivo_npc.global_position - n.objetivo_npc.frente() * 5.0
		j.guinada = .22 if f != "noche" else n.objetivo_npc.rotation.y
		await _espera(20)
		await _foto(c + "/%s_%s_2.png" % [f, tiempo])
		if OS.has_environment("SOLO2"):
			return
		var car := Coche.crear(n, Ciudad.centro(Vector2i(5, 5)) + Vector3(28, 0, 12), 0, 0)
		j.global_position = car.global_position + Vector3(2, 0, 0)
		j._subir_cercano()
		if j.coche == null:
			return
		UI.es_tactil = true
		Input.action_press("adelante")
		await _espera(25)
		await _foto(c + "/%s_%s_3.png" % [f, tiempo])
		Input.action_release("adelante")
		UI.es_tactil = false


## La noche vista por la cámara del juego: enterrar, hormigón, puerto, maletero y un choque.
func _trabajos(c: String) -> void:
	Clima.forzado = "despejado"
	Juego.dia = 2
	Juego.ir("noche")
	await _espera(40, 0)
	var n: Noche = principal.nivel
	var j := n.jugador
	for v: Npc in get_tree().get_nodes_in_group("vigilantes"):
		v.alcance = 0.0
	n.objetivo_npc.quieto = true
	for q in n.objetivo_npc.get_children():
		if q is Punto:
			q.usar()
	await _espera(60, 0)
	j.coger(n.objetivo_npc)
	n._ir_a_verter()
	var p := Ciudad.centro(Vector2i(5, 5)) + Vector3(-10, 0, -25)
	for o: Coche in get_tree().get_nodes_in_group("coches"):
		if o.global_position.distance_to(p) < 30.0:
			o.global_position.y = -40.0
			o.set_physics_process(false)
	var mio := Coche.crear(n, p, PI / 2, 2)
	j.global_position = p + Vector3(3.2, 0, 0)
	j.guinada = 2.2
	for caso: Array in [["enterrar", 1, [.32, .72]], ["hormigon", 2, [.8]], ["lastre", 0, [.4]]]:
		if caso[1] != null:
			if j.carga == null:
				j.coger(n.objetivo_npc)
			var q: Punto = n.vertederos[caso[1]]
			j.global_position = q.global_position
			j.guinada = .9
		await _espera(20, 0)
		Input.action_press("accion")
		await _espera(4, 0)
		Input.action_release("accion")
		for x: float in caso[2]:
			RenderingServer.render_loop_enabled = false
			get_viewport().disable_3d = true
			for k in 1200:
				await get_tree().physics_frame
				if j.progreso >= x:
					break
			print("  ", caso[0], " ", j.progreso, " ", j.trabajo)
			await _espera(2, 1)
			await _foto(c + "/t_%s_%d.png" % [caso[0], int(x * 100)])
		j.dejar_trabajo()
		await _espera(4, 0)
		if j.carga == null:
			j.coger(n.objetivo_npc)
	j.carga = null
	n.objetivo_npc.visible = false
	var rival := Coche.crear(n, p + Vector3(-14, 0, .4), PI / 2 + .3, 3)
	j.global_position = mio.global_position + Vector3(0, 0, 2.4)
	await _espera(3, 0)
	j._subir_cercano()
	mio.rapidez = 17.0
	await _espera(70, 2)
	await _foto(c + "/t_choque.png")
	j.bajar()
	j.global_position = rival.global_position + Vector3(4, 0, 2.5)
	j.guinada = .95
	await _espera(40, 2)
	await _foto(c + "/t_rival.png")

# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## Capturas desde cualquier punto de la ciudad. Uso: mirador.tscn -- carpeta fase tiempo nombre:x,y,z:x,y,z …

func _ready() -> void:
	_rodar.call_deferred()


func _v(t: String) -> Vector3:
	var p := t.split_floats(",")
	return Vector3(p[0], p[1], p[2])


func _rodar() -> void:
	var a := OS.get_cmdline_user_args()
	UI.automatico = true
	Juego.persistir = false
	get_window().size = Vector2i(1280, 720)
	if OS.has_environment("CALIDAD"):
		Clima.calidad_forzada = int(OS.get_environment("CALIDAD"))
	Juego.nueva()
	if OS.has_environment("GV"):      # cómo acabó lo de Gran Vía
		GranVia.cerrar(OS.get_environment("GV"))
	var n: Ciudad = load({"dia": "res://scripts/dia.gd", "noche": "res://scripts/noche.gd"}[a[1]]).new()
	add_child(n)
	if OS.has_environment("TACTIL"):
		UI.es_tactil = true
		UI.tactil.visible = true
	if a[2] != "-":
		n.clima.cambiar(a[2])
	for k in a.slice(3):
		var q := k.split(":")
		if q.size() == 2:
			await _escena(n, q[0], q[1], a[0])
			continue
		if OS.has_environment("HORAS"):      # una por captura, separadas por comas
			Juego.hora = float(OS.get_environment("HORAS").get_slice(",", a.slice(3).find(k)))
			n.clima.hora = -1.0
		var de := _v(q[1])
		RenderingServer.render_loop_enabled = false      # sin GPU: solo se dibujan los últimos fotogramas (exige --fixed-fps)
		get_viewport().disable_3d = true
		n.jugador.trasladar(Vector3(de.x, 0, de.z) if q.size() < 4 else _v(q[3]))
		n.jugador.camara.far = 900
		for f in 90:
			await get_tree().physics_frame
		var c := Camera3D.new()
		c.fov = 62
		c.far = 900
		add_child(c)
		c.look_at_from_position(de, _v(q[2]))
		c.make_current()
		UI.visible = false
		RenderingServer.render_loop_enabled = true
		get_viewport().disable_3d = false
		for f in (4 if not OS.has_environment("FOTOGRAMAS") else int(OS.get_environment("FOTOGRAMAS"))):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(a[0] + "/" + q[0] + ".png")
		print("FOTO ", q[0], " t=", Time.get_ticks_msec())
		c.queue_free()
	get_tree().quit()


## nombre:clase de comercio, atico, azotea, pelea o mujeres, con la cámara del propio jugador.
func _escena(n: Ciudad, nombre: String, que: String, carpeta: String) -> void:
	RenderingServer.render_loop_enabled = false
	get_viewport().disable_3d = true
	var j := n.jugador
	if que == "pelea":
		j.trasladar(Vector3(0, 0, 20) + Ciudad.centro(Vector2i(4, 6)))
		var x := Npc.crear(n, "civil", j.global_position + Vector3(0, 0, -1.3), 72)
		x.mente = Mente.new(x, 2)
		x.retar()
		j.guinada = .9
		for f in 30:
			await get_tree().physics_frame
		j._golpear()
		for f in 7:
			await get_tree().physics_frame
	elif que.begins_with("en_"):      # en_lancha, en_coche…: al mando, desde la cámara de juego
		var t := que.get_slice("_", 1)
		for c: Coche in get_tree().get_nodes_in_group("coches"):
			if (t == "coche" and c.is_in_group("mio") and not c is Barco and not c is Aeronave) or c.get("tipo") == t and c.ruta.is_empty():
				j.coche = c
				j.figura.visible = false
				c.ocupar(j)
				j.forma.disabled = true
				j.guinada = c.rotation.y + (.9 if que.ends_with("_lado") else 2.5 if que.ends_with("_frente") else .25)
				j.cabeceo = -.16
				j.brazo.add_excluded_object(c.get_rid())
				c.camara_lejos = minf(c.camara_lejos, 6.0) if que.count("_") > 1 else c.camara_lejos
				break
		for f in 150:
			await get_tree().physics_frame
	elif que.begins_with("cafe"):      # cafe, cafe_cerca: delante del Café Lisboa
		var d := GranVia.cafe(n)
		var f := GranVia._fuera(d)
		j.trasladar(d.tienda + (Vector3(2.0, 0, f * 2.9) if que.ends_with("cerca") else Vector3(-1.5, 0, f * 9.5)))
		j.guinada = (0.0 if f > 0.0 else PI) + (-.35 if que.ends_with("cerca") else .0)
		j.figura.rotation.y = j.guinada
		j.cabeceo = -.05
		for f2 in 150:
			await get_tree().physics_frame
	elif que.begins_with("plano"):      # plano_2.0: la transición al anochecer, a los 2 segundos
		j.trasladar(GranVia.cafe(n).tienda + Vector3(-1.5, 0, GranVia._fuera(GranVia.cafe(n)) * 9.5))
		for f in 90:
			await get_tree().physics_frame
		Juego.hora = 19.0
		UI.automatico = false
		Transicion.anochecer(n)
		for f in int(que.get_slice("_", 1).to_float() * 60.0):
			await get_tree().process_frame
		UI.automatico = true
	elif que.begins_with("tumbado"):      # tumbado_golpe_0.4, tumbado_coche_1, tumbado_nada_2, tumbado_alza_.6: a esos segundos
		j.trasladar(Vector3(28, 0, 8))
		var m := Npc.crear(n, "calle", j.global_position + Vector3(.3, 0, -2.2), 503)
		for f in 20:
			await get_tree().physics_frame
		var caso := que.get_slice("_", 1)
		m.golpe = {"golpe": Vector3(-1.5, .5, -2.6), "coche": Vector3(5.5, 2.5, 0), "nada": Vector3.ZERO, "alza": Vector3(-1.5, .5, -2.6)}[caso]
		m.figura.rotation.y = .6
		m._caer(caso != "nada")
		if caso == "alza":
			for f in 180:
				await get_tree().physics_frame
			m.ko = 1.25
		for f in int(que.get_slice("_", 2).to_float() * 60.0):
			await get_tree().physics_frame
		j.guinada = .5
		j.cabeceo = -.3
		j.brazo.spring_length = 3.0
		j.set_process(false)
		j.brazo.rotation = Vector3(-.35, .4, 0)
		j.brazo.global_position = m.global_position + Vector3(0, .9, 0)
	elif que.begins_with("disco") or que == "neon":      # disco_0_3_0
		while not n.has_meta("sala"):
			await get_tree().physics_frame
		var d := Nocturnas.calle(n)
		if que == "neon":
			var s: Node3D = n.get_meta("sala")
			var f: Vector3 = (d.tienda - d.q) * Vector3(1, 0, 1)
			j.trasladar(s.global_position + f.normalized() * 9.0)
			j.guinada = atan2(f.x, f.z)
			j.figura.rotation.y = j.guinada
		else:
			await Interior.entrar(n, d, "disco", d.tienda)
			for f in 60:
				await get_tree().physics_frame
			var v := que.split("_")
			j.trasladar(n.dentro.to_global(Vector3(v[1].to_float(), 0, v[2].to_float())), Interior.HONDO)
			j.guinada = v[3].to_float()
			j.figura.rotation.y = j.guinada
			if v.size() > 4:
				j.figura.baile = 1.0
	elif que.begins_with("terminal"):      # terminal_0_-5_1.5: dónde está (visto desde el vestíbulo) y hacia dónde mira
		await Interior.entrar(n, {"q": Aeropuerto.TERMINAL, "clase": "cafeteria", "nombre": "", "tienda": Vector3(-24, 0, 298)}, "terminal", Vector3(-24, 0, 297))
		for f in 90:
			await get_tree().physics_frame
		var v := que.split("_")
		j.trasladar(Terminal.CENTRO + Vector3(v[1].to_float(), 0, v[2].to_float()), Terminal.CENTRO.y)
		j.guinada = v[3].to_float()
		j.figura.rotation.y = j.guinada
		j.cabeceo = -.05
	elif que.begins_with("panoramico"):      # panoramico_30, panoramico_30_fuera
		VueloPanoramico.salir(n, {"q": Aeropuerto.TERMINAL, "clase": "cafeteria", "nombre": "", "tienda": Vector3(-24, 0, 298)})
		for f in 30:
			await get_tree().physics_frame
		var v: VueloPanoramico = n.get_children().filter(func(x: Node) -> bool: return x is VueloPanoramico)[0]
		v.t = que.get_slice("_", 1).to_float()
		v.ventana = not que.ends_with("fuera")
		for f in 30:
			await get_tree().process_frame
	elif que == "salto":
		j.trasladar(Vector3(28, 0, -60))
		for f in 30:
			await get_tree().physics_frame
		j.saltar(Vector3(1, 0, 0), false)
		j.guinada = .6
		for f in 15:
			await get_tree().physics_frame
	elif que.begins_with("posado"):      # posado_c, posado_e…: el helicóptero en la azotea y el jugador al lado
		var deesos: Array = n.puertas.filter(func(x: Dictionary) -> bool: return x.tipo == "edificio_" + que.get_slice("_", 1) and absf(x.q.x) < 120.0)
		deesos.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.alto > y.alto)      # la más alta: ahí se nota si algo no crece con el edificio
		var d: Dictionary = deesos[0]
		var a: Aeronave = get_tree().get_nodes_in_group("aeronaves").filter(func(x: Aeronave) -> bool: return x.tipo == "helicoptero")[0]
		j.global_position = a.global_position + Vector3(3, 0, 0)
		j._subir_cercano()
		a.global_position = d.q + Vector3.UP * (Interior.cubierta(d) + 12.0)
		a.vueltas = 1.0
		a.en_tierra = false
		Input.action_press("descender")
		for f in 900:
			await get_tree().physics_frame
			if a.en_tierra:
				break
		Input.action_release("descender")
		j.bajar()
		for f in 90:
			await get_tree().physics_frame
		j.guinada = d.giro + (.9 if que.ends_with("e") else 2.2)
		if que.ends_with("escalera"):
			j.trasladar(n.dentro.to_global(Vector3(2.0, 0, .8)), j.piso)
			j.figura.rotation.y = d.giro + PI + .5
			j.guinada = d.giro + PI + .35
		j.cabeceo = -.35
	elif que in ["flota", "nada"]:
		j.trasladar(Vector3(400, -2, -150))
		j.guinada = .4
		for f in 200:
			if que == "nada":
				Juego.mover = Vector2(0, -1)
			await get_tree().physics_frame
		j.cabeceo = .35 if que == "flota" else -.45
	elif que in ["mapa", "maparuta", "mapalejos", "bolsa", "linterna", "cuchillo", "prismaticos", "vuelo", "volar", "pausa", "pausa_ia"]:
		j.trasladar(Vector3(28, 0, -60))
		for f in 20:
			await get_tree().physics_frame
		Juego.mochila = ["ropa", "inhibidor"]
		Juego.barcos = ["velero"]
		Juego.aeronaves = ["helicoptero"]
		Juego.objetos = {"prismaticos": 1, "linterna": 1, "cuchillo": 1, "botiquin": 1, "bocadillo": 2, "cafe": 3}
		if que in ["linterna", "cuchillo", "prismaticos"]:
			Objetos.usar(que, j)
			j.guinada = .6 if que != "prismaticos" else .0
			j.figura.rotation.y = j.guinada + (-2.4 if que != "linterna" else 0.5)
			for f in 60:
				await get_tree().physics_frame
			j.brazo.spring_length = 2.2
			j.set_process(false)
		elif que == "volar":
			for a: Aeronave in get_tree().get_nodes_in_group("aeronaves"):
				if a.tipo == "helicoptero":
					j.trasladar(a.global_position + a.global_basis.x * 2.6)
					await get_tree().physics_frame
					j._subir_cercano()
					Input.action_press("subir")
					for f in 480:
						await get_tree().physics_frame
					Input.action_release("subir")
					for f in 120:
						await get_tree().physics_frame
					break
		elif que in ["pausa", "pausa_ia"]:
			Cerebro.descargando = "completa" if que == "pausa_ia" else ""
			UI.alternar_pausa()
			if que == "pausa_ia":
				Cerebro.progreso.emit(1570000000, 2620370976, "Descargando")
		elif que != "vuelo":
			UI.abrir_libreta(1 if que == "bolsa" else 0)
			var m: Mapa = (UI.pausa as Libreta).mapa
			if que == "maparuta":
				await get_tree().process_frame
				for s in m.sitios:
					if s.nombre == "Playa de Puerto Claro":
						n.ruta.marcar(s.p, s.nombre)
						m.elegir_sitio(s)
						m.encajar_ruta()
			if que == "mapalejos":
				m.esc = .68
				m.centro = Vector2(60, 40)
	elif que == "mujeres":
		for f in 30:
			await get_tree().physics_frame
		for p: Punto in get_tree().get_nodes_in_group("puntos"):
			if p.texto.begins_with("Hablar con ") and p.get_parent() is Npc and p.get_parent().solo_cerca:
				var v := p.global_position
				var h: Vector3 = (p.get_parent() as Npc).frente() * 3.0 + (p.get_parent() as Npc).global_basis.x * 1.2
				j.trasladar(v + h)
				j.guinada = atan2(h.x, h.z)
				break
		for f in 60:
			await get_tree().physics_frame
	else:
		for d in n.puertas:
			if d.clase == que.trim_suffix("_puerta") or (que.get_slice("_", 0) in ["atico", "azotea", "borde", "caida"] and d.tipo == "edificio_d" and absf(d.q.x) < 120.0):
				Interior.entrar(n, d, "atico" if que.begins_with("atico") else ("azotea" if que.get_slice("_", 0) in ["azotea", "borde", "caida"] else "local"), d.tienda)
				break
		for f in 60:
			await get_tree().physics_frame
		if que == "azotea":
			j.trasladar(n.dentro.to_global(Vector3(0, 0, -5.5)), n.dentro.global_position.y, 0.0)
			j.guinada = .6
		elif que.get_slice("_", 0) in ["borde", "caida"]:      # caida_4: a los 4 segundos
			# a punto de caerse, y a media caída
			var dir := n.dentro.global_basis * Vector3(0, 0, -1)
			j.trasladar(n.dentro.to_global(Vector3(3, 0, -6.6)), n.dentro.global_position.y, atan2(-dir.x, -dir.z))
			j.figura.rotation.y = j.guinada
			if que.begins_with("caida"):
				j.precipitarse(dir)
				j.guinada += .9
				for f in (75 if que == "caida" else int(que.get_slice("_", 1).to_float() * 60.0)):
					await get_tree().physics_frame
			else:
				j.guinada += .8
				n.dentro.set_physics_process(false)
				j.figura.vertigo = .9
		elif que == "azotea_puertas":
			j.trasladar(n.dentro.to_global(Vector3(2.2, 0, 3.6)), n.dentro.global_position.y, 0.0)
			j.guinada = n.dentro.rotation.y + PI / 2 + .25
		elif que == "atico_escalera":
			j.trasladar(n.dentro.to_global(Vector3(n.dentro._hacia.x * 4.5, 0, n.dentro._hacia.z * 1.5)), n.dentro.global_position.y, 0.0)
			j.guinada = (0.0 if n.dentro._hacia.z > 0 else PI) + .5 * n.dentro._hacia.x * n.dentro._hacia.z
		elif que == "atico_puertas":
			j.trasladar(n.dentro.to_global(Vector3(0, 0, 0)), n.dentro.global_position.y, 0.0)
			j.guinada = atan2(n.dentro._hacia.x, n.dentro._hacia.z)
		elif que.ends_with("_puerta"):
			j.trasladar(n.dentro.global_position + Vector3(.6, 0, 1.2), -40.0, PI - .2)
		elif que != "atico":
			j.trasladar(n.dentro.global_position + Vector3(.6, 0, 1.2), -40.0, .25)
		for f in (0 if que.begins_with("caida") else 50):
			await get_tree().physics_frame
	UI.automatico = false
	UI.visible = true
	UI.negro.color.a = 0.0
	if not que.begins_with("plano"):
		j.camara.make_current()
	RenderingServer.render_loop_enabled = true
	get_viewport().disable_3d = false
	for f in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(carpeta + "/" + nombre + ".png")
	print("FOTO ", nombre, " t=", Time.get_ticks_msec())
	UI.automatico = true
	j.set_process(true)
	if UI.pausa:
		UI.alternar_pausa()
	for q: Array in [[j.mira, j.mirar_lejos], [j.linterna, j.alumbrar], [j.cuchillo, j.empunar]]:
		if q[0]:
			q[1].call(false)
	n.ruta.quitar()
	if n.dentro:
		n.dentro.salir()
		for f in 30:
			await get_tree().physics_frame

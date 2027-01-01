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
	var n: Ciudad = load({"dia": "res://scripts/dia.gd", "noche": "res://scripts/noche.gd"}[a[1]]).new()
	add_child(n)
	if a[2] != "-":
		n.clima.cambiar(a[2])
	for k in a.slice(3):
		var q := k.split(":")
		if q.size() == 2:
			await _escena(n, q[0], q[1], a[0])
			continue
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
			if d.clase == que or (que in ["atico", "azotea", "borde", "caida"] and d.tipo == "edificio_d" and absf(d.q.x) < 120.0):
				Interior.entrar(n, d, "atico" if que == "atico" else ("azotea" if que in ["azotea", "borde", "caida"] else "local"), d.tienda)
				break
		for f in 60:
			await get_tree().physics_frame
		if que == "azotea":
			j.trasladar(n.dentro.to_global(Vector3(0, 0, -5.5)), n.dentro.global_position.y, 0.0)
			j.guinada = .6
		elif que in ["borde", "caida"]:
			# a punto de caerse, y a media caída
			var dir := n.dentro.global_basis * Vector3(0, 0, -1)
			j.trasladar(n.dentro.to_global(Vector3(3, 0, -6.6)), n.dentro.global_position.y, atan2(-dir.x, -dir.z))
			j.figura.rotation.y = j.guinada
			if que == "caida":
				j.precipitarse(dir)
				j.guinada += .9
				for f in 75:
					await get_tree().physics_frame
			else:
				j.guinada += .8
				n.dentro.set_physics_process(false)
				j.figura.vertigo = .9
		elif que != "atico":
			j.trasladar(n.dentro.global_position + Vector3(.6, 0, 1.2), -40.0, .25)
		for f in (0 if que == "caida" else 50):
			await get_tree().physics_frame
	UI.automatico = false
	UI.visible = true
	UI.negro.color.a = 0.0
	j.camara.make_current()
	RenderingServer.render_loop_enabled = true
	get_viewport().disable_3d = false
	for f in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(carpeta + "/" + nombre + ".png")
	print("FOTO ", nombre, " t=", Time.get_ticks_msec())
	UI.automatico = true
	if n.dentro:
		n.dentro.salir()
		for f in 30:
			await get_tree().physics_frame

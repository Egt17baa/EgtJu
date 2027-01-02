# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## Capturas de cualquier fase, también en vertical. Uso: vistas.tscn -- carpeta fase[:zona] nombre:de:a[:jugador[:guinada]] …   Con "juego" en vez de «de», cámara del jugador.

func _ready() -> void:
	_rodar.call_deferred()


func _v(t: String) -> Vector3:
	var p := t.split_floats(",")
	return Vector3(p[0], p[1], p[2])


func _dibuja(si: bool) -> void:
	RenderingServer.render_loop_enabled = si
	get_viewport().disable_3d = not si


func _rodar() -> void:
	var a := OS.get_cmdline_user_args()
	UI.automatico = true
	Juego.persistir = false
	Clima.calidad_forzada = int(OS.get_environment("CALIDAD")) if OS.has_environment("CALIDAD") else 1
	Juego.nueva()
	Juego.zona_prision = int(a[1].get_slice(":", 1)) if ":" in a[1] else 0
	_dibuja(false)
	var principal: Node = load("res://main.tscn").instantiate()
	add_child(principal)
	Juego.ir(a[1].get_slice(":", 0))
	for f in 60:
		await get_tree().process_frame
	var n: Nivel = principal.nivel
	var c := Camera3D.new()
	c.fov = 68
	c.far = 330
	add_child(c)
	for k in a.slice(2):
		var q := k.split(":")
		_dibuja(false)
		if q.size() > 3:
			n.jugador.trasladar(_v(q[3]), NAN, float(q[4]) if q.size() > 4 else NAN)
		for f in 40:
			await get_tree().physics_frame
		if q[1] == "juego":
			n.jugador.camara.make_current()
		else:
			UI.visible = false
			c.look_at_from_position(_v(q[1]), _v(q[2]))
			c.make_current()
		_dibuja(true)
		for f in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(a[0] + "/" + q[0] + ".png")
		print("FOTO ", q[0], " llamadas ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " triángulos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		UI.visible = true
	get_tree().quit()

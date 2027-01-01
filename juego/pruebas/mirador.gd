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

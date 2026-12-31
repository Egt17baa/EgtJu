# SPDX-License-Identifier: AGPL-3.0-or-later
extends Nivel
## Muestra de personajes y coches de cerca. Uso: xvfb-run godot --path juego pruebas/vitrina.tscn -- salida.png [noche]

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	ambientar(a.size() > 1, .002)
	caja(Vector3(0, -.1, 0), Vector3(60, .2, 60), Recursos.tex(Color(.34, .335, .32), "losa", 2.4))
	var k := 0
	for r in ["policia", "asesino", "civil", "civil", "preso", "traje", "granjero"]:
		var f := Figura.new()
		f.vestir(r, 0 if k in [0, 1, 4, 6] else k * 3)
		f.position = Vector3(-3 + k * 1.0, 0, 0)
		f.rotation.y = PI + .35
		add_child(f)
		f.t = k * .4
		for i in 20:
			f.animar(.02, 1.6 if k % 2 else 0.0)
		k += 1
	for i in 3:
		var c := Recursos.modelo("coche", {"pintura": [Color(.82, .84, .88), Color(.5, .05, .04), Color(.08, .16, .3)][i]})
		c.position = Vector3(-4.5 + i * 4.3, 0, -5)
		c.rotation.y = 2.4 if i != 1 else -.6
		c.find_child("Sirena", true, false).visible = i == 0
		c.find_child("Taxi", true, false).visible = i == 1
		c.add_child(Recursos.sombra(2.5, 5.4, .8))
		add_child(c)
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 1.75, 5.2)
	cam.fov = 52
	cam.look_at(Vector3(0, 1.0, -1))
	UI.negro.color.a = 0
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a[0])
	get_tree().quit()

# SPDX-License-Identifier: AGPL-3.0-or-later
extends Nivel
## Muestra de cerca. Uso: xvfb-run godot --path juego pruebas/vitrina.tscn -- salida.png gente|coches|golpes [noche] · o bien salida.png modelo:x,y,z:mx,my,mz[:color] ...  (una foto por modelo)

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if ":" in a[1]:
		await _modelos(a)
		return
	var coches := a[1] == "coches"
	var golpes := a[1] == "golpes"
	ambientar(a.size() > 2, .002)
	caja(Vector3(0, -.1, 0), Vector3(90, .2, 90), Recursos.tex(Color(.15, .15, .16), "asfalto") if coches or golpes else Recursos.tex(Color(.34, .335, .32), "losa"))
	var cam := Camera3D.new()
	add_child(cam)
	if golpes:
		for i in 4:
			var c := Coche.crear(self, [Vector3(-2.6, 0, 0), Vector3(2.4, 0, -.6), Vector3(-3.6, 0, -7), Vector3(3.6, 0, -7.4)][i], [2.5, 1.2, 2.9, .5][i], [0, 1, 3, 4][i])
			var g: Array = [[Vector3(.4, .65, -2.2), 13.0], [Vector3(.92, .7, -.2), 13.0], [Vector3(.9, .6, .2), 12.0], [Vector3(.3, .7, 2.2), 12.0]]
			c.abollar(c.global_transform * (g[i][0] as Vector3), g[i][1])
			if i == 0:
				c.abollar(c.global_transform * Vector3(-.5, .65, -2.2), 9.0)
				c.abollar(c.global_transform * Vector3(-.92, .6, .6), 8.0)
			if i == 2:
				c._averia(true)
		cam.position = Vector3(-.4, 1.7, 4.6)
		cam.fov = 62
		cam.look_at(Vector3(-.3, .6, -1))
	elif coches:
		for i in 4:
			var c := Recursos.modelo("coche", {"carroceria": [Color(.8, .82, .85, 0), Color(.5, .05, .04), Color(.08, .16, .3), Color(.75, .74, .7)][i]})
			c.position = [Vector3(-2.6, 0, 0), Vector3(2.4, 0, -.6), Vector3(-3.6, 0, -7), Vector3(3.6, 0, -7.4)][i]
			c.rotation.y = [2.35, .75, -PI / 2, PI / 2 + .3][i]
			c.find_child("Sirena", true, false).visible = i == 0
			c.find_child("Taxi", true, false).visible = i == 3
			c.add_child(Recursos.sombra(2.5, 5.4, .8))
			add_child(c)
		cam.position = Vector3(0, 1.75, 6.2)
		cam.fov = 58
		cam.look_at(Vector3(0, .6, -1))
	else:
		var k := 0
		for r in ["preso", "detenido", "acusado", "granjero", "heroe", "asesino"]:
			var f := Figura.new()
			f.vestir(r, 0)
			f.position = Vector3(-2.4 + k * .95, 0, 0)
			f.rotation.y = [PI + .3, PI - .5, PI, PI + .2, PI - .4, PI + .4][k]
			add_child(f)
			for i in 20:
				f.animar(.02, 0.0)
			k += 1
		cam.position = Vector3(0, 1.45, 2.9)
		cam.fov = 50
		cam.look_at(Vector3(0, 1.15, 0))
	UI.negro.color.a = 0
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a[0])
	get_tree().quit()


func _modelos(a: PackedStringArray) -> void:
	ambientar(false, .0005)
	caja(Vector3(0, -.1, 0), Vector3(300, .2, 300), Recursos.tex(Color(.3, .3, .31), "asfalto"))
	var cam := Camera3D.new()
	cam.fov = 50
	add_child(cam)
	UI.negro.color.a = 0
	for i in range(1, a.size()):
		var q := a[i].split(":")
		var m := Recursos.modelo(q[0], {"pintura": Color(q[3])} if q.size() > 3 else {})
		add_child(m)
		var de := q[1].split_floats(",")
		var mira := q[2].split_floats(",")
		cam.position = Vector3(de[0], de[1], de[2])
		cam.look_at(Vector3(mira[0], mira[1], mira[2]))
		for k in 5:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(a[0].replace(".png", "_%d.png" % i))
		m.free()
	get_tree().quit()

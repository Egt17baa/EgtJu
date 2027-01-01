# SPDX-License-Identifier: AGPL-3.0-or-later
extends Nivel
## Hoja de contactos de los trabajos manuales. Cada argumento, un gesto: nombre[:duración[:giro de cámara]].
## Uso: xvfb-run godot --path juego pruebas/gestos.tscn -- carpeta enterrar:15.4 cables:4.5 ...

const LADOS := 6


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	ambientar(false, .002)
	var cesped := Recursos.suelo("hierba", Color(.095, .15, .042), {"girar": 1.0, "roto": .25, "contraste": 1.7, "brillo_mojado": 0.0}, "tierra")
	suelos = [cesped]
	caja(Vector3(0, -.1, 0), Vector3(60, .2, 60), cesped)
	var cam := Camera3D.new()
	cam.fov = 46
	add_child(cam)
	UI.negro.color.a = 0
	for q: String in a.slice(1):
		var p := q.split(":")
		var dur := float(p[1]) if p.size() > 1 else 3.0
		var lado := float(p[2]) if p.size() > 2 else .9
		var f := Figura.new()
		f.vestir({"plantar": "granjero", "cosechar": "granjero", "tarjeta": "preso", "escribir": "heroe", "cono": "heroe"}.get(p[0], "asesino"), 0)
		add_child(f)
		for i in 20:
			f.animar(.033, 0.0)
		var g := Gesto.crear(p[0], f, self, dur)
		var sobra: Array[Node] = []
		if p[0] in Gesto.LARGOS or p[0] in ["cargar", "maletero", "sacar"]:
			var n := Npc.crear(self, "traje", Vector3.ZERO, 2)
			g.cuerpo = n
			sobra.append(n)
			n.morir()
			if p[0] == "cargar":
				n.position = Vector3(.9, 0, -.6)
				n.rotation.y = PI / 2
		if p[0] in ["maletero", "sacar"]:
			g.coche = Coche.crear(self, Vector3(0, 0, -2.92), 0, 3)
			sobra.append(g.coche)
		if p[0] in ["cables", "grabadora"]:
			sobra.append(cuadro(Vector3(0, 0, -.56), Vector3(0, 0, 1), true))
		if p[0] == "llave" or p[0] == "palanca":
			var c := Coche.crear(self, Vector3(-.0, 0, -1.54 if p[0] == "palanca" else -1.87), 0, 3)
			c.rotation.y = -PI / 2
			c.position.x = .15 if p[0] == "palanca" else -1.4
			sobra.append(c)
		if p[0] == "cizallas":
			var v := Recursos.modelo("verja")
			v.position = Vector3(0, 0, -.93)
			add_child(v)
			sobra.append(v)
		if p[0] == "lastre":
			sobra.append(caja(Vector3(0, .085, -.72), Vector3(6, .17, .5), Recursos.color(Color(.4, .4, .38))))
		var hoja := Image.create(640 * 3, 540 * 2, false, Image.FORMAT_RGB8)
		var total := int(dur * 30)
		var toca := 0
		var centro := Vector3(0, .85, -.45) if p[0] not in Gesto.LARGOS else Vector3(-.1, .6, -.8)
		cam.position = centro + Vector3(0, .55, 3.0 if p[0] not in Gesto.LARGOS else 4.0).rotated(Vector3.UP, lado)
		cam.look_at(centro)
		for i in total + 1:
			g.avanzar(float(i) / total)
			f.animar(1.0 / 30.0, 0.0)
			g.mezcla = minf(1.0, g.mezcla + .1)
			if i >= int((toca + .5) * total / LADOS) and toca < LADOS:
				for z in 2:
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var im := get_viewport().get_texture().get_image()
				im.convert(Image.FORMAT_RGB8)
				im.resize(960, 540)
				hoja.blit_rect(im, Rect2i(160, 0, 640, 540), Vector2i(toca % 3 * 640, toca / 3 * 540))
				toca += 1
		hoja.save_jpg(a[0] + "/g_" + p[0] + ".jpg", .9)
		print("GESTO ", p[0])
		for n in sobra:
			n.queue_free()
		g.mundo.queue_free()
		f.queue_free()
		cerrar_fosa()
		await get_tree().process_frame
	get_tree().quit()

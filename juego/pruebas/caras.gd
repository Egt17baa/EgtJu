# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node3D
## Retratos de cerca con los gestos de la cara. Uso: godot --path juego pruebas/caras.tscn -- salida.png [persona...]

func _ready() -> void:
	UI.visible = false
	var args := OS.get_cmdline_user_args()
	var luz := DirectionalLight3D.new()
	luz.rotation = Vector3(-.6, .5, 0)
	luz.light_energy = 1.3
	add_child(luz)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(.45, .5, .56)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color(.75, .8, .9)
	e.environment.ambient_light_energy = .6
	add_child(e)
	var gente := Array(args.slice(1)) if args.size() > 1 else ["remedios", "nico"]
	var gestos := [{}, {"parpadeo": 1.0}, {"abre": .8}, {"redonda": .7}, {"sonrisa": .65}, {"pena": .8}, {"enfado": .75}]
	for f in gente.size():
		for k in gestos.size():
			var p := Figura.new()
			add_child(p)
			p.vestir(gente[f])
			p.sombra.visible = false
			p.position = Vector3(k * .42, -f * .46, 0)
			p.rotation.y = PI
			p.animar(.02, 0.0)
			for g: String in gestos[k]:
				p.cara.set("blend_shapes/" + g, gestos[k][g])
			# solo la cabeza: el cuerpo taparía la fila de abajo
			for m: MeshInstance3D in p.modelo.find_children("*", "MeshInstance3D", true, false):
				m.visible = m == p.cara
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.size = .46 * gente.size()
	c.position = Vector3((gestos.size() - 1) * .21, 1.66 - (gente.size() - 1) * .23, 3)
	add_child(c)
	c.make_current()
	for k in 12:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(args[0])
	get_tree().quit()

# SPDX-License-Identifier: AGPL-3.0-or-later
extends Control
## Mapa con el norte arriba. Un toque o la rueda no hacen nada: solo informa.

const ALCANCE := 85.0
var nivel: Nivel
var alcance := ALCANCE


func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(nivel) or nivel.jugador == null:
		return
	var esc := size.x / (alcance * 2)
	var o := nivel.jugador.global_position
	var m := size / 2
	draw_rect(Rect2(Vector2.ZERO, size), Color(.09, .1, .12, .85))
	var marco := Rect2(Vector2.ZERO, size)
	for r in nivel.bloques:
		var q := Rect2(m + (r.position - Vector2(o.x, o.z)) * esc, r.size * esc).intersection(marco)
		if q.has_area():
			draw_rect(q, Color(.34, .36, .4))
	if nivel is Ciudad:
		var c := nivel as Ciudad
		if o.x < -170.0:
			_trazo(Campo.d.rio, m, o, esc, Color(.2, .42, .6), 13.0)
			_trazo(Campo.d.carretera, m, o, esc, Color(.5, .5, .52), 7.0)
			for s: Array in [Campo.d.senda, Campo.d.subida] + (Campo.d.paseos as Array):
				_trazo(s, m, o, esc, Color(.55, .46, .32), 3.0)
		if o.x > 170.0:
			for r: Rect2 in [Rect2(258, -400, 206, 420), Rect2(258, 36, 206, 400), Rect2(464, 148, 536, 300), Rect2(464, -448, 536, 300), Rect2(790, -148, 210, 296)]:
				var q := Rect2(m + (r.position - Vector2(o.x, o.z)) * esc, r.size * esc).intersection(marco)
				if q.has_area():
					draw_rect(q, Color(.13, .27, .4))
		if alcance < 100.0:
			for d in c.puertas:
				var p := m + Vector2(d.tienda.x - o.x, d.tienda.z - o.z) * esc
				if marco.grow(-4).has_point(p):
					draw_circle(p, 3.0, Interior.COLORES[d.clase])
	for n: Npc in get_tree().get_nodes_in_group("vigilantes"):
		var p := m + Vector2(n.global_position.x - o.x, n.global_position.z - o.z) * esc
		if marco.has_point(p):
			draw_circle(p, 3.5, Color(1, .25, .2) if n.persigue else Color(.35, .6, 1))
	for c: Node3D in get_tree().get_nodes_in_group("camaras"):
		var p := m + Vector2(c.global_position.x - o.x, c.global_position.z - o.z) * esc
		if marco.has_point(p):
			draw_rect(Rect2(p - Vector2(2.5, 2.5), Vector2(5, 5)), Color(1, .5, .3))
	var ob := nivel.posicion_objetivo()
	if ob != Vector3.INF:
		var p := (m + Vector2(ob.x - o.x, ob.z - o.z) * esc).clamp(Vector2(7, 7), size - Vector2(7, 7))
		draw_circle(p, 6, Color(1, .78, .2))
	var g := -nivel.jugador.guinada
	draw_colored_polygon(PackedVector2Array([m + Vector2(0, -8).rotated(g), m + Vector2(5.5, 6).rotated(g), m + Vector2(-5.5, 6).rotated(g)]), Color.WHITE)
	draw_rect(marco, Color(1, 1, 1, .25), false, 2)


func _trazo(l: Array, m: Vector2, o: Vector3, esc: float, c: Color, ancho: float) -> void:
	var marco := Rect2(Vector2.ZERO, size).grow(-ancho * esc * .5)
	for i in l.size() - 1:
		var a := m + Vector2(l[i][0] - o.x, l[i][1] - o.z) * esc
		var b := m + Vector2(l[i + 1][0] - o.x, l[i + 1][1] - o.z) * esc
		if marco.has_point(a) and marco.has_point(b):
			draw_line(a, b, c, maxf(ancho * esc, 1.5))

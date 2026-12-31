# SPDX-License-Identifier: AGPL-3.0-or-later
extends Control
## Mapa con el norte arriba. Un toque o la rueda no hacen nada: solo informa.

const ALCANCE := 85.0
var nivel: Nivel


func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(nivel) or nivel.jugador == null:
		return
	var esc := size.x / (ALCANCE * 2)
	var o := nivel.jugador.global_position
	var m := size / 2
	draw_rect(Rect2(Vector2.ZERO, size), Color(.09, .1, .12, .85))
	var marco := Rect2(Vector2.ZERO, size)
	for r in nivel.bloques:
		var q := Rect2(m + (r.position - Vector2(o.x, o.z)) * esc, r.size * esc).intersection(marco)
		if q.has_area():
			draw_rect(q, Color(.34, .36, .4))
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

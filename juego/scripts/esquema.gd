# SPDX-License-Identifier: AGPL-3.0-or-later
extends Control
## Dibujo de los controles: el móvil con sus botones, o las teclas del ordenador.

const AMBAR := Color(1, .76, .25)
const MOVIL := [
	[Vector2(.13, .70), 46.0, "", "Mover. Inclina poco para caminar", Vector2(.04, .42)], [Vector2(.90, .70), 37.0, "ACCIÓN", "Lo que pida la pantalla", Vector2(.69, .96)],
	[Vector2(.77, .78), 30.0, "CORRER", "Un toque: correr", Vector2(.42, .60)], [Vector2(.63, .84), 30.0, "CAMINAR", "Sin ruido", Vector2(.36, .76)],
	[Vector2(.92, .42), 30.0, "SIGILO", "Agacharse", Vector2(.72, .24)], [Vector2(.79, .52), 30.0, "COCHE", "Sale junto a un coche", Vector2(.36, .32)],
]
const TECLAS := [["W A S D", "Moverte"], ["Ratón", "Mirar"], ["E", "Acción"], ["F", "Subir o bajar del coche"], ["C", "Sigilo"], ["X", "Caminar o trotar"], ["Mayús", "Correr"], ["Espacio", "Saltar"], ["Esc", "Pausa y ajustes"]]


func _init() -> void:
	custom_minimum_size = Vector2(0, 430)


func _draw() -> void:
	var f := get_theme_default_font()
	if UI.es_tactil:
		var r := Rect2(Vector2(4, 4), size - Vector2(8, 8))
		draw_rect(r, Color(1, 1, 1, .05))
		draw_rect(r, Color(1, 1, 1, .35), false, 2)
		draw_string(f, Vector2(size.x * .30, 34), "Desliza el dedo por la derecha para mirar", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, .75))
		for q: Array in MOVIL:
			var c: Vector2 = q[0] * size
			draw_circle(c, q[1], Color(1, .76, .25, .18))
			draw_arc(c, q[1], 0, TAU, 40, AMBAR, 2, true)
			if q[2] == "":
				draw_circle(c, 15, Color(1, 1, 1, .5))
			else:
				var w := f.get_string_size(q[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
				draw_string(f, c + Vector2(-w / 2, 4), q[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
			var t: Vector2 = q[4] * size
			var l := f.get_string_size(q[3], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			var desde := Vector2(clampf(c.x, t.x, t.x + l), t.y + (6 if c.y > t.y else -16))
			draw_line(desde, c + (desde - c).normalized() * q[1], Color(1, 1, 1, .3), 1, true)
			draw_string(f, t, q[3], HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
		return
	for k in TECLAS.size():
		var p := Vector2((k % 2) * size.x * .5, 10 + (k / 2) * 74)
		var w := f.get_string_size(TECLAS[k][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 26
		draw_rect(Rect2(p, Vector2(w, 46)), Color(1, .76, .25, .14))
		draw_rect(Rect2(p, Vector2(w, 46)), AMBAR, false, 2)
		draw_string(f, p + Vector2(13, 31), TECLAS[k][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 20)
		draw_string(f, p + Vector2(w + 14, 30), TECLAS[k][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, .85))

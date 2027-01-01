# SPDX-License-Identifier: AGPL-3.0-or-later
extends Control
## Dibujo de los controles: el móvil con sus botones, o las teclas del ordenador.

const AMBAR := Color(1, .76, .25)
## Dónde está cada botón desde la esquina de abajo a la derecha, su radio, su nombre y para qué sirve: los de tactil.gd.
const MOVIL := [
	[Vector2(105, 120), 62.0, "ACCIÓN", "Lo que pida la pantalla"], [Vector2(95, 255), 44.0, "SIGILO", "Agacharte o cubrirte"],
	[Vector2(240, 80), 46.0, "CORRER", "Un toque: correr"], [Vector2(212, 302), 42.0, "SALTAR", "Por encima de lo bajo"],
	[Vector2(352, 66), 42.0, "CAMINAR", "Sin hacer ruido"], [Vector2(355, 178), 42.0, "GOLPE", "Pelear"],
	[Vector2(225, 205), 44.0, "COCHE", "Sale junto a uno"], [Vector2(455, 62), 40.0, "USAR", "El objeto a mano"],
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
		draw_string(f, Vector2(size.x * .05, 34), "Desliza el dedo por la derecha para mirar", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, .75))
		var real := UI.raiz.size if UI.raiz.size.x > 900.0 else Vector2(1280, 720)
		var e := size / real
		var palanca := Vector2(150, real.y - 150) * e
		draw_circle(palanca, 44, Color(1, .76, .25, .18))
		draw_arc(palanca, 44, 0, TAU, 40, AMBAR, 2, true)
		draw_circle(palanca, 16, Color(1, 1, 1, .5))
		draw_string(f, palanca + Vector2(-50, -60), "Mover. Inclina poco para caminar", HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
		for k in MOVIL.size():
			var q: Array = MOVIL[k]
			var c: Vector2 = (real - q[0]) * e
			var radio: float = q[1] * minf(e.x, e.y) * 1.08
			draw_circle(c, radio, Color(1, .76, .25, .18))
			draw_arc(c, radio, 0, TAU, 40, AMBAR, 2, true)
			var w := f.get_string_size(q[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			var t := mini(11, int(11 * radio * 1.9 / w))
			w = f.get_string_size(q[2], HORIZONTAL_ALIGNMENT_LEFT, -1, t).x
			draw_string(f, c + Vector2(-w / 2, t * .36), q[2], HORIZONTAL_ALIGNMENT_LEFT, -1, t)
			# arriba, donde no hay botones, para qué sirve cada uno
			var p := Vector2(size.x * (.05 + .48 * (k % 2)), 72 + (k / 2) * 30)
			draw_string(f, p, q[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, AMBAR)
			draw_string(f, p + Vector2(82, 0), q[3], HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
		return
	for k in TECLAS.size():
		var p := Vector2((k % 2) * size.x * .5, 10 + (k / 2) * 74)
		var w := f.get_string_size(TECLAS[k][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 26
		draw_rect(Rect2(p, Vector2(w, 46)), Color(1, .76, .25, .14))
		draw_rect(Rect2(p, Vector2(w, 46)), AMBAR, false, 2)
		draw_string(f, p + Vector2(13, 31), TECLAS[k][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 20)
		draw_string(f, p + Vector2(w + 14, 30), TECLAS[k][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, .85))

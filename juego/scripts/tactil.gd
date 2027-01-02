# SPDX-License-Identifier: AGPL-3.0-or-later
extends Control
## Controles táctiles: joystick flotante a la izquierda, cámara a la derecha y botones.

var dedo_mover := -1
var origen := Vector2.ZERO
var actual := Vector2.ZERO
var dedos := {}                ## índice -> acción pulsada o "camara"
var botones := {}
var con_coche := false
var en_barco := false
var en_aire := false


func _process(_dt: float) -> void:
	var s := size
	botones = {
		"accion": [Vector2(s.x - 105, s.y - 120), 62.0, "ACCIÓN"], "correr": [Vector2(s.x - 240, s.y - 80), 46.0, "CORRER"],
		"ritmo": [Vector2(s.x - 352, s.y - 66), 42.0, "TROTAR" if ritmo_lento() else "CAMINAR"],
		"agachar": [Vector2(s.x - 95, s.y - 255), 44.0, "CUBRIR" if _jugador() and _jugador().rival() else "SIGILO"], "coche": [Vector2(s.x - 225, s.y - 205), 44.0, "BARCO" if en_barco else "COCHE"],
		"golpear": [Vector2(s.x - 355, s.y - 178), 42.0, "GOLPE"], "subir": [Vector2(s.x - 212, s.y - 302), 42.0, "SALTAR"],
		"pausa": [Vector2(s.x - 232, 46), 28.0, "II"], "objetos": [Vector2(s.x - 300, 46), 28.0, "BOLSA"],
		"usar": [Vector2(s.x - 455, s.y - 62), 40.0, "USAR"],
	}
	if en_aire and al_volante():
		for b in ["correr", "agachar", "accion", "ritmo", "golpear", "usar"]:
			botones.erase(b)
		botones.subir = [Vector2(s.x - 105, s.y - 250), 60.0, "SUBIR"]
		botones.descender = [Vector2(s.x - 105, s.y - 105), 60.0, "BAJAR"]
		botones.coche = [Vector2(s.x - 255, s.y - 90), 44.0, "SALIR"]
	elif en_aire:
		botones.coche[2] = "VOLAR"
	if al_volante() and RadioCoche.suena_en(_jugador().coche):
		botones.radio = [Vector2(s.x - 355, s.y - 178), 42.0, "RADIO"]
	queue_redraw()


func _jugador() -> Jugador:
	return UI.minimapa.nivel.jugador if is_instance_valid(UI.minimapa.nivel) else null


func ritmo_lento() -> bool:
	var j := _jugador()
	return j != null and j.camina


func al_volante() -> bool:
	var j := _jugador()
	return j != null and j.coche != null


func soltar_todo() -> void:
	Juego.correr_fijo = false
	dedo_mover = -1
	Juego.mover = Vector2.ZERO
	for d in dedos:
		if dedos[d] != "camara":
			Input.action_release(dedos[d])
	dedos.clear()


func _input(e: InputEvent) -> void:
	if not visible:
		return
	if e is InputEventScreenTouch:
		var p: Vector2 = make_input_local(e).position
		if e.pressed:
			if p.x > size.x - 200 and p.y < 194:
				UI.abrir_libreta.call_deferred(0)
				return
			for b in botones:
				if (b == "coche" and not con_coche) or (b in ["ritmo", "golpear", "usar"] and al_volante()) or (b == "subir" and al_volante() and not en_aire):
					continue
				if p.distance_to(botones[b][0]) < botones[b][1] * 1.15:
					if b == "pausa":
						UI.alternar_pausa.call_deferred()
						return
					if b == "objetos":
						UI.abrir_libreta.call_deferred(1)
						return
					dedos[e.index] = b
					if b == "correr" and not al_volante():
						Juego.correr_fijo = not Juego.correr_fijo
						return
					Input.action_press(b)
					return
			if p.x < size.x * .42 and dedo_mover < 0:
				dedo_mover = e.index
				origen = p
				actual = p
			else:
				dedos[e.index] = "camara"
		elif e.index == dedo_mover:
			dedo_mover = -1
			Juego.mover = Vector2.ZERO
		elif dedos.has(e.index):
			if dedos[e.index] != "camara":
				Input.action_release(dedos[e.index])
			dedos.erase(e.index)
	elif e is InputEventScreenDrag:
		var l: InputEventScreenDrag = make_input_local(e)
		if dedo_mover < 0 and not dedos.has(e.index) and l.position.x < size.x * .42:
			dedo_mover = e.index   # el dedo seguía apoyado al cerrarse un diálogo
			origen = l.position
		if e.index == dedo_mover:
			actual = l.position
			Juego.mover = ((actual - origen) / 75.0).limit_length(1.0)
		elif dedos.get(e.index, "") == "camara":
			Juego.girar += l.relative * 0.0052


func _draw() -> void:
	if botones.is_empty():
		return
	var f := get_theme_default_font()
	var c := origen if dedo_mover >= 0 else Vector2(150, size.y - 150)
	draw_circle(c, 78, Color(1, 1, 1, .07))
	draw_arc(c, 78, 0, TAU, 48, Color(1, 1, 1, .3), 2, true)
	draw_circle(c + (Juego.mover * 60 if dedo_mover >= 0 else Vector2.ZERO), 32, Color(1, 1, 1, .32))
	for b in botones:
		if (b == "coche" and not con_coche) or (b in ["ritmo", "golpear", "usar"] and al_volante()) or (b == "subir" and al_volante() and not en_aire):
			continue
		var q: Array = botones[b]
		var on: bool = b in dedos.values() or (b == "correr" and Juego.correr_fijo)
		draw_circle(q[0], q[1], Color(1, .75, .2, .45) if on else Color(.05, .06, .08, .5))
		draw_arc(q[0], q[1], 0, TAU, 40, Color(1, 1, 1, .45), 2, true)
		if b == "usar" and Objetos.QUE.has(Juego.a_mano):      # se ve qué objeto es, no una palabra
			draw_texture_rect(Objetos.icono(Juego.a_mano), Rect2(q[0] - Vector2(25, 25), Vector2(50, 50)), false)
			continue
		var t := 15 if q[1] > 30 else 18
		var w := f.get_string_size(q[2], HORIZONTAL_ALIGNMENT_LEFT, -1, t)
		if w.x > q[1] * 1.7:        # que el rótulo no se salga del círculo
			t = int(t * q[1] * 1.7 / w.x)
			w = f.get_string_size(q[2], HORIZONTAL_ALIGNMENT_LEFT, -1, t)
		draw_string(f, q[0] + Vector2(-w.x / 2, t * .36), q[2], HORIZONTAL_ALIGNMENT_LEFT, -1, t)

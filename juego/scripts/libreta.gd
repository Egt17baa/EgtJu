# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Libreta extends Control
## Lo que se abre con Enter: el mapa y los objetos guardados, cada uno en su pestaña. El mundo espera.

var nivel: Nivel
var mapa: Mapa
var bolsa: Control
var elegido := ""
var pestanas: Array[Button] = []
var _rejilla: VBoxContainer
var _detalle: VBoxContainer


static func abrir(n: Nivel, cual := 0) -> Libreta:
	var l := Libreta.new()
	l.nivel = n
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.process_mode = Node.PROCESS_MODE_ALWAYS
	l._montar()
	l.ver(cual)
	return l


func _montar() -> void:
	var fondo := ColorRect.new()
	fondo.color = Color(.035, .045, .06)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	var barra := HBoxContainer.new()
	barra.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	barra.offset_left = 18
	barra.offset_right = -18
	barra.offset_top = 8
	barra.offset_bottom = 58
	barra.add_theme_constant_override("separation", 8)
	add_child(barra)
	for k in 2:
		var b := Button.new()
		b.text = ["Mapa", "Objetos"][k]
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(150, 48)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(func() -> void:
			Sonido.tocar("clic")
			ver(k))
		pestanas.append(b)
		barra.add_child(b)
	var l := Label.new()
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.modulate.a = .6
	l.add_theme_font_size_override("font_size", 16)
	l.text = "%s   ·   %d €" % [Ciudad.barrio(nivel.jugador.global_position) if nivel is Ciudad else "", Juego.dinero]
	barra.add_child(l)
	var x := Button.new()
	x.text = "Cerrar"
	x.custom_minimum_size = Vector2(110, 48)
	x.focus_mode = Control.FOCUS_NONE
	x.pressed.connect(func() -> void: UI.alternar_pausa.call_deferred())
	barra.add_child(x)
	mapa = Mapa.crear(nivel)
	bolsa = Control.new()
	for c: Control in [mapa, bolsa]:
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		c.offset_top = 64
		add_child(c)
	_montar_bolsa()


func ver(cual: int) -> void:
	mapa.visible = cual == 0
	mapa.set_process(cual == 0)
	bolsa.visible = cual == 1
	for k in 2:
		pestanas[k].set_pressed_no_signal(k == cual)


func _montar_bolsa() -> void:
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 18
	h.offset_right = -18
	h.offset_bottom = -18
	h.offset_top = 8
	h.add_theme_constant_override("separation", 18)
	bolsa.add_child(h)
	var s := ScrollContainer.new()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	h.add_child(s)
	_rejilla = VBoxContainer.new()
	_rejilla.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rejilla.add_theme_constant_override("separation", 6)
	s.add_child(_rejilla)
	var p := PanelContainer.new()
	p.custom_minimum_size.x = 390
	h.add_child(p)
	_detalle = VBoxContainer.new()
	_detalle.add_theme_constant_override("separation", 12)
	p.add_child(_detalle)
	_repasar()


func _rotulo(donde: Node, t: String, tam: int, c := Color.WHITE) -> void:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", tam)
	l.modulate = c
	donde.add_child(l)


func _repasar() -> void:
	for c: Node in [_rejilla, _detalle]:
		for h in c.get_children():
			c.remove_child(h)
			h.queue_free()
	if not nivel is Ciudad:
		_rotulo(_rejilla, "No llevas nada encima.", 20)
		_rotulo(_detalle, "Aquí no tienes tus cosas." , 18, Color(1, 1, 1, .7))
		return
	var hay := Objetos.lista(nivel)
	if elegido == "" or not hay.any(func(q: Array) -> bool: return q[0] == elegido):
		elegido = hay[0][0] if not hay.is_empty() else ""
	var todo := HFlowContainer.new()
	todo.add_theme_constant_override("h_separation", 26)
	todo.add_theme_constant_override("v_separation", 16)
	_rejilla.add_child(todo)
	for t: String in Objetos.TIPOS:
		var suyos := hay.filter(func(q: Array) -> bool: return Objetos.QUE[q[0]][1] == t)
		if suyos.is_empty():
			continue
		var v := VBoxContainer.new()
		todo.add_child(v)
		var l := Label.new()
		l.text = Objetos.TIPOS[t][0]
		l.add_theme_font_size_override("font_size", 18)
		l.modulate = (Objetos.TIPOS[t][1] as Color).lightened(.5)
		v.add_child(l)
		var g := GridContainer.new()
		g.columns = 5
		g.add_theme_constant_override("h_separation", 10)
		g.add_theme_constant_override("v_separation", 10)
		v.add_child(g)
		for q: Array in suyos:
			g.add_child(_ficha(q[0], q[1]))
	if elegido == "":
		_rotulo(_rejilla, "No llevas nada encima.", 20)
		return
	_mostrar(elegido)


func _ficha(id: String, cuantos: int) -> Button:
	var c := Objetos.color(id)
	var b := Button.new()
	b.custom_minimum_size = Vector2(148, 142)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	for e: String in ["normal", "hover", "pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = c.darkened(.55 if e == "normal" else .4)
		s.border_color = Color(1, .78, .3) if id == elegido else c
		s.set_border_width_all(3 if id == elegido else 1)
		s.set_corner_radius_all(10)
		b.add_theme_stylebox_override(e, s)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var i := TextureRect.new()
	i.texture = Objetos.icono(id)
	i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	i.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	i.size_flags_vertical = Control.SIZE_EXPAND_FILL
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(i)
	var l := Label.new()
	l.text = Objetos.QUE[id][0] + (" ×%d" % cuantos if cuantos > 1 else "")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 15)
	v.add_child(l)
	if id == Juego.a_mano:
		var r := Label.new()
		r.text = "A MANO"
		r.add_theme_font_size_override("font_size", 11)
		r.modulate = Color(1, .78, .3)
		r.position = Vector2(8, 5)
		b.add_child(r)
	b.pressed.connect(func() -> void:
		Sonido.tocar("clic", -8.0)
		elegido = id
		_repasar.call_deferred())
	return b


func _mostrar(id: String) -> void:
	var q: Array = Objetos.QUE[id]
	var i := TextureRect.new()
	i.texture = Objetos.icono(id)
	i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	i.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	i.custom_minimum_size.y = 150
	_detalle.add_child(i)
	_rotulo(_detalle, q[0], 26)
	_rotulo(_detalle, Objetos.TIPOS[q[1]][0], 15, Objetos.color(id).lightened(.5))
	_rotulo(_detalle, q[2], 18, Color(1, 1, 1, .88))
	var ops: Array[Array] = []
	if q[1] == "llaves":
		ops.append([q[3], func() -> void:
			for s in mapa.sitios:
				if s.nombre == ({"avioneta": "Aeroclub", "helicoptero": "Helipuerto"}.get(id, "Pantalán de Nueva Almudena")):
					ver(0)
					mapa.elegir_sitio(s)
					mapa.ir_a(Vector2(s.p.x, s.p.z), 3.2)])
	elif q[3] != "":
		ops.append([q[3], func() -> void:
			UI.alternar_pausa()
			Objetos.usar(id, nivel.jugador)])
		if Juego.a_mano != id:
			ops.append(["Tener a mano (%s)" % ("botón USAR" if UI.es_tactil else "tecla R"), func() -> void:
				Juego.a_mano = id
				_repasar()])
	for o in ops:
		var b := Button.new()
		b.text = o[0]
		b.custom_minimum_size.y = 50
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void:
			Sonido.tocar("clic")
			(o[1] as Callable).call_deferred())
		_detalle.add_child(b)

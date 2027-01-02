# SPDX-License-Identifier: AGPL-3.0-or-later
extends CanvasLayer
## Toda la interfaz: HUD, diálogos, elecciones, pausa y controles táctiles.

signal seguir
signal elegido(i: int)

const AMBAR := Color(1, .76, .25)
const ROJO := Color(.95, .25, .2)
var raiz := Control.new()
var hud := Control.new()
var estado := Label.new()
var barra := ProgressBar.new()
var barra_txt := Label.new()
var lb_objetivo := Label.new()
var lb_accion := Label.new()
var pr_accion := ProgressBar.new()
var pr_aguante := ProgressBar.new()
var pr_salud := ProgressBar.new()
var lb_aviso := Label.new()
var marca := Label.new()
var vineta := ColorRect.new()
var minimapa: Control
var tactil: Control
var negro := ColorRect.new()
var panel := PanelContainer.new()
var lb_nombre := Label.new()
var lb_texto := Label.new()
var lb_seguir := Label.new()
var menu_marco := CenterContainer.new()
var menu := PanelContainer.new()
var menu_caja := VBoxContainer.new()
var pausa: Control
var portada: Control           ## Menú principal.
var es_tactil := false
var en_dialogo := false
var en_menu := false
var t_aviso := 0.0
var pensando := false          ## La IA está contestando: la pausa la interrumpe.
var ultimo_detalle := ""
var automatico := false        ## Pruebas: los diálogos avanzan solos.
var responder := func(_titulo: String, _ops: Array) -> int: return 0
var historial: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	es_tactil = OS.has_feature("mobile")
	if es_tactil:
		poner_fps(int(Juego.ajuste("fps", 60)))
	poner_calidad(Clima.calidad())
	Ajustes.poner_volumen(clampf(Juego.ajuste("volumen", 1.0), 0.0, 1.0))
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.theme = _tema()
	add_child(raiz)
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(hud)
	vineta.set_anchors_preset(Control.PRESET_FULL_RECT)
	vineta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := Shader.new()
	s.code = "shader_type canvas_item; uniform float a = 0.0; uniform float golpe = 0.0; void fragment(){ float d = distance(UV, vec2(0.5)); COLOR = vec4(0.55,0.0,0.0, smoothstep(0.38,0.8,d) * a + smoothstep(0.2,0.75,d) * golpe * 0.8); }"
	var sm := ShaderMaterial.new()
	sm.shader = s
	vineta.material = sm
	hud.add_child(vineta)
	_poner(estado, Vector2(24, 16), 21)
	_poner(barra_txt, Vector2(24, 48), 14)
	_barra(barra, ROJO)
	barra.position = Vector2(24, 74)
	barra.custom_minimum_size = Vector2(230, 9)
	barra.size = Vector2(230, 9)
	hud.add_child(barra)
	# velo superior: el texto se lee igual de día sobre fachadas claras
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, .62))
	g.set_color(1, Color(0, 0, 0, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 4
	gt.height = 64
	gt.fill_from = Vector2.ZERO
	gt.fill_to = Vector2(0, 1)
	var velo := TextureRect.new()
	velo.texture = gt
	velo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	velo.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	velo.offset_bottom = 110
	hud.add_child(velo)
	hud.move_child(velo, 0)
	lb_objetivo.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_centrar(lb_objetivo, 18, 20)
	lb_aviso.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_centrar(lb_aviso, 108, 22)
	lb_aviso.modulate = AMBAR
	lb_accion.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_centrar(lb_accion, -150, 20)
	for q in [[pr_accion, -112, 220, AMBAR], [pr_aguante, -24, 180, Color(.75, .85, 1)], [pr_salud, -40, 180, Color(.85, .2, .18)]]:
		var b: ProgressBar = q[0]
		_barra(b, q[3])
		b.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		b.offset_left = -q[2] / 2.0
		b.offset_right = q[2] / 2.0
		b.offset_top = q[1]
		b.offset_bottom = q[1] + 8
		hud.add_child(b)
	minimapa = preload("res://scripts/minimapa.gd").new()
	minimapa.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimapa.offset_left = -194
	minimapa.offset_right = -24
	minimapa.offset_top = 18
	minimapa.offset_bottom = 188
	minimapa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(minimapa)
	marca.add_theme_font_size_override("font_size", 17)
	marca.modulate = AMBAR
	marca.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(marca)
	tactil = preload("res://scripts/tactil.gd").new()
	tactil.set_anchors_preset(Control.PRESET_FULL_RECT)
	tactil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tactil.visible = false
	raiz.add_child(tactil)
	negro.color = Color.BLACK
	negro.set_anchors_preset(Control.PRESET_FULL_RECT)
	negro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(negro)
	# diálogo, por encima del fundido para poder narrar en negro
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 150
	panel.offset_right = -150
	panel.offset_top = -200
	panel.offset_bottom = -28
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(panel)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(v)
	lb_nombre.modulate = AMBAR
	lb_nombre.add_theme_font_size_override("font_size", 20)
	lb_texto.add_theme_font_size_override("font_size", 22)
	lb_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lb_texto.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lb_seguir.text = "Toca para seguir" if es_tactil else "E o clic para seguir"
	lb_seguir.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lb_seguir.modulate = Color(1, 1, 1, .5)
	lb_seguir.add_theme_font_size_override("font_size", 14)
	for l in [lb_nombre, lb_texto, lb_seguir]:
		v.add_child(l)
	panel.visible = false
	menu_marco.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(menu_marco)
	menu.custom_minimum_size.x = 640
	menu_caja.add_theme_constant_override("separation", 10)
	menu.add_child(menu_caja)
	menu.visible = false
	menu_marco.add_child(menu)
	# con muchas opciones o textos largos encoge lo justo para caber entero
	var encajar := func() -> void:
		# el marco crece con el menú: el hueco de verdad es la pantalla menos el teclado
		var k := minf(1.0, (raiz.size.y + menu_marco.offset_bottom - 16.0) / maxf(menu.size.y, 1.0))
		menu_marco.pivot_offset = Vector2(menu_marco.size.x / 2.0, 8.0 / (1.0 - k) if k < 1.0 else 0.0)
		menu_marco.scale = Vector2.ONE * k
	menu.resized.connect(encajar)
	menu_marco.resized.connect(encajar)
	hud.visible = false


func _tema() -> Theme:
	var t := Theme.new()
	t.default_font_size = 18
	var est := func(c: Color, borde: Color, m: int) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = c
		s.border_color = borde
		s.set_border_width_all(1)
		s.set_corner_radius_all(6)
		s.set_content_margin_all(m)
		return s
	t.set_stylebox("panel", "PanelContainer", est.call(Color(.03, .035, .05, .93), Color(1, 1, 1, .12), 22))
	t.set_stylebox("normal", "Button", est.call(Color(.1, .11, .14), Color(1, 1, 1, .1), 13))
	t.set_stylebox("hover", "Button", est.call(Color(.17, .18, .22), AMBAR, 13))
	t.set_stylebox("pressed", "Button", est.call(Color(.3, .23, .08), AMBAR, 13))
	t.set_color("font_pressed_color", "Button", AMBAR)
	t.set_stylebox("focus", "Button", est.call(Color(0, 0, 0, 0), AMBAR, 13))
	return t


func _poner(l: Label, p: Vector2, t: int) -> void:
	l.position = p
	_contorno(l, t)
	hud.add_child(l)


func _contorno(l: Label, t: int) -> void:
	l.add_theme_font_size_override("font_size", t)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, .75))


func _centrar(l: Label, y: float, t: int) -> void:
	_contorno(l, t)
	l.offset_left = -330
	l.offset_right = 330
	l.offset_top = y
	l.offset_bottom = y + 30
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.add_child(l)


func _barra(b: ProgressBar, c: Color) -> void:
	b.show_percentage = false
	b.add_theme_font_size_override("font_size", 1)
	b.max_value = 1.0
	b.step = 0.001
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f := StyleBoxFlat.new()
	f.bg_color = Color(0, 0, 0, .55)
	f.set_corner_radius_all(3)
	var l := StyleBoxFlat.new()
	l.bg_color = c
	l.set_corner_radius_all(3)
	b.add_theme_stylebox_override("background", f)
	b.add_theme_stylebox_override("fill", l)


func poner_portada(m: Control) -> void:
	portada = m
	raiz.add_child(m)
	raiz.move_child(m, negro.get_index())


func limpiar() -> void:
	if is_instance_valid(portada):
		portada.queue_free()
	portada = null
	if pausa:
		alternar_pausa()
	hud.visible = false
	if _lentes:
		ver_prismaticos(false)
	panel.visible = false
	menu.visible = false
	en_dialogo = false
	en_menu = false
	pensando = false
	Cerebro.cancelar()
	tactil.soltar_todo()
	vineta.material.set_shader_parameter("a", 0.0)
	lb_aviso.text = ""
	Sonido.tension(0.0)


func mostrar_hud(n: Nivel) -> void:
	hud.visible = true
	minimapa.nivel = n
	minimapa.alcance = minimapa.ALCANCE


func fundir(a: float, seg := 0.45) -> void:
	if automatico:
		negro.color.a = a
		return
	var t := create_tween()
	t.tween_property(negro, "color:a", a, seg)
	await t.finished


func objetivo(t: String) -> void:
	lb_objetivo.text = t


func aviso(t: String, mal := false) -> void:
	historial.append(t)
	lb_aviso.text = t
	lb_aviso.modulate = ROJO.lightened(.25) if mal else AMBAR
	t_aviso = 4.5
	Sonido.tocar("alerta" if mal else "clic", -8.0)


func escribiendo() -> bool:
	return en_dialogo and lb_texto.visible_ratio < 1.0


const DE_RADIO := ["Emisora", "Marcos", "Inspectora Duarte", "Gálvez"]      ## Si no están delante con su nombre, no habla nadie por ellos.


## De qué boca sale esa frase: quien se llame así y esté delante. Los pensamientos y la radio no mueven ninguna.
func _cara_de(quien: String, texto: String) -> Figura:
	if automatico or not is_instance_valid(minimapa.nivel) or texto.begins_with("("):      # en los cambios de fase el nivel puede haberse ido ya
		return null
	var n: Nivel = minimapa.nivel
	if n.jugador == null:
		return null
	if quien == "Tú":
		return n.jugador.figura
	var mejor: Figura = null
	var d := 3.6
	for x in n.get_children():
		if x is Npc and not x.muerto and x.ko <= 0.0:
			var dx: float = x.global_position.distance_to(n.jugador.global_position)
			if x.nombre != "" and (x.nombre == quien or x.nombre.ends_with(" " + quien)) and dx < 14.0:
				return x.figura
			if dx < d and x.nombre == "":
				d = dx
				mejor = x.figura
	return null if quien in DE_RADIO else mejor


## `voz`: frases locutadas que corresponden al texto, si no coinciden con él. Vacío = sin locución.
func decir(quien: String, texto: String, voz: Array = [texto]) -> void:
	historial.append(quien + ": " + texto)
	Sonido.orador = _cara_de(quien, texto)
	Sonido.hablar(quien, voz)
	if automatico:
		await get_tree().process_frame
		return
	Juego.bloqueado = true
	en_dialogo = true
	panel.visible = true
	lb_nombre.text = quien
	lb_nombre.visible = quien != ""
	lb_texto.text = texto
	lb_texto.visible_ratio = 0.0
	await seguir
	_dicho_en = Time.get_ticks_msec()
	Sonido.callar()
	Sonido.orador = null
	panel.visible = false
	en_dialogo = false
	Juego.bloqueado = false


var _golpe := 0.0
var _dicho_en := -9999          ## Milisegundos en que se cerró el último diálogo.


## Golpe recibido: la imagen da un tirón.
func sacudir() -> void:
	var n: Nivel = minimapa.nivel
	if automatico or not is_instance_valid(n) or n.jugador == null:
		return
	var c := n.jugador.camara
	var t := c.create_tween()
	for k in 4:
		t.tween_property(c, "h_offset", (.09 if k % 2 else -.09) * (1.0 - k * .25), .035)
	t.tween_property(c, "h_offset", 0.0, .05)
	_golpe = 1.0


## Pide una frase escrita. Vacío si se cancela.
## Se escribe o se toca una de las [param ideas].
func preguntar(titulo: String, detalle := "", ideas: Array = []) -> String:
	if automatico:
		await get_tree().process_frame
		return ""
	Juego.bloqueado = true
	en_menu = true
	for h in menu_caja.get_children():
		h.free()
	var l := Label.new()
	l.text = titulo
	l.add_theme_font_size_override("font_size", 23)
	l.modulate = AMBAR
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu_caja.add_child(l)
	if detalle != "":
		var d := Label.new()
		d.text = detalle
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		menu_caja.add_child(d)
	var tocada := [""]
	var botones: Array[Button] = []
	for q: String in ideas:
		var b := Button.new()
		b.text = q
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(590, 46)
		b.pressed.connect(func() -> void:
			tocada[0] = q
			elegido.emit.call_deferred(1))
		menu_caja.add_child(b)
		botones.append(b)
	var t := LineEdit.new()
	t.placeholder_text = "Escribe lo que le dices…"
	t.max_length = 200
	t.custom_minimum_size = Vector2(590, 56)
	menu_caja.add_child(t)
	var fila := HBoxContainer.new()
	menu_caja.add_child(fila)
	for q: Array in [["Decirlo", 1], ["Despedirse", 0]]:
		var b := Button.new()
		b.text = q[0]
		b.custom_minimum_size = Vector2(290, 52)
		b.pressed.connect(func() -> void: elegido.emit.call_deferred(q[1]))
		fila.add_child(b)
	t.text_submitted.connect(func(_x: String) -> void: elegido.emit.call_deferred(1))
	menu.visible = true
	if es_tactil:
		# el teclado del móvil tapa media pantalla: al escribir, el cuadro sube y deja solo lo necesario
		var al_escribir := func(si: bool) -> void:
			menu_marco.offset_bottom = -raiz.size.y * .46 if si else 0.0
			for b in botones:
				b.visible = not si
		t.focus_entered.connect(al_escribir.bind(true))
		t.focus_exited.connect(al_escribir.bind(false))
		if ideas.is_empty():
			t.grab_focus.call_deferred()
	else:
		t.grab_focus.call_deferred()
	var r: int = await elegido
	var texto: String = tocada[0] if tocada[0] != "" else t.text.strip_edges()
	menu.visible = false
	menu_marco.offset_bottom = 0.0
	en_menu = false
	Juego.bloqueado = false
	return texto if r == 1 else ""


## Texto que va apareciendo según se piensa. Se cierra con [method decir] o [method callar_vivo].
func vivo(quien: String, texto: String) -> void:
	if automatico:
		return
	Juego.bloqueado = true
	pensando = true
	panel.visible = true
	lb_nombre.text = quien
	lb_nombre.visible = true
	lb_texto.text = texto if texto != "" else "…\n(Pausa: dejarlo)"
	lb_texto.visible_ratio = 1.0


func callar_vivo() -> void:
	if automatico or not pensando:
		return
	pensando = false
	panel.visible = false
	Juego.bloqueado = false


func conversar(lineas: Array) -> void:
	for l in lineas:
		if l.size() > 2:
			await decir(l[0], l[1], l[2])
		else:
			await decir(l[0], l[1])


func elegir(titulo: String, opciones: Array, detalle := "") -> int:
	historial.append("? " + titulo)
	ultimo_detalle = detalle
	if automatico:
		await get_tree().process_frame
		return responder.call(titulo, opciones)
	Juego.bloqueado = true
	en_menu = true
	for h in menu_caja.get_children():
		h.free()
	var l := Label.new()
	l.text = titulo
	l.add_theme_font_size_override("font_size", 25)
	l.modulate = AMBAR
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu_caja.add_child(l)
	if detalle != "":
		var d := Label.new()
		d.text = detalle
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		menu_caja.add_child(d)
	# Se responde cuando el botón ya ha acabado con la pulsación: lo que sigue suele abrir otro menú y destruir
	# estos botones, y destruir uno que aún está emitiendo «pressed» cierra el juego en la versión final.
	var pulsado := [false]
	# justo después de un diálogo, la pulsación de más que iba a pasarlo no elige: se espera medio segundo
	if Time.get_ticks_msec() - _dicho_en < 500:
		pulsado[0] = true
		menu_caja.modulate.a = .45
		get_tree().create_timer(.5).timeout.connect(func() -> void:
			pulsado[0] = false
			menu_caja.modulate.a = 1.0)
	for i in opciones.size():
		var b := Button.new()
		b.text = opciones[i]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(590, 52)
		b.pressed.connect(func() -> void:
			if pulsado[0]:
				return
			pulsado[0] = true
			Sonido.tocar("clic")
			elegido.emit.call_deferred(i))
		menu_caja.add_child(b)
		if i == 0:
			b.grab_focus.call_deferred()
	menu.visible = true
	var r: int = await elegido
	menu.visible = false
	en_menu = false
	Juego.bloqueado = false
	return r


var _subir_en := -1             ## Cuadro de física en que Espacio (o su botón del mando) pasó un diálogo.


## Esa pulsación ya se ha gastado en el diálogo: ni salta ni hace subir al helicóptero hasta soltarla.
func subir_gastado() -> bool:
	return _subir_en >= 0


func _input(e: InputEvent) -> void:
	if en_dialogo and pausa == null:
		var si: bool = e.is_action_pressed("accion") or e.is_action_pressed("ui_accept") or (e is InputEventScreenTouch and e.pressed) or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and e.device != InputEvent.DEVICE_ID_EMULATION)
		if si:
			get_viewport().set_input_as_handled()
			if e.is_action("subir"):
				_subir_en = Engine.get_physics_frames()
			if lb_texto.visible_ratio < 1.0:
				lb_texto.visible_ratio = 1.0
			else:
				Sonido.tocar("clic", -8.0)
				seguir.emit()
	elif e.is_action_pressed("pausa") and hud.visible and not en_menu and not en_dialogo:
		alternar_pausa()
	elif pausa is Libreta and (e.is_action_pressed("mapa") or e.is_action_pressed("objetos")) and not (pausa as Libreta).mapa.buscador.has_focus():
		alternar_pausa()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("mapa") or e.is_action_pressed("objetos"):
		if abrir_libreta(0 if e.is_action_pressed("mapa") else 1):
			get_viewport().set_input_as_handled()


## Mapa (0) u objetos (1). Solo se abre mientras se juega.
func abrir_libreta(cual: int) -> bool:
	var n: Nivel = minimapa.nivel if is_instance_valid(minimapa.nivel) else null
	if n == null or n.jugador == null or not hud.visible or pausa or en_menu or en_dialogo or Juego.bloqueado or n.jugador.cae:
		return false
	get_tree().paused = true
	tactil.soltar_todo()
	pausa = Libreta.abrir(n, cual)
	raiz.add_child(pausa)
	Sonido.tocar("clic")
	return true


var _lentes: ColorRect
var _lb_lentes := Label.new()


func ver_prismaticos(si: bool) -> void:
	if _lentes == null:
		_lentes = ColorRect.new()
		_lentes.set_anchors_preset(Control.PRESET_FULL_RECT)
		_lentes.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var s := Shader.new()
		s.code = "shader_type canvas_item; uniform float aspecto = 1.78; void fragment(){ vec2 p = (UV - .5) * vec2(aspecto, 1.0); p.x = abs(p.x); float d = length(p - vec2(.3, 0.0)) - .46; float c = length(p) ; float cruz = step(abs(p.y), .0012) * step(p.x, .035) + step(p.x, .0012) * step(abs(p.y), .035); COLOR = vec4(vec3(.9, .5, .2) * cruz * step(d, 0.0), max(smoothstep(-.02, .015, d), cruz * .8)); }"
		var m := ShaderMaterial.new()
		m.shader = s
		_lentes.material = m
		hud.add_child(_lentes)
		hud.move_child(_lentes, 0)
		_lb_lentes.set_anchors_preset(Control.PRESET_CENTER)
		_centrar(_lb_lentes, 70, 19)
	_lentes.visible = si
	_lb_lentes.visible = si


## Qué hay en el centro de los prismáticos y a cuántos metros.
func _leer_lentes(j: Jugador) -> void:
	var s := _lentes.size
	(_lentes.material as ShaderMaterial).set_shader_parameter("aspecto", s.x / maxf(s.y, 1.0))
	var o := j.camara.global_position
	var f := -j.camara.global_basis.z
	var mejor: Node3D = null
	var ang := .022
	for g: String in ["npcs", "camaras", "coches"]:
		for n: Node3D in get_tree().get_nodes_in_group(g):
			var d := n.global_position + Vector3(0, 0.0 if g == "camaras" else 1.0, 0) - o
			if n.visible and d.length() < 420.0 and f.angle_to(d) < ang:
				ang = f.angle_to(d)
				mejor = n
	_lb_lentes.text = ""
	if mejor:
		var que := "Coche"
		if mejor.is_in_group("camaras"):
			que = "Cámara"
		elif mejor.is_in_group("vigilantes"):
			que = "Policía"
		elif mejor is Npc:
			que = "Persona"
		elif mejor is Aeronave:
			que = {"avioneta": "Avioneta", "helicoptero": "Helicóptero", "avion": "Avión"}[mejor.tipo]
		elif mejor is Barco:
			que = "Barco"
		elif mejor.policial:
			que = "Coche de policía"
		_lb_lentes.text = "%s · %d m" % [que, roundi(mejor.global_position.distance_to(o))]


func _notification(que: int) -> void:
	if que == NOTIFICATION_WM_GO_BACK_REQUEST and pausa:      # el gesto de atrás cierra la pausa, el mapa y los objetos
		alternar_pausa()
		return
	if que in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_GO_BACK_REQUEST] and hud.visible and pausa == null and not en_menu and not en_dialogo:
		alternar_pausa()


const ESCALAS := [[.75, .85, 1.0, 1.0], [.55, .72, .9, 1.0]]      ## Resolución 3D por calidad: ordenador y móvil.
var escala := Escala.new()


func poner_calidad(q: int) -> void:
	escala.elegir_tope(ESCALAS[1 if es_tactil else 0][q])
	get_window().scaling_3d_scale = escala.escala
	get_window().msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_2X if es_tactil else Viewport.MSAA_4X, Viewport.MSAA_4X][q]


## Fotogramas por segundo en el móvil: 60 o 120.
func poner_fps(n: int) -> void:
	escala.elegir_fps(clampi(n, 60, 120))
	Engine.max_fps = escala.limite()


func _ajustar_escala(dt: float, jugando: bool) -> void:
	if jugando:      # en menús y pausa la medida no dice nada de la partida
		escala.pantalla = DisplayServer.screen_get_refresh_rate()
		if escala.medir(dt):
			get_window().scaling_3d_scale = escala.escala
	var tope := escala.limite(jugando)
	if Engine.max_fps != tope:
		Engine.max_fps = tope


func alternar_pausa() -> void:
	if pensando:
		Cerebro.cancelar()
		callar_vivo()
		return
	if pausa:
		pausa.queue_free()
		pausa = null
		get_tree().paused = false
		return
	get_tree().paused = true
	tactil.soltar_todo()
	pausa = Control.new()
	pausa.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.add_child(pausa)
	# el panel nunca pasa del alto de la pantalla: los botones están siempre a la vista y solo se desplazan los ajustes
	var p := PanelContainer.new()
	pausa.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.anchor_left = .5
	p.anchor_right = .5
	p.offset_left = -310
	p.offset_right = 310
	p.offset_top = 20
	p.offset_bottom = -20
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	p.add_child(col)
	var arriba := HBoxContainer.new()
	arriba.add_theme_constant_override("separation", 10)
	col.add_child(arriba)
	var l := Label.new()
	l.text = "Pausa"
	l.add_theme_font_size_override("font_size", 28)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arriba.add_child(l)
	var des := ScrollContainer.new()
	des.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	des.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(des)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 10)
	des.add_child(v)
	Ajustes.poner(v, true)
	if not es_tactil:
		var c := Label.new()
		c.text = "WASD mover · Ratón cámara · E acción · F coche · T radio\nC sigilo o cubrirse · Q o clic golpear · X caminar o trotar · Mayús correr · Espacio saltar\nEnter mapa y objetos · I objetos · R usar lo que tienes a mano · Esc pausa\nVolando: W y S potencia · A y D girar · Espacio subir · C bajar"
		c.modulate = Color(1, 1, 1, .65)
		v.add_child(c)
	var i: Interior = minimapa.nivel.dentro if is_instance_valid(minimapa.nivel) and minimapa.nivel.dentro is Interior else null
	var fuera := func() -> void:
		alternar_pausa()
		if is_instance_valid(i) and not Juego.bloqueado and not i.nivel.jugador.cae:
			i.salir()
	for q in [["Seguir", alternar_pausa]] + ([["Salir a la calle", fuera]] if i else []) + [["Salir al título", func() -> void:
		alternar_pausa()
		Juego.ir("titulo")]]:
		var b := Button.new()
		b.text = q[0]
		b.custom_minimum_size.y = 48
		b.pressed.connect(q[1])
		arriba.add_child(b)
		if q[0] == "Seguir":
			b.grab_focus.call_deferred()


var _coche_ahi: Coche


func _process(dt: float) -> void:
	if _subir_en >= 0 and Engine.get_physics_frames() > _subir_en and not Input.is_action_pressed("subir"):
		_subir_en = -1
	if en_dialogo:
		lb_texto.visible_ratio = minf(1.0, lb_texto.visible_ratio + dt * 55.0 / maxf(lb_texto.text.length(), 1.0))
	var jugando := hud.visible and not en_dialogo and not en_menu and pausa == null
	if not es_tactil and not automatico:
		var m := Input.MOUSE_MODE_CAPTURED if jugando else Input.MOUSE_MODE_VISIBLE
		if Input.mouse_mode != m:
			Input.mouse_mode = m
	var ver := es_tactil and jugando
	if es_tactil and DisplayServer.get_name() != "headless":
		_ajustar_escala(dt, jugando)
	if tactil.visible and not ver:
		tactil.soltar_todo()
	tactil.visible = ver
	lb_accion.offset_top = -190.0 if es_tactil else -150.0
	t_aviso -= dt
	lb_aviso.modulate.a = clampf(t_aviso, 0.0, 1.0)
	if not hud.visible:
		return
	if not is_instance_valid(minimapa.nivel) or minimapa.nivel.jugador == null:      # entre un nivel y otro ya está liberado
		return
	var n: Nivel = minimapa.nivel
	var j := n.jugador
	var ciudad := n is Ciudad
	minimapa.visible = true
	var cab := {"dia": "DÍA %d" % Juego.dia, "noche": "NOCHE %d" % Juego.dia, "prision": "PRISIÓN", "venganza": "FUGITIVO", "granja": "LEJOS DE TODO"}
	var txt: String = cab.get(Juego.fase, "")
	var doble := Juego.fase in ["dia", "noche"]
	if doble:
		txt += " · " + Juego.reloj() + "    VIDAS " + "● ".repeat(Juego.vidas) + "○ ".repeat(3 - Juego.vidas) + "   %d €" % Juego.dinero
	estado.text = txt
	barra.visible = doble
	barra_txt.visible = ciudad
	barra_txt.text = ("Investigación policial · " if doble else "Barrio: ") + Ciudad.barrio(j.global_position)
	barra.value = Juego.total_pruebas() / 100.0
	if doble and Time.get_ticks_msec() - Juego.enfriado < 4000:
		barra_txt.text += "  ▼ baja"
	var q := j.objetivo_accion
	var delante: Npc = q.get_parent() as Npc if q and q.texto.begins_with("Hablar") else null
	Cerebro.atender(delante if delante and delante.mente and delante.mente.charla == q else null, j.velocity.length() < .3 and not Juego.bloqueado, dt)
	var hint := ""
	if q:
		hint = q.texto if es_tactil else "[E] " + q.texto
		if j.trabajo:
			hint = q.texto + ("  ·  mueve el joystick para dejarlo" if es_tactil else "  ·  muévete para dejarlo") if q.duracion >= 2.0 else ""
	if j.carga and hint == "":
		hint = "SIGILO: soltar el cuerpo" if es_tactil else "[C] Soltar el cuerpo"
	if Engine.get_process_frames() % 6 == 0:
		_coche_ahi = j.coche_cercano()
	elif not is_instance_valid(_coche_ahi):
		_coche_ahi = null
	var c: Coche = _coche_ahi if j.coche == null and j.carga == null else null
	tactil.con_coche = c != null or j.coche != null
	tactil.en_barco = (c if c else j.coche) is Barco
	if j.mira:
		_leer_lentes(j)
	tactil.en_aire = (c if c else j.coche) is Aeronave
	if j.coche is Aeronave and hint == "":
		hint = "Altura %d m   ·   %d km/h" % [maxi(0, roundi(j.coche.altura_libre())), roundi(absf(j.coche.rapidez) * 3.6)]
	if hint == "" and j.al_vacio() != Vector3.ZERO:
		hint = "SALTAR: tirarte al vacío" if es_tactil else "[Espacio] Tirarte al vacío"
	if not es_tactil and c and hint == "":
		hint = "[F] " + ("Subir a " + Aeronave.NOMBRES[c.tipo] if c is Aeronave else "Subir a bordo" if c is Barco else "Subir al coche" if not c.con_gente() else ("Robar el coche" if n.noche else "Requisar el coche"))
	lb_accion.text = hint if jugando else ""
	pr_accion.visible = j.progreso > 0.0
	pr_accion.value = j.progreso
	pr_aguante.visible = j.aguante < 0.99
	pr_aguante.value = j.aguante
	pr_salud.visible = j.salud < .99 or j.rival() != null
	pr_salud.value = j.salud
	var al := n.alerta_maxima()
	vineta.material.set_shader_parameter("a", al * .85)
	_golpe = move_toward(_golpe, 0.0, dt * 2.5)
	vineta.material.set_shader_parameter("golpe", _golpe)
	Sonido.tension(al if not Juego.bloqueado else 0.0)
	var o := n.posicion_objetivo()
	marca.visible = o != Vector3.INF and jugando
	if marca.visible:
		var cam := j.camara
		var p := o + Vector3.UP * 2.6
		var lim := raiz.size
		var s := cam.unproject_position(p)
		if cam.is_position_behind(p):
			s = Vector2(lim.x - s.x, lim.y - 230)
		marca.text = "▼\n%d m" % int(j.global_position.distance_to(o))
		marca.position = s.clamp(Vector2(60, 150), lim - Vector2(280 if es_tactil else 60, 230)) - marca.size / 2

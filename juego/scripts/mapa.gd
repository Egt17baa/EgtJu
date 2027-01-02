# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Mapa extends Control
## Mapa grande: se arrastra, se amplía con dos dedos, rueda o botones, busca sitios y marca el destino con su ruta.

const MIN := .42
const MAX := 9.0
const AVENIDAS := ["Calle del Pinar", "Calle Sombra", "Calle de la Torre", "Calle Ceniza", "Gran Vía", "Calle del Archivo", "Calle Mayor", "Calle del Faro", "Calle Almacén", "Paseo del Muelle"]
const CALLES := ["Ronda Norte", "Calle del Carbón", "Calle Obreros", "Calle del Lago", "Calle de la Paz", "Avenida del Puente", "Calle Comisaría", "Calle Hilanderas", "Calle Colina", "Ronda Sur"]
const CLASES := {
	"cafeteria": ["Cafetería", Color(.82, .45, .1)], "bar": ["Bar", Color(.78, .2, .3)], "ropa": ["Tienda de ropa", Color(.5, .3, .75)], "ferreteria": ["Ferretería", Color(.35, .42, .5)],
	"super": ["Supermercado", Color(.13, .55, .3)], "nautica": ["Náutica", Color(.1, .45, .7)], "policia": ["Policía", Color(.1, .34, .7)], "casa": ["Tu casa", Color(.1, .5, .55)],
	"avion": ["Transporte", Color(.25, .35, .65)], "arbol": ["Naturaleza", Color(.18, .5, .22)], "playa": ["Playa", Color(.85, .6, .1)], "obra": ["Obra", Color(.75, .45, .1)],
	"mirador": ["Mirador", Color(.35, .5, .25)], "objetivo": ["Tu misión", Color(.9, .6, .05)], "punto": ["Punto marcado", Color(.82, .15, .15)],
}
const CLARO := {"mar": Color(.66, .85, .95), "tierra": Color(.95, .95, .93), "calle": Color(1, 1, 1), "orla": Color(.83, .85, .87), "manzana": Color(.9, .905, .91), "casa": Color(.79, .81, .84), "parque": Color(.75, .89, .74), "arena": Color(.97, .92, .76),
	"pista": Color(.7, .73, .78), "hormigon": Color(.86, .87, .9), "via": Color(1, .87, .5), "senda": Color(.68, .55, .38), "texto": Color(.2, .24, .3), "halo": Color(1, 1, 1, .9), "ruta": Color(.1, .45, .95)}
const OSCURO := {"mar": Color(.07, .15, .24), "tierra": Color(.14, .17, .21), "calle": Color(.3, .34, .4), "orla": Color(.1, .12, .15), "manzana": Color(.17, .2, .25), "casa": Color(.25, .29, .35), "parque": Color(.12, .26, .2), "arena": Color(.34, .31, .22),
	"pista": Color(.33, .36, .42), "hormigon": Color(.22, .25, .3), "via": Color(.52, .42, .2), "senda": Color(.42, .36, .27), "texto": Color(.86, .89, .93), "halo": Color(.05, .07, .1, .9), "ruta": Color(.35, .65, 1)}

static var _relieve: ImageTexture

var nivel: Nivel
var ciudad: Ciudad
var centro := Vector2.ZERO
var esc := 2.0
var tinta := CLARO
var sitios: Array[Dictionary] = []       ## nombre, clase, p
var elegido := {}
var filtro := ""
var buscador := LineEdit.new()
var lista := VBoxContainer.new()
var ficha := PanelContainer.new()
var ficha_caja := VBoxContainer.new()
var panel_lista := PanelContainer.new()
var limites := Rect2(-800, -448, 1800, 954)
var _dedos := {}
var _raton := false
var _movido := 0.0
var _meta_esc := 0.0
var _ancla := Vector2.ZERO
var _vuelo: Tween


static func crear(n: Nivel) -> Mapa:
	var m := Mapa.new()
	m.nivel = n
	m.ciudad = n as Ciudad
	m.clip_contents = true
	m.mouse_filter = Control.MOUSE_FILTER_STOP
	m.tinta = OSCURO if n.noche else CLARO
	m.centro = Vector2(n.jugador.global_position.x, n.jugador.global_position.z)
	m.esc = 2.4
	if m.ciudad:
		m._sitios()
		m._relieve_valle()
	else:
		m.limites = Rect2(Vector2(n.rejilla.region.position) * n.CELDA, Vector2(n.rejilla.region.size) * n.CELDA)
		m.esc = 5.0
	m._controles()
	return m


func _sitio(nombre: String, clase: String, p: Vector3, mas := "") -> void:
	sitios.append({"nombre": nombre, "clase": clase, "p": p, "mas": mas, "barrio": Ciudad.barrio(p)})


func _sitios() -> void:
	_sitio("Comisaría", "policia", ciudad.frente_comisaria(), "Tu trabajo de día.")
	_sitio("Tu casa", "casa", ciudad.frente_casa(), "Aquí acaba la noche.")
	_sitio("Aeropuerto de Almudena", "avion", Aeropuerto.TERMINAL + Vector3(0, 0, -16), "Vuelos regulares.")
	_sitio("Aeroclub", "avion", Aeropuerto.HANGARES[0] + Vector3(-6, 0, 14), "Avionetas. La instructora las vende.")
	_sitio("Helipuerto", "avion", Aeropuerto.HELIPUERTOS[1] + Vector3(-9, 0, 0), "Helicópteros.")
	_sitio("Puerto Gris", "nautica", Ciudad.centro(Ciudad.PUERTO) + Vector3(-22, 0, 0), "Muelle de carga.")
	_sitio("Pantalán de Nueva Almudena", "nautica", Vector3(256, 0, 57), "Aquí te esperan tus barcos.")
	_sitio("Puerto deportivo", "nautica", Vector3(593, 0, 146), "En Puerto Claro.")
	_sitio("Playa de Puerto Claro", "playa", Vector3(778, 0, 0), "Se puede nadar.")
	_sitio("Parque Central", "arbol", Ciudad.centro(Vector2i(4, 3)) + Vector3(28, 0, 28))
	_sitio("El Pinar", "arbol", Ciudad.centro(Ciudad.BOSQUE) + Vector3(22, 0, 0))
	_sitio("La obra", "obra", Ciudad.centro(Ciudad.OBRA) + Vector3(22, 0, 0))
	_sitio("Parque de la Ribera", "arbol", Vector3(-300, 0, 84))
	_sitio("El Salto", "mirador", Vector3(-600, 0, -46), "La cascada del valle.")
	_sitio("La Laguna", "arbol", Vector3(-372, 0, 178))
	_sitio("Granja de los Olmos", "casa", Vector3(-590, 0, 168))
	for d: Dictionary in ciudad.puertas:
		var abierto: bool = not ciudad.noche or d.clase == "bar" or hash(d.q) % 4 == 0
		_sitio(d.nombre, d.clase, d.tienda, "Abierto ahora." if abierto else "Cerrado hasta mañana.")


static func _relieve_valle() -> void:
	if _relieve:
		return
	Campo.cargar()
	var w := Campo._nx
	var h := Campo._nz
	var im := Image.create_empty(w / 2, h / 2, false,      # a la mitad: cuatro veces menos espera al abrir el mapa
			 Image.FORMAT_RGBA8)
	for j in range(0, h / 2 * 2, 2):
		for i in range(0, w / 2 * 2, 2):
			var k := j * w + i
			var a := Campo.alturas[k]
			var luz := .5 + clampf((Campo.alturas[j * w + maxi(i - 1, 0)] - Campo.alturas[j * w + mini(i + 1, w - 1)] + Campo.alturas[maxi(j - 1, 0) * w + i] - Campo.alturas[mini(j + 1, h - 1) * w + i]) * .11, -.3, .3)
			var c := Color(.8, .9, .76).lerp(Color(.64, .82, .6), clampf(Campo.verde[k], 0.0, 1.0)).lerp(Color(.86, .84, .78), clampf((a - 14.0) / 22.0, 0.0, .8))
			if a < Campo.AGUA:
				im.set_pixel(i / 2, j / 2, Color(0, 0, 0, 0))
			else:
				im.set_pixel(i / 2, j / 2, Color(c.r * (.5 + luz), c.g * (.5 + luz), c.b * (.5 + luz)))
	_relieve = ImageTexture.create_from_image(im)


# --- botones, buscador y ficha ---

func _caja(c: Color, r := 10, m := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.set_content_margin_all(m)
	s.shadow_color = Color(0, 0, 0, .3)
	s.shadow_size = 5
	return s


func _boton(t: String, que: Callable, alto := 48.0) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(alto, alto)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func() -> void:
		Sonido.tocar("clic", -8.0)
		que.call())
	return b


func _controles() -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	v.offset_left = -72
	v.offset_right = -18
	v.offset_top = -236
	v.offset_bottom = -52
	for q: Array in [["◎", func() -> void: ir_a(Vector2(nivel.jugador.global_position.x, nivel.jugador.global_position.z), maxf(esc, 2.4))], ["+", func() -> void: _zoom(1.6, size / 2, true)], ["−", func() -> void: _zoom(1 / 1.6, size / 2, true)]]:
		var b := _boton(q[0], q[1], 54.0)
		b.add_theme_font_size_override("font_size", 27)
		v.add_child(b)
	add_child(v)
	if ciudad == null:
		return
	panel_lista.position = Vector2(16, 16)
	panel_lista.custom_minimum_size = Vector2(318, 0)
	panel_lista.add_theme_stylebox_override("panel", _caja(Color(.05, .06, .08, .94)))
	add_child(panel_lista)
	var p := VBoxContainer.new()
	p.add_theme_constant_override("separation", 8)
	panel_lista.add_child(p)
	buscador.placeholder_text = "Buscar un sitio"
	buscador.custom_minimum_size.y = 44
	buscador.clear_button_enabled = true
	buscador.text_changed.connect(func(_t: String) -> void: _listar())
	p.add_child(buscador)
	var g := HFlowContainer.new()
	for q: Array in [["", "Todo"], ["comida", "Comer"], ["tienda", "Tiendas"], ["viaje", "Viajar"], ["campo", "Aire libre"]]:
		var b := _boton(q[1], func() -> void:
			filtro = q[0]
			for h: Button in g.get_children():
				h.set_pressed_no_signal(h.text == q[1])
			_listar(), 38.0)
		b.add_theme_font_size_override("font_size", 15)
		b.add_theme_stylebox_override("normal", _caja(Color(.15, .17, .21), 16, 7))
		b.toggle_mode = true
		b.button_pressed = q[0] == ""
		g.add_child(b)
	p.add_child(g)
	var s := ScrollContainer.new()
	s.custom_minimum_size.y = 250
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.add_child(lista)
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_child(s)
	ficha.visible = false
	ficha.add_theme_stylebox_override("panel", _caja(Color(.05, .06, .08, .95), 12, 14))
	ficha.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	ficha.offset_left = -120
	ficha.offset_right = 330
	ficha.offset_bottom = -18
	ficha.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ficha.add_child(ficha_caja)
	add_child(ficha)
	_listar()


const GRUPOS := {"comida": ["cafeteria", "bar", "super"], "tienda": ["ropa", "ferreteria", "super", "nautica"], "viaje": ["avion", "nautica"], "campo": ["arbol", "playa", "mirador"]}


static func _llano(t: String) -> String:
	t = t.to_lower()
	for q: Array in [["á", "a"], ["é", "e"], ["í", "i"], ["ó", "o"], ["ú", "u"]]:
		t = t.replace(q[0], q[1])
	return t


## Los sitios que casan con la búsqueda, del más cercano al más lejano.
func _encontrados() -> Array[Dictionary]:
	var t := _llano(buscador.text.strip_edges())
	var yo := nivel.jugador.global_position
	var r: Array[Dictionary] = []
	for s in sitios:
		if filtro != "" and s.clase not in GRUPOS[filtro]:
			continue
		if t == "" or t in _llano("%s %s %s" % [s.nombre, CLASES[s.clase][0], s.barrio]):
			r.append(s)
	r.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.p.distance_squared_to(yo) < b.p.distance_squared_to(yo))
	return r


func _listar() -> void:
	for h in lista.get_children():
		h.queue_free()
	var hay := _encontrados()
	if nivel.posicion_objetivo() != Vector3.INF and buscador.text == "" and filtro == "":
		hay.push_front(_mision())
	for s in hay.slice(0, 24):
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.icon = Objetos.icono("m_" + s.clase)
		b.add_theme_constant_override("icon_max_width", 22)
		b.add_theme_color_override("icon_normal_color", (CLASES[s.clase][1] as Color).lightened(.35))
		b.add_theme_font_size_override("font_size", 16)
		b.add_theme_stylebox_override("normal", _caja(Color(1, 1, 1, .05), 6, 8))
		b.text = "%s · %s" % [s.nombre, _lejos(s.p)]
		b.custom_minimum_size.y = 42
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.pressed.connect(func() -> void:
			elegir_sitio(s)
			ir_a(Vector2(s.p.x, s.p.z), maxf(esc, 2.6)))
		lista.add_child(b)
	if hay.is_empty():
		var l := Label.new()
		l.text = "Nada con ese nombre."
		lista.add_child(l)


func _mision() -> Dictionary:
	var p := nivel.posicion_objetivo()
	return {"nombre": "Objetivo", "clase": "objetivo", "p": p, "mas": nivel.objetivo_texto, "barrio": Ciudad.barrio(p)}


func _lejos(p: Vector3) -> String:
	return _metros(Vector2(p.x - nivel.jugador.global_position.x, p.z - nivel.jugador.global_position.z).length())


static func _metros(d: float) -> String:
	return "%d m" % (roundi(d / 10.0) * 10) if d < 1000.0 else ("%.1f km" % (d / 1000.0)).replace(".", ",")


func elegir_sitio(s: Dictionary) -> void:
	elegido = s
	for h in ficha_caja.get_children():
		ficha_caja.remove_child(h)
		h.queue_free()
	ficha.visible = not s.is_empty()
	queue_redraw()
	if s.is_empty():
		return
	for q: Array in [[s.nombre, 22, 1.0], ["%s · %s · a %s" % [CLASES[s.clase][0], s.barrio, _lejos(s.p)], 15, .7], [s.get("mas", ""), 16, .9]]:
		if q[0] == "":
			continue
		var l := Label.new()
		l.text = q[0]
		l.add_theme_font_size_override("font_size", q[1])
		l.modulate.a = q[2]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ficha_caja.add_child(l)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var ruta := ciudad.ruta
	if ruta.activa() and ruta.destino.distance_to(s.p) < 1.0:
		var l := Label.new()
		l.text = "Ruta: %s" % _metros(ruta.metros())
		l.add_theme_color_override("font_color", OSCURO.ruta)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		h.add_child(_boton("Quitar la ruta", func() -> void:
			ruta.quitar()
			elegir_sitio(s)))
	else:
		h.add_child(_boton("Cómo llegar", func() -> void:
			ruta.marcar(s.p, s.nombre)
			elegir_sitio(s)
			encajar_ruta()))
	h.add_child(_boton("Cerrar", func() -> void: elegir_sitio({})))
	ficha_caja.add_child(h)


# --- mover y ampliar ---

func a_pantalla(p: Vector2) -> Vector2:
	return (p - centro) * esc + size / 2


func a_mundo(p: Vector2) -> Vector2:
	return (p - size / 2) / esc + centro


func _sujetar() -> void:
	centro = centro.clamp(limites.position, limites.end)
	queue_redraw()


func _poner_esc(e: float, ancla: Vector2) -> void:
	var w := a_mundo(ancla)
	esc = clampf(e, MIN, MAX)
	centro = w - (ancla - size / 2) / esc
	_sujetar()


func _zoom(f: float, ancla: Vector2, suave := false) -> void:
	if _vuelo:
		_vuelo.kill()
	if not suave:
		_poner_esc(esc * f, ancla)
		return
	_meta_esc = clampf((_meta_esc if _vuelo and _vuelo.is_running() else esc) * f, MIN, MAX)
	_vuelo = create_tween()
	_vuelo.tween_method(func(e: float) -> void: _poner_esc(e, ancla), esc, _meta_esc, .18)


func ir_a(p: Vector2, e: float) -> void:
	if _vuelo:
		_vuelo.kill()
	_vuelo = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_vuelo.tween_property(self, "centro", p.clamp(limites.position, limites.end), .35)
	_vuelo.tween_method(func(x: float) -> void:
		esc = x
		queue_redraw(), esc, clampf(e, MIN, MAX), .35)


func encajar_ruta() -> void:
	var r := Rect2(ciudad.ruta.puntos[0], Vector2.ZERO)
	for p in ciudad.ruta.puntos:
		r = r.expand(p)
	# el buscador tapa la izquierda y la ficha, abajo
	var e := minf((size.x - 440.0) / maxf(r.size.x, 40.0), (size.y - 260.0) / maxf(r.size.y, 40.0)) * .9
	e = clampf(e, MIN, 4.0)
	ir_a(r.get_center() + Vector2(-165.0, 70.0) / e, e)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom(1.25, e.position)
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom(.8, e.position)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_raton = true
				_movido = 0.0
				_soltar_foco()
			elif _raton:
				_raton = false
				if _movido < 8.0:
					_toque(e.position)
	elif e is InputEventMouseMotion and _raton and e.device != InputEvent.DEVICE_ID_EMULATION:
		_movido += e.relative.length()
		_arrastrar(e.relative)
	elif e is InputEventMagnifyGesture:
		_zoom(e.factor, e.position)
	elif e is InputEventPanGesture:
		_arrastrar(-e.delta * 12.0)
	elif e is InputEventScreenTouch:
		if e.pressed:
			if _dedos.is_empty():
				_movido = 0.0
			_dedos[e.index] = e.position
			_soltar_foco()
		elif _dedos.has(e.index):
			_dedos.erase(e.index)
			if _dedos.is_empty() and _movido < 14.0 and not e.canceled:
				_toque(e.position)
	elif e is InputEventScreenDrag and _dedos.has(e.index):
		var antes: Vector2 = _dedos[e.index]
		_dedos[e.index] = e.position
		_movido += antes.distance_to(e.position)
		if _dedos.size() == 1:
			_arrastrar(e.position - antes)
		elif _dedos.size() == 2:
			_movido += 20.0
			var otro: Vector2
			for k: int in _dedos:
				if k != e.index:
					otro = _dedos[k]
			_arrastrar((e.position - antes) / 2)
			_poner_esc(esc * e.position.distance_to(otro) / maxf(antes.distance_to(otro), 1.0), (e.position + otro) / 2)


func _soltar_foco() -> void:
	if buscador.has_focus():
		buscador.release_focus()


func _arrastrar(d: Vector2) -> void:
	if _vuelo:
		_vuelo.kill()
	centro -= d / esc
	_sujetar()


func _visibles(s: Dictionary) -> bool:
	return esc > 2.2 or s.clase not in ["cafeteria", "bar", "ropa", "ferreteria", "super"]


func _toque(p: Vector2) -> void:
	if ciudad == null:
		return
	var mejor := {}
	var dist := 24.0
	var todos := sitios.duplicate()
	if nivel.posicion_objetivo() != Vector3.INF:
		todos.append(_mision())
	for s: Dictionary in todos:
		var d := a_pantalla(Vector2(s.p.x, s.p.z)).distance_to(p)
		if d < dist and _visibles(s):
			dist = d
			mejor = s
	if mejor.is_empty():
		var w := a_mundo(p)
		if not limites.has_point(w):
			return
		var q := Vector3(w.x, 0, w.y)
		mejor = {"nombre": "Punto marcado", "clase": "punto", "p": q, "mas": "", "barrio": Ciudad.barrio(q)}
	Sonido.tocar("clic", -8.0)
	elegir_sitio(mejor)


func _process(_dt: float) -> void:
	# moverse con las teclas, la palanca del mando o las flechas
	if buscador.has_focus():
		return
	var v := Input.get_vector("izquierda", "derecha", "adelante", "atras")
	if v.length() > .1:
		_arrastrar(-v * 11.0)


# --- dibujo ---

func _rect(r: Rect2, c: Color) -> void:
	var q := Rect2(a_pantalla(r.position), r.size * esc)
	if q.intersects(Rect2(Vector2.ZERO, size)):
		draw_rect(q, c)


func _trazo(l: Array, c: Color, ancho: float, minimo := 1.0) -> void:
	var v := PackedVector2Array()
	for q: Array in l:
		v.append(a_pantalla(Vector2(q[0], q[1])))
	draw_polyline(v, c, maxf(ancho * esc, minimo), true)


func _texto(p: Vector2, t: String, tam: int, c := Color.TRANSPARENT, centrado := true) -> void:
	var f := get_theme_default_font()
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var q := p - Vector2(w / 2 if centrado else 0.0, -tam * .36)
	if q.x > size.x or q.x + w < 0 or q.y < 0 or q.y > size.y + tam:
		return
	draw_string_outline(f, q, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 6, tinta.halo)
	draw_string(f, q, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, tinta.texto if c.a == 0.0 else c)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), tinta.mar if ciudad else tinta.tierra)
	if ciudad:
		_dibujar_ciudad()
	else:
		for r in nivel.bloques:
			_rect(r, tinta.casa)
	_gente()
	if ciudad:
		_dibujar_sitios()
	var ob := nivel.posicion_objetivo()
	if ob != Vector3.INF:
		_chincheta(a_pantalla(Vector2(ob.x, ob.z)), "objetivo", 17.0)
	for h: Node3D in get_tree().get_nodes_in_group("historias"):      # quien te busca o te necesita
		var p := a_pantalla(Vector2(h.global_position.x, h.global_position.z))
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -10), p + Vector2(10, 0), p + Vector2(0, 10), p + Vector2(-10, 0)]), Color(.55, .3, .9))
	_jugador()
	_escala()


func _dibujar_ciudad() -> void:
	_rect(Rect2(-258, -258, 516, 516), tinta.calle)
	_rect(Rect2(464, -148, 302, 296), tinta.calle)
	_rect(Rect2(766, -148, 24, 296), tinta.arena)
	_rect(Rect2(-256, 258, 514, 246), tinta.parque)
	var q := Rect2(a_pantalla(Vector2(-801, -345)), Vector2(Campo._nx, Campo._nz) * 2.0 * esc)
	draw_texture_rect(_relieve, q, false, Color(.34, .42, .44) if nivel.noche else Color.WHITE)
	_trazo(Campo.d.rio, tinta.mar, 11.0)
	_trazo(Campo.d.alto, tinta.mar, 8.0)
	for s: Array in [Campo.d.senda, Campo.d.subida] + (Campo.d.paseos as Array):
		_trazo(s, tinta.senda, 1.6, 1.2)
	_trazo(Campo.d.carretera, tinta.orla, 8.5)
	_trazo(Campo.d.carretera, tinta.via, 7.0)
	# puente y pantalanes
	_rect(Rect2(256, 19.7, 210, 16.6), tinta.orla)
	_rect(Rect2(256, 21, 210, 14), tinta.via)
	for p: Array in Costa.PANTALANES:
		var fin: Vector3 = p[0] + p[1] * p[2]
		draw_line(a_pantalla(Vector2(p[0].x, p[0].z)), a_pantalla(Vector2(fin.x, fin.z)), tinta.senda, maxf(2.6 * esc, 1.5))
	# aeropuerto
	_rect(Rect2(-180, 322, 436, 82), tinta.hormigon)
	_rect(Rect2(100, 284, 156, 40), tinta.hormigon)
	_rect(Rect2(-244, Aeropuerto.RODAJE_Z - 8, 490, 16), tinta.pista)
	for x in [-223.0, 49.0, 223.0]:
		_rect(Rect2(x - 8, Aeropuerto.RODAJE_Z, 16, 40), tinta.pista)
	_rect(Rect2(Aeropuerto.PISTA_A, Aeropuerto.PISTA_Z - 14, 476, 28), tinta.pista)
	draw_dashed_line(a_pantalla(Vector2(-220, Aeropuerto.PISTA_Z)), a_pantalla(Vector2(226, Aeropuerto.PISTA_Z)), Color(1, 1, 1, .8), maxf(.8 * esc, 1.0), maxf(9 * esc, 3.0))
	_rect(Rect2(-60, 258, 130, 40), tinta.hormigon)
	_rect(Rect2(21, 256, 14, 42), tinta.calle)
	_rect(Rect2(-44, 300, 88, 17), tinta.casa)
	for h: Vector3 in Aeropuerto.HELIPUERTOS:
		draw_circle(a_pantalla(Vector2(h.x, h.z)), 7.0 * esc, tinta.pista)
	# manzanas y edificios
	var marco := Rect2(Vector2.ZERO, size)
	for b in Ciudad.todas():
		var c := Ciudad.centro(b)
		var verde: bool = b in Ciudad.PARQUE or b == Ciudad.BOSQUE
		_rect(Rect2(c.x - 22, c.z - 22, 44, 44), tinta.parque if verde else tinta.manzana)
	for r in nivel.bloques:
		var z := Rect2(a_pantalla(r.position), r.size * esc)
		if z.intersects(marco):
			draw_rect(z, tinta.casa)
	if esc > 1.5:
		var tam := 13 if esc < 4.0 else 16
		var paso := maxi(1, roundi(5.0 / esc))
		for k in 10:
			var w := -252.0 + k * Ciudad.PASO
			for m in range(0, 9, paso):
				var t := -224.0 + m * Ciudad.PASO + 7.0
				_calle(Vector2(t, w), CALLES[k], tam, 0.0)
				_calle(Vector2(w, t), AVENIDAS[k], tam, -PI / 2)
	# ruta
	if ciudad.ruta.puntos.size() > 1:
		var v := PackedVector2Array()
		for p in ciudad.ruta.puntos:
			v.append(a_pantalla(p))
		draw_polyline(v, Color(1, 1, 1, .9), 11.0, true)
		draw_polyline(v, tinta.ruta, 7.0, true)
		for p in v:
			draw_circle(p, 3.5, tinta.ruta)
	# barrios y ciudades
	if esc < 1.0:
		for t: Array in [["NUEVA ALMUDENA", Vector2(0, -20)], ["PUERTO CLARO", Vector2(615, -20)], ["VALLE DEL SALTO", Vector2(-520, 20)], ["AEROPUERTO", Vector2(0, 385)]]:
			_texto(a_pantalla(t[1]), t[0], 18)
	else:
		for i in 3:
			for j in 3:
				_texto(a_pantalla(Vector2((i * 3 - 3) * 56.0, (j * 3 - 3) * 56.0 + 12.0)), (Ciudad.BARRIOS[j][i] as String).to_upper(), 17)
		for t: Array in [["EL FARO", Vector2(530, -60)], ["PASEO DEL MAR", Vector2(715, 30)], ["LA MARINA", Vector2(600, 100)]]:
			_texto(a_pantalla(t[1]), t[0], 17)


func _calle(p: Vector2, t: String, tam: int, giro: float) -> void:
	var q := a_pantalla(p)
	if not Rect2(Vector2.ZERO, size).grow(60).has_point(q):
		return
	var f := get_theme_default_font()
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	if w > 50.0 * esc:
		return
	draw_set_transform(q, giro)
	draw_string(f, Vector2(-w / 2, tam * .36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(tinta.texto, .7))
	draw_set_transform(Vector2.ZERO)


func _gente() -> void:
	for a: Node3D in get_tree().get_nodes_in_group("aeronaves"):
		if a.is_in_group("mio"):
			_chincheta(a_pantalla(Vector2(a.global_position.x, a.global_position.z)), "avion", 12.0)
	if esc < 1.2:
		return
	for n: Npc in get_tree().get_nodes_in_group("vigilantes"):
		draw_circle(a_pantalla(Vector2(n.global_position.x, n.global_position.z)), 5.0, Color(1, .25, .2) if n.persigue else Color(.15, .45, .95))
	for c: Node3D in get_tree().get_nodes_in_group("camaras"):
		draw_rect(Rect2(a_pantalla(Vector2(c.global_position.x, c.global_position.z)) - Vector2(4, 4), Vector2(8, 8)), Color(.95, .45, .15))


## Círculo de color con el dibujo de lo que es.
func _chincheta(p: Vector2, clase: String, r: float) -> void:
	if not Rect2(Vector2.ZERO, size).grow(r * 2).has_point(p):
		return
	draw_circle(p + Vector2(0, 1.5), r + 1.5, Color(0, 0, 0, .25), true, -1, true)
	draw_circle(p, r + 1.5, Color.WHITE, true, -1, true)
	draw_circle(p, r, CLASES[clase][1], true, -1, true)
	draw_texture_rect(Objetos.icono("m_" + clase), Rect2(p - Vector2(r, r) * .68, Vector2(r, r) * 1.36), false)


func _dibujar_sitios() -> void:
	var ocupado: Array[Rect2] = []
	var f := get_theme_default_font()
	for s in sitios:
		if not _visibles(s):
			continue
		var p := a_pantalla(Vector2(s.p.x, s.p.z))
		if not Rect2(Vector2.ZERO, size).grow(20).has_point(p):
			continue
		_chincheta(p, s.clase, 11.0 if esc > 1.0 else 9.0)
		var grande: bool = s.clase not in ["cafeteria", "bar", "ropa", "ferreteria", "super"]
		if esc < (.7 if grande else 4.2):
			continue
		var w := f.get_string_size(s.nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var caja := Rect2(p + Vector2(15, -9), Vector2(w, 18))
		if ocupado.any(func(o: Rect2) -> bool: return o.intersects(caja)):
			continue
		ocupado.append(caja)
		_texto(p + Vector2(16, 0), s.nombre, 14, (CLASES[s.clase][1] as Color).lightened(.45) if nivel.noche else (CLASES[s.clase][1] as Color).darkened(.25), false)
	if not elegido.is_empty():
		var p := a_pantalla(Vector2(elegido.p.x, elegido.p.z))
		draw_colored_polygon(PackedVector2Array([p, p + Vector2(-9, -20), p + Vector2(9, -20)]), Color.WHITE)
		_chincheta(p + Vector2(0, -32), elegido.clase, 17.0)
	elif ciudad.ruta.activa():
		_chincheta(a_pantalla(Vector2(ciudad.ruta.destino.x, ciudad.ruta.destino.z)), "punto", 15.0)


func _jugador() -> void:
	var j := nivel.jugador
	var p := a_pantalla(Vector2(j.global_position.x, j.global_position.z))
	var g := -j.guinada
	draw_circle(p, 22.0, Color(.15, .45, 1, .2), true, -1, true)
	for q: Array in [[13.0, Color.WHITE], [10.0, Color(.12, .42, .98)]]:
		var r: float = q[0]
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r * 1.25).rotated(g), p + Vector2(r * .85, r).rotated(g), p + Vector2(0, r * .55).rotated(g), p + Vector2(-r * .85, r).rotated(g)]), q[1])


func _escala() -> void:
	var m := 1000.0
	for x: float in [1000.0, 500.0, 200.0, 100.0, 50.0, 20.0, 10.0]:
		m = x
		if x * esc < 150.0:
			break
	var b := size - Vector2(92, 20)
	var a := b - Vector2(m * esc, 0)
	draw_line(a, b, tinta.texto, 2.0)
	for p: Vector2 in [a, b]:
		draw_line(p, p - Vector2(0, 7), tinta.texto, 2.0)
	_texto((a + b) / 2 - Vector2(0, 12), "%d m" % int(m), 13)

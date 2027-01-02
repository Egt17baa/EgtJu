# SPDX-License-Identifier: AGPL-3.0-or-later
extends Control
## Menú principal: a la izquierda qué hacer, a la derecha el detalle de lo elegido.

const AMBAR := Color(1, .76, .25)
const FASES := {"dia": "Día %d", "noche": "Noche %d", "traicion": "La traición", "error": "El error", "prision": "Prisión", "venganza": "Fugitivo", "fin_malo": "Final", "granja": "La granja"}
const AYUDA := {
	"Tu doble vida": ["De día eres policía: servicios sencillos, y borrar las pistas que dejaste anoche.", "De noche cazas a un objetivo concreto. Síguelo, atácalo por la espalda y haz desaparecer el cuerpo.",
		"Tienes tres vidas, las mismas para el día y la noche. Si te atrapan, pierdes una.", "Todo lo que descuides llena la barra roja de la investigación. Hay dos finales: al escapar de prisión decides tú."],
	"Controles": [],
	"De día": ["Habla con la gente: recuerdan cómo los tratas. Si un barrio se fía de ti, te darán soplos y hasta sus grabaciones.", "Los soplos quitan vigilancia al objetivo esa noche.", "Al borrar una pista, que no te vea ningún compañero: el cono del suelo es lo que ven.", "Marcos pregunta mucho. Contesta algo que pueda comprobar.", "Puedes requisar cualquier coche, aunque a la gente no le gusta."],
	"De noche": ["Lee la ficha: cada objetivo tiene su punto débil.", "Caminando no haces ruido. Agachado te ven desde menos lejos. Con lluvia o niebla, aún menos.", "Si alguien te ve, huirá y llamará a la policía. Aún puedes hacer que cuelgue.", "Cambia de sitio para los cuerpos: la policía aprende y te esperará donde repitas.", "Un toque empieza cada trabajo; moverte lo interrumpe. Cavar se puede retomar.", "Si robas un coche con alguien dentro, ese alguien llamará."],
}
const CREDITOS := [
	["Doble Turno", "Software libre con licencia AGPL-3.0. Hecho con Godot y Blender."],
	["Microsoft Rocketbox", "Personajes y movimientos adaptados. Copyright (c) 2020 Microsoft, licencia MIT."],
	["Overcast y Godot-Experiments", "Charcos, salpicaduras y gotas en la cámara. Copyright (c) 2026 Alan Fischer y (c) 2026 PelvisBass, licencia MIT."],
	["Licencia MIT", "Se permite usar, copiar, modificar, publicar, distribuir, sublicenciar y vender copias, siempre que se incluya este aviso. El software se entrega «tal cual», sin garantía de ningún tipo. Texto íntegro en creditos.txt."],
	["Poly Haven", "Texturas, cielos, árboles, ventanas y mobiliario escaneados. Dominio público (CC0)."],
	["ElevenLabs", "Voces sintéticas y sonidos del tiempo. Ningún personaje imita a una persona real."],
]

signal hecho(que: String)

var lista := VBoxContainer.new()
var panel := PanelContainer.new()
var caja := VBoxContainer.new()
var abierto := ""
var _primero: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(.01, .012, .02, .94))
	g.gradient.set_color(1, Color(.01, .012, .02, 0))
	var velo := TextureRect.new()
	velo.texture = g
	velo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(velo)
	velo.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	velo.anchor_right = .62
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	add_child(col)
	col.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	col.offset_left = 72
	col.offset_right = 480
	col.offset_top = 44
	col.offset_bottom = -28
	for p: Array in [["DOBLE", Color(.96, .95, .92)], ["TURNO", AMBAR]]:
		var l := Label.new()
		l.text = p[0]
		var f := FontVariation.new()
		f.base_font = get_theme_default_font()
		f.variation_embolden = 1.1
		f.spacing_glyph = 5
		l.add_theme_font_override("font", f)
		l.add_theme_font_size_override("font_size", 64)
		l.add_theme_constant_override("line_spacing", -20)
		l.custom_minimum_size.y = 66
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.modulate = p[1]
		col.add_child(l)
	var s := Label.new()
	s.text = "De día persigues criminales. De noche, eres uno."
	s.modulate = Color(1, 1, 1, .8)
	col.add_child(s)
	var hueco := Control.new()
	hueco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(hueco)
	lista.add_theme_constant_override("separation", 9)
	col.add_child(lista)
	var pie := Label.new()
	pie.text = "\nFicción para adultos. Contiene violencia.   v%s" % ProjectSettings.get_setting("application/config/version", "")
	pie.add_theme_font_size_override("font_size", 13)
	pie.modulate = Color(1, 1, 1, .5)
	col.add_child(pie)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.anchor_left = .42
	panel.offset_left = 20
	panel.offset_right = -48
	panel.offset_top = 40
	panel.offset_bottom = -40
	panel.visible = false
	var des := ScrollContainer.new()
	des.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(des)
	caja.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caja.add_theme_constant_override("separation", 12)
	des.add_child(caja)
	_botones()


func _boton(t: String, al_pulsar: Callable, fuerte := false, alto := 54.0) -> Button:
	var b := Button.new()
	b.text = t
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = alto
	b.mouse_filter = Control.MOUSE_FILTER_PASS      # dentro de un panel, arrastrar encima lo desplaza
	b.add_theme_font_size_override("font_size", 23 if fuerte else 20)
	if fuerte:
		for e: Array in [["normal", AMBAR], ["hover", AMBAR.lightened(.25)], ["pressed", AMBAR.darkened(.2)]]:
			var q := StyleBoxFlat.new()
			q.bg_color = e[1]
			q.set_corner_radius_all(6)
			q.set_content_margin_all(14)
			b.add_theme_stylebox_override(e[0], q)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(c, Color(.08, .06, .02))
	b.pressed.connect(func() -> void:
		Sonido.tocar("clic")
		al_pulsar.call())
	return b


func _botones() -> void:
	for h in lista.get_children():
		h.queue_free()
	var d := Juego.resumen()
	if d.is_empty():
		_primero = _boton("Empezar a jugar", func() -> void: hecho.emit("nueva"), true, 66)
		lista.add_child(_primero)
	else:
		_primero = _boton("Continuar  ·  " + _donde(d), func() -> void: hecho.emit("continuar"), true, 66)
		lista.add_child(_primero)
		var l := Label.new()
		l.text = "%d %s  ·  investigación al %d %%  ·  %d €" % [d.vidas, "vida" if d.vidas == 1 else "vidas", d.pruebas, d.dinero]
		l.add_theme_font_size_override("font_size", 16)
		l.modulate = Color(1, 1, 1, .75)
		lista.add_child(l)
		lista.add_child(_boton("Nueva partida", func() -> void: abrir("Nueva partida")))
	if Cerebro.hay_motor() and not Cerebro.lista():
		lista.add_child(_boton("Vecinos con IA  ·  " + ("descargando…" if Cerebro.descargando != "" else "no ha cargado" if Cerebro.fallo else "activar"), func() -> void: abrir("Vecinos con IA")))
	lista.add_child(_boton("Un día en Gran Vía", func() -> void: abrir("Un día en Gran Vía")))
	lista.add_child(_boton("Cómo se juega", func() -> void: abrir("Cómo se juega")))
	for fila: Array in [["Finales", "Ajustes"], ["Créditos", "Salir"]]:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 9)
		for t: String in fila:
			var b := _boton(t, abrir.bind(t) if t != "Salir" else hecho.emit.bind("salir"), false, 48)
			b.add_theme_font_size_override("font_size", 17)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.alignment = HORIZONTAL_ALIGNMENT_CENTER
			h.add_child(b)
		lista.add_child(h)
	_primero.grab_focus.call_deferred()


func _donde(d: Dictionary) -> String:
	var t: String = FASES.get(d.fase, "")
	return t % d.dia if "%d" in t else t


func cerrar() -> void:
	abierto = ""
	panel.visible = false
	_primero.grab_focus()


func abrir(que: String, pestana := "Tu doble vida") -> void:
	abierto = que
	panel.visible = true
	for h in caja.get_children():
		caja.remove_child(h)
		h.queue_free()
	var cab := HBoxContainer.new()
	var l := Label.new()
	l.text = que
	l.add_theme_font_size_override("font_size", 30)
	l.modulate = AMBAR
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cab.add_child(l)
	var x := _boton("Cerrar", cerrar, false, 48)
	cab.add_child(x)
	caja.add_child(cab)
	match que:
		"Nueva partida":
			_parrafo("Se borrará la partida guardada. No se puede deshacer.")
			caja.add_child(_boton("Borrar y empezar de cero", func() -> void: hecho.emit("nueva")))
			var v := _boton("Volver", cerrar, true)
			caja.add_child(v)
			v.grab_focus.call_deferred()
			return
		"Un día en Gran Vía":
			_parrafo("Un día y una noche en un solo barrio, sueltos: un caso con varias salidas, vecinos que se acuerdan de ti y lo que tu decisión cambia doce horas después. Tu partida guardada no se toca.")
			_parrafo("Dura alrededor de un cuarto de hora, más lo que te entretengas.")
			caja.add_child(_boton("Jugar", func() -> void: hecho.emit("granvia"), true))
		"Así queda Gran Vía":
			for t: String in Juego.balance:
				_parrafo("· " + t)
			Juego.balance = []
			caja.add_child(_boton("Jugarlo otra vez y decidir otra cosa", func() -> void: hecho.emit("granvia")))
		"Finales":
			_parrafo("Tarde o temprano te atrapan y acabas en prisión. Al escapar eliges uno de los dos caminos. Aquí puedes jugar cualquiera cuando quieras: tu partida guardada no cambia.")
			for q: Array in [["malo", "Final malo · La lista infinita", "Vuelves a la ciudad a vengarte de los cuatro policías que te detuvieron."], ["bueno", "Final bueno · Tierra", "Te alejas de todo y empiezas de cero en una granja."]]:
				_titulillo(q[1] + ("   (visto)" if Juego.final_visto(q[0]) else ""))
				_parrafo(q[2])
				caja.add_child(_boton("Jugar este final", func() -> void: hecho.emit("final_" + q[0])))
		"Ajustes":
			Ajustes.poner(caja)
		"Vecinos con IA":
			_parrafo(Ajustes.que_ia() + " Mejor con wifi.")
			Ajustes._ia(caja)
		"Créditos":
			for c: Array in CREDITOS:
				_titulillo(c[0])
				_parrafo(c[1])
		"Cómo se juega":
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 8)
			for k: String in AYUDA:
				var b := _boton(k, func() -> void: abrir(que, k), k == pestana, 50)
				b.add_theme_font_size_override("font_size", 17)
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b.alignment = HORIZONTAL_ALIGNMENT_CENTER
				h.add_child(b)
			caja.add_child(h)
			if pestana == "Controles":
				caja.add_child(preload("res://scripts/esquema.gd").new())
			for k in AYUDA[pestana].size():
				var f := HBoxContainer.new()
				f.add_theme_constant_override("separation", 16)
				var n := Label.new()
				n.text = str(k + 1)
				n.add_theme_font_size_override("font_size", 30)
				n.modulate = AMBAR
				n.custom_minimum_size.x = 26
				f.add_child(n)
				var p := Label.new()
				p.text = AYUDA[pestana][k]
				p.add_theme_font_size_override("font_size", 19)
				p.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				f.add_child(p)
				caja.add_child(f)
	await get_tree().process_frame
	if is_instance_valid(x) and x.is_inside_tree():
		x.grab_focus()


func _titulillo(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 19)
	caja.add_child(l)


func _parrafo(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.modulate = Color(1, 1, 1, .75)
	l.add_theme_font_size_override("font_size", 17)
	caja.add_child(l)


func _unhandled_input(e: InputEvent) -> void:
	if abierto and e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cerrar()


func _notification(que: int) -> void:
	if que == NOTIFICATION_WM_GO_BACK_REQUEST and abierto:
		cerrar()

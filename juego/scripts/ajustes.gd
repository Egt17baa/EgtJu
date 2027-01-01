# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Ajustes
## Controles de ajustes, los mismos en el menú principal y en la pausa. Se guardan al tocarlos.

const CALIDADES := ["Bajos", "Medios", "Altos", "Ultra"]


static func poner(v: VBoxContainer, en_partida := false) -> void:
	_grupo(v, "Gráficos", "Las sombras y los reflejos cambian al empezar el próximo nivel." if en_partida else "Ultra es para móviles de gama alta y ordenadores con tarjeta gráfica.", CALIDADES, Clima.calidad(), func(q: int) -> void:
		Juego.guardar_ajuste("calidad", q)
		UI.poner_calidad(q))
	if UI.es_tactil:
		_grupo(v, "Fotogramas por segundo", "120 se ve más suave y gasta más batería.", ["60", "120"], 1 if int(Juego.ajuste("fps", 60)) > 60 else 0, func(k: int) -> void:
			Juego.guardar_ajuste("fps", [60, 120][k])
			Engine.max_fps = [60, 120][k])
	_deslizador(v, "Sensibilidad de la cámara", .3, 2.5, Juego.sensibilidad, func(x: float) -> void:
		Juego.sensibilidad = x
		Juego.guardar_ajuste("sensibilidad", x))
	_deslizador(v, "Volumen", 0.0, 1.0, float(Juego.ajuste("volumen", 1.0)), func(x: float) -> void:
		poner_volumen(x)
		Juego.guardar_ajuste("volumen", x))
	var vz := CheckButton.new()
	vz.text = "Voces (los subtítulos salen siempre)"
	vz.button_pressed = Sonido.voces_activas
	vz.custom_minimum_size.y = 48
	vz.toggled.connect(func(si: bool) -> void:
		Sonido.voces_activas = si
		Juego.guardar_ajuste("voces", si)
		if not si:
			Sonido.callar())
	v.add_child(vz)


static func poner_volumen(x: float) -> void:
	AudioServer.set_bus_mute(0, x < .01)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(x, .01)))


static func _rotulo(v: VBoxContainer, t: String, nota := "") -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 19)
	v.add_child(l)
	if nota:
		var n := Label.new()
		n.text = nota
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		n.add_theme_font_size_override("font_size", 15)
		n.modulate = Color(1, 1, 1, .6)
		v.add_child(n)


static func _grupo(v: VBoxContainer, t: String, nota: String, ops: Array, cual: int, al_tocar: Callable) -> void:
	_rotulo(v, t, nota)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var g := ButtonGroup.new()
	for k in ops.size():
		var b := Button.new()
		b.text = ops[k]
		b.toggle_mode = true
		b.button_group = g
		b.button_pressed = k == cual
		b.custom_minimum_size.y = 48
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			Sonido.tocar("clic")
			al_tocar.call(k))
		h.add_child(b)
	v.add_child(h)


static func _deslizador(v: VBoxContainer, t: String, a: float, b: float, x: float, al_mover: Callable) -> void:
	_rotulo(v, t)
	var d := HSlider.new()
	d.min_value = a
	d.max_value = b
	d.step = .05
	d.value = x
	d.custom_minimum_size.y = 36
	d.value_changed.connect(al_mover)
	v.add_child(d)

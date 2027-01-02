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
			UI.poner_fps([60, 120][k]))
	_deslizador(v, "Sensibilidad de la cámara", .3, 2.5, Juego.sensibilidad, func(x: float) -> void:
		Juego.sensibilidad = x
		Juego.guardar_ajuste("sensibilidad", x))
	_deslizador(v, "Radio del coche", 0.0, 1.0, float(Juego.ajuste("radio", .7)), func(x: float) -> void:
		Juego.guardar_ajuste("radio", x))
	_deslizador(v, "Volumen", 0.0, 1.0, float(Juego.ajuste("volumen", 1.0)), func(x: float) -> void:
		poner_volumen(x)
		Juego.guardar_ajuste("volumen", x))
	var vz := CheckButton.new()
	vz.text = "Voces (los subtítulos salen siempre)"
	vz.button_pressed = Sonido.voces_activas
	vz.custom_minimum_size.y = 48
	vz.mouse_filter = Control.MOUSE_FILTER_PASS
	vz.toggled.connect(func(si: bool) -> void:
		Sonido.voces_activas = si
		Juego.guardar_ajuste("voces", si)
		if not si:
			Sonido.callar())
	v.add_child(vz)
	if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		var vi := CheckButton.new()
		vi.text = "Leer en voz alta lo que improvisa la IA"
		vi.button_pressed = Juego.ajuste("voz_ia", true)
		vi.custom_minimum_size.y = 48
		vi.mouse_filter = Control.MOUSE_FILTER_PASS
		vi.toggled.connect(func(si: bool) -> void:
			Juego.guardar_ajuste("voz_ia", si)
			if not si:
				Sonido.callar())
		v.add_child(vi)
	if Cerebro.hay_motor():
		_ia(v)


## La IA de conversación: se descarga, se cambia o se borra desde aquí.
static func _ia(v: VBoxContainer) -> void:
	_rotulo(v, "Vecinos con inteligencia artificial", "Hablan con la IA: les escribes lo que quieras, o tocas una de las preguntas que propone, y contestan sin frases fijas. Funciona dentro del aparato, sin conexión. El modelo se descarga una sola vez; esa descarga es lo único que sale a internet.")
	var caja := VBoxContainer.new()
	v.add_child(caja)
	_ia_botones(caja)


static func _ia_botones(caja: VBoxContainer, mensaje := "") -> void:
	for h in caja.get_children():
		h.queue_free()
	var estado := Label.new()
	estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	estado.add_theme_font_size_override("font_size", 16)
	estado.text = mensaje
	caja.add_child(estado)
	var ram := Memoria.total()
	var nota := Label.new()
	nota.text = "Memoria: %.1f GB libres de %.1f GB." % [Memoria.libre() / 1e9, ram / 1e9] if ram > 0 else "Memoria: este aparato no dice cuánta queda."
	nota.add_theme_font_size_override("font_size", 15)
	nota.modulate = Color(1, 1, 1, .6)
	caja.add_child(nota)
	var al_bajar := func(hecho: int, total: int, que: String) -> void:
		estado.text = "%s… %d %% (%.2f de %.2f GB)" % [que, hecho * 100 / total, hecho / 1e9, total / 1e9]
	Cerebro.progreso.connect(al_bajar)
	estado.tree_exiting.connect(func() -> void: Cerebro.progreso.disconnect(al_bajar))
	if Cerebro.descargando != "":
		if mensaje == "":
			estado.text = "Descargando… sigue aunque cierres este menú."
		_boton(caja, "Pausar la descarga", func() -> void: Cerebro.pausar())
		_ia_espera(caja)
		return
	var usa := Cerebro.relevo()
	if mensaje == "":
		if Cerebro.lista():
			estado.text = "Activa: %s.%s" % [Cerebro.MODELOS[usa].nombre, "" if usa == Cerebro.elegido() else " La otra no funciona en este aparato."]
		elif Cerebro.fallo or Cerebro.elegido() != "":
			estado.text = "La IA descargada no ha podido cargar en este aparato."
		else:
			estado.text = que_ia()
	if Cerebro.fallo or Cerebro.MODELOS.keys().any(func(k: String) -> bool: return Cerebro.tiene(k) and Cerebro.descartada(k)):
		_boton(caja, "Volver a intentarlo", func() -> void:
			Cerebro.perdonar()
			_ia_botones(caja, "Se volverá a cargar la próxima vez que hables con alguien."))
	for k: String in Cerebro.MODELOS:
		var m: Dictionary = Cerebro.MODELOS[k]
		if Cerebro.tiene(k):
			if usa != k:
				_boton(caja, "Usar " + m.nombre, func() -> void:
					Cerebro.perdonar()
					Juego.guardar_ajuste("ia", k)
					_ia_botones(caja))
			_boton(caja, "Borrar %s (libera %.1f GB)" % [m.nombre, m.bytes / 1e9], func() -> void:
				Cerebro.borrar(k)
				_ia_botones(caja))
		else:
			_boton(caja, "Descargar %s, %.1f GB" % [m.nombre, m.bytes / 1e9], func() -> void:
				Cerebro.descargar(k)
				_ia_botones(caja))
	if Cerebro.elegido() != "" or Cerebro.relevo() != "":
		_boton(caja, "Desactivar", func() -> void:
			Juego.guardar_ajuste("ia", "")
			Cerebro.perdonar()
			Cerebro.descansar()
			_ia_botones(caja))


## Qué se va a descargar en este aparato y qué pasa si no va.
static func que_ia() -> String:
	if Cerebro.adecuada() == "ligera":
		return "Qwen3 1.7B, de Alibaba (licencia Apache 2.0, 1,1 GB): la que mejor va en este aparato."
	return "Gemma 4 E2B, de Google (licencia Apache 2.0, 2,6 GB). Si no funcionara en este aparato, se descargaría sola Qwen3, de Alibaba (Apache 2.0, 1,1 GB)."


## Rehace los botones cuando la descarga se pausa o termina, la haya empezado este panel u otro.
static func _ia_espera(caja: VBoxContainer) -> void:
	while Cerebro.descargando != "" and is_instance_valid(caja):
		await Cerebro.get_tree().process_frame
	if is_instance_valid(caja):
		_ia_botones(caja, Cerebro.ultimo if Cerebro.ultimo != "" else "Lista. Habla con cualquiera por la calle: te contesta la IA.")


static func _boton(c: Container, t: String, al_tocar: Callable) -> void:
	var b := Button.new()
	b.text = t
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size.y = 46
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.pressed.connect(func() -> void: al_tocar.call_deferred())
	c.add_child(b)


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
		b.mouse_filter = Control.MOUSE_FILTER_PASS      # arrastrar el dedo encima desplaza el panel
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

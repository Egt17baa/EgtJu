# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## Comprueba las conversaciones, los choques entre cuerpos, los pasos de cebra, el tráfico y el menú.
## Uso: godot --headless --fixed-fps 60 --path juego pruebas/vecinos.tscn

var mal := 0
var m: Node
var elige := {}


func _comprobar(que: String, ok: bool, nota: Variant = "") -> void:
	print("  ", "ok   " if ok else "FALLO", " ", que, " ", nota)
	mal += 0 if ok else 1


func _f(n: int) -> void:
	for k in n:
		await get_tree().physics_frame


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Juego.persistir = false
	UI.automatico = true
	UI.responder = func(t: String, ops: Array) -> int:
		for k in ops.size():
			if ops[k] == elige.get(t, ""):
				return k
		return ops.size() - 1
	m = load("res://main.tscn").instantiate()
	add_child(m)
	await _f(20)
	await _menu()
	Juego.nueva()
	Juego.servicio_forzado = "patrulla"
	Clima.forzado = "despejado"
	Juego.ir("dia")
	await _f(60)
	var n: Ciudad = m.nivel
	var j := n.jugador
	Vecinos.en_pruebas = true

	print("— Conversaciones")
	var v: Npc = n.peatones[0]
	var aqui := Ciudad.barrio(v.global_position)
	elige = {"Hablar": "¿Ha visto algo raro estos días?"}
	await Vecinos.hablar(v)
	_comprobar("hablar da confianza", Juego.confianza.get(aqui, 0) == 1, Juego.confianza)
	_comprobar("y un soplo", Juego.soplos.size() == 1, Juego.soplos)
	elige = {"Hablar": "¿Qué piensa del Justiciero?", "¿Qué le dices?": "A veces la ley llega tarde."}
	var w: Npc = n.peatones.filter(func(x: Npc) -> bool: return x.figura.mujer and x.voz == 0)[0]
	var antes: int = Juego.pruebas.get("testigos", 0)
	await Vecinos.hablar(w)
	_comprobar("defender al asesino levanta sospechas", Juego.pruebas.get("testigos", 0) > antes, Juego.pruebas)
	Juego.pistas = ["testigos"]
	Juego.ultimo_barrio = Ciudad.barrio(w.global_position)
	Juego.confianza[Juego.ultimo_barrio] = 3
	w.mente.recuerdo.clear()
	elige = {"Hablar": "¿Grabó algo la otra noche?"}
	await Vecinos.hablar(w)
	_comprobar("si se fían, te dan la grabación", Juego.pistas.is_empty(), Juego.pistas)
	Juego.habitos = {"puerto": 2, "obra": 1}
	_comprobar("la policía ve la costumbre", Juego.costumbre() == "puerto")

	if Cerebro.hay_motor():
		await _ia_rota(n)

	print("— Cuerpos y muebles")
	v.mente.olvidar()
	v.mente.recuerdo.clear()
	j.global_position = v.global_position + Vector3(.1, 0, 0)
	await _f(6)
	_comprobar("nadie se queda dentro de nadie", j.global_position.distance_to(v.global_position) > .5, j.global_position.distance_to(v.global_position))
	v.mente.olvidar()
	v.mente.empujado(j)
	_comprobar("recuerda el empujón", v.mente.recuerdo.get("empujado", false) and v.mente.que == "mirar", v.mente.que)
	var c0: int = Juego.confianza.get(Ciudad.barrio(v.global_position), 0)
	await Vecinos.hablar(v)
	_comprobar("y te lo echa en cara", Juego.confianza.get(Ciudad.barrio(v.global_position), 0) < c0)
	var formas: Array = n.mobiliario.get_children()
	_comprobar("hay muebles sólidos", formas.size() > 100, formas.size())
	var topa := 0
	for k in 12:
		var q: Vector3 = formas[k * (formas.size() / 12)].global_position
		var y: float = n.suelo(q)
		# se le acerca por un lado despejado: detrás puede haber un edificio
		for d: Vector3 in [Vector3(0, 0, 1.6), Vector3(0, 0, -1.6), Vector3(1.6, 0, 0), Vector3(-1.6, 0, 0)]:
			if n.libre(Vector3(q.x, y, q.z) + d):
				topa += int(j.test_move(Transform3D(Basis.IDENTITY, Vector3(q.x, maxf(y, n.suelo(q + d)) + .05, q.z) + d), -d))
				break
	_comprobar("el jugador choca con ellos", topa == 12, topa)

	print("— Cruces")
	j.global_position = Ciudad.centro(Vector2i(4, 3)) + Vector3(19, 0, 19)
	v.quieto = false
	v.ruta = n.acera(Vector2i(3, 3), 19.0)
	v.i_ruta = 0
	v.mente.olvidar()
	v.global_position = Ciudad.centro(Vector2i(3, 3)) + Vector3(19, 0, 19)
	for k in 200:
		v.mente.esquina()
		if v.mente.que == "esperar":
			break
	_comprobar("espera en el paso", v.mente.que == "esperar", v.mente.que)
	var en_rojo := 0
	var cruza := false
	var de := Ciudad.manzana(v.global_position)
	for k in 2400:
		await _f(1)
		if v.mente.que == "cruzar" and not cruza:
			cruza = true
			var fa := n.fase(v.mente._cruce, v.mente._eje_x)
			en_rojo += int(fa < 12.5)
		if cruza and v.mente.que != "cruzar":
			break
	_comprobar("cruza con los coches en rojo", cruza and en_rojo == 0)
	_comprobar("y llega a la otra manzana", Ciudad.manzana(v.global_position) != de, v.mente.que)
	var ini := {}
	var hecho := {}
	for o: Coche in n.trafico:
		ini[o] = o.global_position
		hecho[o] = 0.0
	for k in 1800:
		await _f(1)
		for o: Coche in ini:
			hecho[o] += minf(1.0, o.global_position.distance_to(ini[o]))
			ini[o] = o.global_position
	var parados := 0
	for o: Coche in hecho:
		parados += int(hecho[o] < 25.0)
		if hecho[o] < 25.0:
			print("    quieto: %.0f m, rojo=%s bloqueo=%.1f aturdido=%.1f rapidez=%.1f a %.0f m del jugador" % [hecho[o], o.en_rojo, o.bloqueo, o.aturdido, o.rapidez, o.global_position.distance_to(j.global_position)])
	_comprobar("el tráfico no se queda atascado", parados <= n.trafico.size() / 5, "%d de %d casi quietos en 30 s" % [parados, n.trafico.size()])
	# dos coches morro con morro que se creen en un semáforo: no se contagian el rojo para siempre
	var libres := n.trafico.filter(func(o: Coche) -> bool: return o.deambula and not o.en_rojo and o.aturdido <= 0.0 and o.parada != Vector3.INF and o.global_position.distance_to(o.parada) > 24.0)
	if libres.size() > 1:
		var a: Coche = libres[0]
		var b: Coche = libres[1]
		b.global_transform = a.global_transform.translated(-a.global_basis.z * 7.0).rotated_local(Vector3.UP, PI)
		b.ruta.assign([a.global_position + a.global_basis.z * 60.0])
		b.parada = Vector3.INF
		var largo := 0.0
		for o: Coche in [a, b]:
			o.rapidez = 0.0
			o.en_rojo = true
			o.velocity = Vector3.ZERO
			o.reset_physics_interpolation()
		for k in 900:
			await _f(1)
			largo = maxf(largo, maxf(a.bloqueo, b.bloqueo))
		_comprobar("morro con morro acaban rodeándose", largo > 6.0 or a.global_position.distance_to(b.global_position) > 9.0, "espera %.1f s, a %.0f m, rojo %s/%s" % [largo, a.global_position.distance_to(b.global_position), a.en_rojo, b.en_rojo])
	print("RESULTADO vecinos ", "OK" if mal == 0 else "FALLO")
	get_tree().quit(mal)


func _botones(v: Node) -> Array:
	return v.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return not b.is_queued_for_deletion()).map(func(b: Button) -> String: return b.text)


## Un modelo que está en el disco pero no carga: se sigue hablando, y Ajustes deja reintentar o borrar.
func _ia_rota(n: Ciudad) -> void:
	print("— IA que no carga")
	var ruta := "user://falso.gguf"
	var g := FileAccess.open(ruta, FileAccess.WRITE)
	g.store_string("esto no es un modelo")
	g.close()
	Cerebro.ruta_forzada = ProjectSettings.globalize_path(ruta)
	var v: Npc = n.peatones.filter(func(x: Npc) -> bool: return not x.mente.recuerdo.get("hablado") and Vecinos.disponible(x))[0]
	var aqui := Ciudad.barrio(v.global_position)
	var c0: int = Juego.confianza.get(aqui, 0)
	var k0 := Vecinos.cuenta
	var h0 := UI.historial.size()
	elige = {"Hablar": "¿Cómo va la vida por aquí?"}
	_comprobar("la IA se da por lista", Cerebro.lista())
	Engine.print_error_messages = false      # el motor se queja del archivo, que es lo que se busca
	await Vecinos.hablar(v)
	Engine.print_error_messages = true
	var dichos := UI.historial.slice(h0).filter(func(t: String) -> bool: return Vecinos.HOLA.any(func(f: Array) -> bool: return t.ends_with(f[1])))
	_comprobar("en la misma charla saluda con una frase escrita", dichos.size() == 1, dichos)
	_comprobar("cuenta una sola vez", Vecinos.cuenta == k0 + 1 and Juego.confianza.get(aqui, 0) == c0 + 1, [Vecinos.cuenta - k0, Juego.confianza.get(aqui, 0) - c0])
	_comprobar("la IA ya no se da por lista", not Cerebro.lista() and not Juego.bloqueado)
	h0 = UI.historial.size()
	await Vecinos.hablar(v)
	_comprobar("y no vuelve a intentarlo", UI.historial.slice(h0).all(func(t: String) -> bool: return not t.begins_with("La IA no ha podido")))
	# Ajustes, con un archivo en su sitio
	var puesto := Cerebro.tiene("completa")
	if not puesto:
		DirAccess.make_dir_recursive_absolute(Cerebro.CARPETA)
		DirAccess.copy_absolute(ruta, Cerebro.archivo("completa"))
	var caja := VBoxContainer.new()
	add_child(caja)
	Ajustes._ia_botones(caja)
	var b := _botones(caja)
	_comprobar("Ajustes ofrece reintentar, borrar o bajar la otra", "Volver a intentarlo" in b and b.any(func(t: String) -> bool: return t.begins_with("Borrar")) and not b.any(func(t: String) -> bool: return t.begins_with("Descargar Gemma")), b)
	_pulsar(caja, "Volver a intentarlo")
	await _f(3)
	_comprobar("reintentar la reactiva", Cerebro.lista() and "Volver a intentarlo" not in _botones(caja), _botones(caja))
	if not puesto:
		DirAccess.remove_absolute(Cerebro.archivo("completa"))
	Cerebro.ruta_forzada = ""
	DirAccess.remove_absolute(ruta)
	# un panel abierto con la descarga ya en marcha se rehace al pausarla
	Cerebro.descargando = "completa"
	Cerebro.ultimo = "Pausada. Seguirá donde se quedó."
	Ajustes._ia_botones(caja)
	_comprobar("descargando, se puede pausar", _botones(caja) == ["Pausar la descarga"], _botones(caja))
	Cerebro.descargando = ""
	await _f(3)
	_comprobar("al pausarse, vuelve el botón de descargar", "Pausar la descarga" not in _botones(caja) and _botones(caja).size() >= 1, _botones(caja))
	caja.queue_free()


func _pulsar(r: Node, t: String) -> bool:
	for b: Button in r.find_children("*", "Button", true, false):
		if b.text == t and b.is_visible_in_tree():
			b.pressed.emit()
			return true
	return false


func _menu() -> void:
	print("— Menú principal")
	UI.automatico = false
	Juego.ir("titulo")
	await _f(40)
	var p: Control = UI.portada
	_comprobar("sale el menú", p != null and p.is_visible_in_tree())
	_comprobar("el foco está en jugar", get_viewport().gui_get_focus_owner() == p._primero)
	for t in ["Ajustes", "Créditos", "Cómo se juega"]:
		_comprobar("abre «%s»" % t, _pulsar(p, t) and p.panel.visible and p.abierto == t)
		await _f(2)
	for t in ["Controles", "De día", "De noche", "Tu doble vida"]:
		_comprobar("pestaña «%s»" % t, _pulsar(p, t))
		await _f(2)
	var s: Rect2 = p.panel.get_global_rect()
	_comprobar("el panel cabe en pantalla", p.get_global_rect().encloses(s), s)
	var e := InputEventAction.new()
	e.action = "ui_cancel"
	e.pressed = true
	Input.parse_input_event(e)
	await _f(3)
	_comprobar("Escape cierra", p.abierto == "")
	p._primero.pressed.emit()
	await _f(40)
	_comprobar("y se puede empezar", not m.nivel is Ciudad or m.nivel.get_script().resource_path.ends_with("dia.gd"), m.nivel.get_script().resource_path)
	_comprobar("la portada se ha ido", not is_instance_valid(UI.portada))
	UI.automatico = true
	Juego.bloqueado = false

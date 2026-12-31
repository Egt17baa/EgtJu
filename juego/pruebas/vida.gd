# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## Comprueba los tres ritmos al andar, el clima y cómo reaccionan peatones y policías.
## Uso: godot --headless --fixed-fps 60 --path juego pruebas/vida.tscn

var mal := 0
var m: Node


func _comprobar(que: String, ok: bool, nota: Variant = "") -> void:
	print("  ", "ok   " if ok else "FALLO", " ", que, " ", nota)
	mal += 0 if ok else 1


func _f(n: int) -> void:
	for k in n:
		await get_tree().physics_frame


## Metros por segundo reales con la palanca a fondo.
func _velocidad(j: Jugador, y := -1.0) -> float:
	Juego.mover = Vector2(0, y)
	await _f(40)
	var a := j.global_position
	await _f(60)
	var v := j.global_position.distance_to(a)
	Juego.mover = Vector2.ZERO
	return v


func _vigilantes() -> Array:
	return get_tree().get_nodes_in_group("vigilantes")


## Un peatón solo, a la vista del jugador y sin nadie más cerca.
func _solo(n: Nivel, p: Vector3) -> Npc:
	var v: Npc = n.peatones[0]
	for o: Npc in n.peatones:
		if o != v:
			o.global_position += Vector3(0, 0, 400)
			o.set_physics_process(false)
	v.quieto = false
	v.ruta = [p] as Array[Vector3]
	v.i_ruta = 0
	v.global_position = p
	v.mente.olvidar()
	v.mente.caracter = "valiente"
	return v


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Juego.persistir = false
	UI.automatico = true
	UI.es_tactil = true
	m = load("res://main.tscn").instantiate()
	add_child(m)
	await _f(20)

	print("— Ritmos")
	Juego.ruta = "bueno"
	Juego.ir("granja")
	await _f(60)
	var j: Jugador = m.nivel.jugador
	var trote := await _velocidad(j)
	var r_trote := 2.4
	j.camina = true
	var paso := await _velocidad(j)
	j.camina = false
	Juego.correr_fijo = true
	Juego.mover = Vector2(0, -1)
	await _f(30)
	var r_corre := j.ruido
	var carrera := await _velocidad(j)
	Juego.correr_fijo = false
	var suave := await _velocidad(j, -.4)
	_comprobar("caminar < trotar < correr", paso < trote - 1.0 and trote < carrera - 1.5, "%.2f %.2f %.2f m/s" % [paso, trote, carrera])
	_comprobar("inclinar poco la palanca también camina", suave < 2.0 and suave > .5, "%.2f" % suave)
	_comprobar("corriendo se te oye más", r_corre > r_trote, r_corre)
	var b: Dictionary = UI.tactil.botones
	var x := get_viewport().get_final_transform() * UI.raiz.get_global_transform_with_canvas()
	for e: Array in [["ritmo", func() -> bool: return j.camina], ["correr", func() -> bool: return Juego.correr_fijo]]:
		Juego.mover = Vector2(0, -1)
		for abajo in [true, false]:
			var t := InputEventScreenTouch.new()
			t.index = 5
			t.position = x * b[e[0]][0]
			t.pressed = abajo
			Input.parse_input_event(t)
			await _f(4)
		_comprobar("botón táctil «%s»" % e[0], e[1].call())
	Juego.mover = Vector2.ZERO
	Juego.correr_fijo = false

	print("— Clima")
	Juego.nueva()
	Juego.dia = 3
	Clima.forzado = "tormenta"
	Juego.ir("noche")
	await _f(90)
	var n: Nivel = m.nivel
	j = n.jugador
	n.clima.fijo = true
	await _f(200)
	_comprobar("llueve y se moja el suelo", n.clima.lloviendo() and n.clima.mojado > .1, n.clima.mojado)
	_comprobar("con tormenta se ve y se oye peor", n.clima.vision() < 1.0 and n.clima.oido() < 1.0, "%.2f %.2f" % [n.clima.vision(), n.clima.oido()])
	var tapados := 0
	for p: Npc in n.peatones:
		tapados += int(p.figura.paraguas or p.mente.que == "refugio")
	_comprobar("peatones con paraguas", tapados > 0, tapados)
	n.clima.cambiar("despejado")
	n.clima.a = {"nubes": 0.0, "lluvia": 0.0, "niebla": 0.0, "viento": .15}
	await _f(20)

	print("— Testigos y policía")
	for v: Npc in _vigilantes():
		v.alcance = 0.0
	var pv: Vector3 = n.objetivo_npc.global_position
	var libre := Vector3.INF
	for k in 80:
		var c: Vector3 = n.acera(Vector2i(k % 9, k / 9))[k % 4]
		if c.distance_to(pv) > 60.0 and n.libre(c) and n.libre(c + Vector3(4, 0, 0)) and n.paso_directo(c, c + Vector3(4, 0, 0)):
			libre = c
			break
	j.global_position = libre + Vector3(4, 0, 0)
	Juego.pistas = []
	var t1 := _solo(n, libre)
	n.suceso("ataque", libre, 14.0)
	_comprobar("el testigo huye", t1.mente.que == "escapar", t1.mente.que)
	await _f(150)
	_comprobar("luego llama", t1.mente.que == "llamar" and t1.figura.telefono, t1.mente.que)
	_comprobar("aún no hay pista", "testigos" not in Juego.pistas)
	t1.mente.colgar.usado.emit()
	await _f(400)
	_comprobar("si cuelga, no hay pista", "testigos" not in Juego.pistas)
	t1.global_position = libre
	n.suceso("ataque", libre, 14.0)
	await _f(520)
	_comprobar("y ya no vuelve a llamar", "testigos" not in Juego.pistas)
	t1.mente.renovar()
	t1.global_position = libre
	n.suceso("ataque", libre, 14.0)
	await _f(520)
	_comprobar("si no lo evitas, denuncia", "testigos" in Juego.pistas)
	var van := 0
	for v: Npc in _vigilantes():
		van += int(v.investiga != Vector3.INF)
	_comprobar("acuden agentes", van > 0, van)
	t1.mente.olvidar()

	# quien te pierde de vista busca donde te vieron, no donde estás
	for v: Npc in _vigilantes():
		if v.policial and v != n.objetivo_npc:
			v.puntos_busca.clear()
			v.quieto = false
			v.global_position = libre
			n.visto_en = libre + Vector3(0, 0, 8)
			j.global_position = libre + Vector3(-90 if libre.x > 0 else 90, 0, 0)
			v.persigue = true
			v.sin_ver = n.segundos_despiste - .1
			await _f(20)
			_comprobar("te busca donde te vio", not v.persigue and v.investiga.distance_to(n.visto_en) < 1.0 and v.investiga.distance_to(j.global_position) > 40.0, v.investiga)
			break
	n.coche_objetivo = n.trafico[0]
	n.encerrado = true
	_comprobar("no puedes robarle el coche con él dentro", not n.puede_subir(n.trafico[0]) and n.puede_subir(n.trafico[1]))
	n.encerrado = false

	var g: Npc = null
	for v: Npc in _vigilantes():
		if v.policial and v != n.objetivo_npc:
			g = v
			break
	for v: Npc in _vigilantes():
		v.puntos_busca.clear()
		v.investiga = Vector3.INF
	Juego.pistas = []
	g.alcance = 12.0
	g.quieto = true
	g.global_position = libre
	g.rotation.y = -PI / 2
	j.global_position = libre + Vector3(-90, 0, 0) if libre.x > 0 else libre + Vector3(90, 0, 0)
	t1.global_position = libre + Vector3(4, 0, 0)
	t1.morir()
	await _f(60)
	_comprobar("un agente descubre el cuerpo", "cuerpo" in Juego.pistas)
	var buscan := 0
	for v: Npc in _vigilantes():
		buscan += int(not v.puntos_busca.is_empty() or v.investiga != Vector3.INF)
	_comprobar("y registran la zona", buscan > 0, buscan)
	n.disfrazado = true
	j.global_position = libre + Vector3(6, 0, 0)
	await _f(5)
	_comprobar("con uniforme no sospechan", not n.es_sospechoso(g))
	n.disfrazado = false
	_comprobar("sin él, sí", n.es_sospechoso(g))
	print("RESULTADO vida ", "OK" if mal == 0 else "FALLO")
	get_tree().quit(mal)

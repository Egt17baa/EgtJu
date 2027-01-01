# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## Comprueba lo nuevo de la 0.6: puente, agua, barcos, comercios, azoteas, campo, pelea y vida nocturna.
## Uso: mundo.tscn -- parte

var n: Ciudad
var fallos := 0


func _ready() -> void:
	_rodar.call_deferred()


func comprobar(bien: bool, que: String) -> void:
	print("%s %s" % ["bien " if bien else "FALLO", que])
	fallos += 0 if bien else 1


func esperar(seg: float) -> void:
	for k in int(seg * 60.0):
		await get_tree().physics_frame


func punto(t: String) -> Punto:
	for q: Punto in get_tree().get_nodes_in_group("puntos"):
		if q.texto.begins_with(t) and not q.is_queued_for_deletion() and q.disponible(n.jugador):
			return q
	return null


func andar(hacia: Vector3, seg: float, correr := true) -> void:
	var j := n.jugador
	for k in int(seg * 60.0):
		var d := hacia - j.global_position
		d.y = 0.0
		if d.length() < 1.5:
			break
		j.guinada = atan2(-d.x, -d.z)
		Juego.mover = Vector2(0, -1)
		Juego.correr_fijo = correr
		j.aguante = 1.0
		await get_tree().physics_frame
	Juego.mover = Vector2.ZERO


func _rodar() -> void:
	var parte: String = OS.get_cmdline_user_args()[0]
	UI.automatico = true
	Juego.persistir = false
	Vecinos.en_pruebas = true
	Juego.nueva()
	Juego.dia = 2
	Juego.dinero = 2000
	var de_noche := parte in ["nocturnas", "yate", "laguna"]
	Juego.servicio_forzado = {"rescate": "rescate", "bronca": "bronca", "senderista": "senderista"}.get(parte, "paseo")
	if de_noche:
		for i in Noche.EXPEDIENTES.size():
			if Noche.EXPEDIENTES[i][3] != {"yate": "yate", "laguna": "laguna"}.get(parte, "calle"):
				Juego.victimas.append(i)
	n = load("res://scripts/noche.gd" if de_noche else "res://scripts/dia.gd").new()
	add_child(n)
	await esperar(.5)
	await call("_" + parte)
	print("RESULTADO %s: %s" % [parte, "bien" if fallos == 0 else "%d fallos" % fallos])
	get_tree().quit(1 if fallos else 0)


func _puente() -> void:
	var j := n.jugador
	j.trasladar(Vector3(250, 0, 35))
	await andar(Vector3(470, 0, 35), 45.0)
	comprobar(j.global_position.x > 464.0, "cruza el puente a pie (x=%.0f)" % j.global_position.x)
	comprobar(absf(j.global_position.y) < .1, "acaba a pie de calle")
	j.trasladar(Vector3(361, 20, 35))
	await esperar(.2)
	comprobar(j.global_position.y > 10.0, "arriba del puente está alto (%.1f)" % j.global_position.y)
	var c := Coche.crear(n, Vector3(246, 0, 31), -PI / 2, 1)
	j.trasladar(c.global_position + Vector3(0, 0, 2.2))
	j._subir_cercano()
	comprobar(j.coche != null, "sube a un coche")
	var alto := 0.0
	for k in 60 * 26:
		var d := Vector3(480, 0, 31) - c.global_position
		Juego.mover = Vector2(clampf(-wrapf(atan2(-d.x, -d.z) - c.rotation.y, -PI, PI) * 2.0, -1, 1), -1)
		alto = maxf(alto, c.global_position.y)
		await get_tree().physics_frame
		if c.global_position.x > 468.0:
			break
	Juego.mover = Vector2.ZERO
	comprobar(c.global_position.x > 466.0 and alto > 9.0, "cruza en coche (x=%.0f, alto %.1f)" % [c.global_position.x, alto])


func _agua() -> void:
	var j := n.jugador
	j.trasladar(Vector3(785, 0, 0))
	await andar(Vector3(830, 0, 0), 30.0)
	comprobar(j.nada, "entra al mar desde la playa y nada (x=%.0f y=%.1f)" % [j.global_position.x, j.global_position.y])
	await andar(Vector3(783, 0, 0), 30.0)
	comprobar(not j.nada, "vuelve a la arena")
	j.trasladar(Vector3(256.4, 0, -50))
	await esperar(.2)
	var q := punto("Tirarse")
	comprobar(q != null, "hay escala para tirarse al agua")
	if q:
		q.usar()
		await esperar(.5)
		comprobar(j.nada, "está en el agua")
		q = punto("Subir por la escala")
		comprobar(q != null, "escala de subida")
		if q:
			q.usar()
			await esperar(.3)
			comprobar(not j.nada, "sube al muelle")


func _barcos() -> void:
	var j := n.jugador
	n.amarrar("lancha")
	n.amarrar("velero")
	n.amarrar("yate")
	for t: String in ["lancha", "velero", "yate"]:
		var b: Barco = null
		for x: Node in get_tree().get_nodes_in_group("mio"):
			if x is Barco and x.tipo == t:
				b = x
		j.trasladar(Vector3(b.global_position.x, .5, 57.0))
		await esperar(.2)
		comprobar(j.coche_cercano() != null, t + " al alcance desde el pantalán")
		j.coche_cercano()
		j.trasladar(Vector3(b.global_position.x, .5, 57.0 + signf(b.global_position.z - 57.0) * .8))
		j._subir_cercano()
		comprobar(j.coche == b, "sube a " + t)
		if j.coche == null:
			continue
		var x0 := b.global_position
		for k in 60 * 14:
			Juego.mover = Vector2(0, -1)
			await get_tree().physics_frame
		Juego.mover = Vector2.ZERO
		comprobar(b.global_position.distance_to(x0) > 25.0, "%s navega (%.0f m)" % [t, b.global_position.distance_to(x0)])
		b.rapidez = 0.0
		await esperar(.4)
		j.bajar()
		await esperar(.3)
		comprobar(j.coche == null, "salta al agua desde " + t)
		b.global_position = Vector3(0, 0, 3000 + b.largo * 9)
	# deshacerse de un cuerpo en alta mar
	var l := Barco.botar(n, "lancha", Vector3(361, 0, -120), 0.0)
	comprobar(l.mar_adentro(), "allí es mar adentro")


func _comercios() -> void:
	var j := n.jugador
	var vistas := {}
	for d in n.puertas:
		if vistas.has(d.clase):
			continue
		vistas[d.clase] = true
		j.trasladar(d.tienda + (d.tienda - d.q).normalized() * .9)
		await esperar(.6)
		var q := punto("Entrar en")
		if q == null:
			comprobar(false, "puerta de " + d.clase)
			continue
		q.usar()
		await esperar(.5)
		comprobar(n.dentro != null and j.global_position.y < -35.0, "dentro de " + d.clase)
		UI.responder = func(t: String, ops: Array) -> int: return 1 if "tienes" in t and ops.size() > 1 else 0
		var antes := Juego.dinero
		var v: Punto = null
		for p: Punto in get_tree().get_nodes_in_group("puntos"):
			if p.prioridad == 2 and p.get_parent() == n.dentro:
				v = p
		comprobar(v != null and v.disponible(j), "mostrador")
		if v:
			n.dentro._pagar(0)
			UI.responder = func(t: String, ops: Array) -> int: return 1 if "tienes" in t and ops.size() > 1 and Juego.dinero == antes else 0
			v.usar()
			await esperar(.3)
			comprobar(Juego.dinero < antes, "compra algo (%d €)" % (antes - Juego.dinero))
		await andar(n.dentro.global_position + Vector3(3, 0, -1), 2.0, false)
		comprobar(absf(j.global_position.x - n.dentro.global_position.x) < 6.2 and absf(j.global_position.y + 40.0) < .1, "no atraviesa paredes")
		punto("Salir a la calle").usar() if punto("Salir a la calle") else comprobar(false, "salida")
		await esperar(.5)
		comprobar(n.dentro == null and absf(j.global_position.y) < .2, "vuelve a la calle")
	comprobar(vistas.size() == 6, "hay seis clases de comercio (%d)" % vistas.size())
	comprobar("lancha" in Juego.barcos, "la náutica vende barcos")


func _azoteas() -> void:
	var j := n.jugador
	var vistos := {}
	for d in n.puertas:
		if vistos.has(d.tipo):
			continue
		vistos[d.tipo] = true
		j.trasladar(d.portal + (d.portal - d.q).normalized() * .9)
		await esperar(.6)
		for que: int in [0, 1]:
			UI.responder = func(_t: String, _o: Array) -> int: return que
			var q := punto("Llamar al ascensor")
			if q == null:
				comprobar(false, "portal de " + d.tipo)
				continue
			q.usar()
			await esperar(.6)
			comprobar(n.dentro != null and j.global_position.y > 10.0, "%s: %s a %.0f m" % [d.tipo, ["último piso", "azotea"][que], j.global_position.y])
			for k in 4:
				await andar(j.global_position + Vector3(30, 0, 0).rotated(Vector3.UP, k * PI / 2), 1.6)
			comprobar(absf(j.global_position.x - d.q.x) < 7.6 and absf(j.global_position.z - d.q.z) < 7.6, "no se cae")
			UI.responder = func(_t: String, _o: Array) -> int: return 0
			n.dentro._ascensor()
			await esperar(.6)
			comprobar(n.dentro == null and absf(j.global_position.y) < .2 and not d.forma.disabled, "baja a la calle")


func _campo() -> void:
	var j := n.jugador
	j.trasladar(Vector3(-262, 0, 88))
	for ruta: Array in [Campo.d.carretera, Campo.d.senda, Campo.d.subida]:
		var a: Array = ruta[2]
		if ruta != Campo.d.carretera:
			j.trasladar(Vector3(a[0], a[2], a[1]))
		for p: Array in ruta.slice(2, ruta.size() - 1, 3):
			await andar(Vector3(p[0], 0, p[1]), 12.0)
		var z: Array = ruta[ruta.size() - 2]
		await andar(Vector3(z[0], 0, z[1]), 6.0)
		comprobar(Vector2(j.global_position.x - z[0], j.global_position.z - z[1]).length() < 9.0, "recorre el camino hasta %.0f, %.0f (está en %.0f, %.0f, alto %.1f)" % [z[0], z[1], j.global_position.x, j.global_position.z, j.global_position.y])
		if ruta == Campo.d.carretera:
			comprobar(not j.nada, "cruza el puente de madera sin mojarse")
	comprobar(j.global_position.y > 20.0, "llega a lo alto del Salto")
	var r: Array = Campo.d.rio[20]
	j.trasladar(Vector3(r[0], -2, r[1]))
	await esperar(.3)
	comprobar(j.nada, "en el río se nada")
	var c := Coche.crear(n, Vector3(-262, 0, 87), PI / 2, 1)
	j.trasladar(c.global_position + Vector3(0, 0, 2.2))
	j._subir_cercano()
	var k := 2
	for f in 60 * 50:
		var p: Array = Campo.d.carretera[k]
		var d := Vector3(p[0], 0, p[1]) - c.global_position
		if Vector2(d.x, d.z).length() < 6.0:
			k += 1
			if k >= Campo.d.carretera.size() - 1:
				break
		Juego.mover = Vector2(clampf(-wrapf(atan2(-d.x, -d.z) - c.rotation.y, -PI, PI) * 2.0, -1, 1), -.7)
		await get_tree().physics_frame
	Juego.mover = Vector2.ZERO
	comprobar(c.global_position.x < -570.0, "en coche hasta la granja (x=%.0f, k=%d)" % [c.global_position.x, k])


func _pelea() -> void:
	var j := n.jugador
	j.trasladar(Ciudad.centro(Vector2i(4, 6)) + Vector3(0, 0, 20))
	for caso: Array in [["valiente", 2], ["miedoso", 0]]:
		var x := Npc.crear(n, "civil", j.global_position + Vector3(0, 0, -1.1), 72)
		x.mente = Mente.new(x, caso[1])
		x.quieto = true
		j.figura.rotation.y = 0.0
		j.salud = 1.0
		j._golpear()
		await esperar(.5)
		comprobar(x.vida < 1.0, "el golpe llega (%s)" % caso[0])
		if caso[0] == "valiente":
			comprobar(x.pelea, "el valiente planta cara")
			await esperar(7.0)
			comprobar(j.salud < 1.0, "devuelve los golpes (salud %.2f)" % j.salud)
			Input.action_press("agachar")
			await esperar(1.0)
			var s := j.salud
			comprobar(j.cubierto, "se cubre")
			await esperar(5.0)
			comprobar(s - j.salud < .12, "cubierto apenas le duele (%.2f)" % (s - j.salud))
			Input.action_release("agachar")
			x.set_meta("rival", true)
			for k in 20:
				if x.ko > 0.0:
					break
				await esperar(.5)
				j.salud = 1.0
				j.figura.rotation.y = atan2(j.global_position.x - x.global_position.x, j.global_position.z - x.global_position.z)
				j._golpear()
			comprobar(x.ko > 0.0, "acaba en el suelo")
			await esperar(28.0)
			comprobar(x.ko <= 0.0 and not x.muerto, "se levanta")
		else:
			await esperar(1.0)
			comprobar(x.mente.que in ["escapar", "llamar"], "el miedoso huye o llama (%s)" % x.mente.que)
		x.queue_free()
		await esperar(.2)
	var dinero := Juego.dinero
	j.cubierto = false
	j.encajar(2.0, j.global_position + Vector3.RIGHT)
	await esperar(1.0)
	comprobar(j.salud > .5 and Juego.dinero < dinero, "si te tumban, pierdes dinero y sigues")


func _nocturnas() -> void:
	var j := n.jugador
	await esperar(1.0)
	var q: Punto = null
	for p: Punto in get_tree().get_nodes_in_group("puntos"):
		if p.texto == "Apártate de ella":
			q = p
	comprobar(q != null, "hay un cliente violento")
	var cuantas := get_tree().get_nodes_in_group("puntos").filter(func(p: Punto) -> bool: return p.texto.begins_with("Hablar con ")).size()
	comprobar(cuantas == 4, "cuatro mujeres (%d)" % cuantas)
	if q:
		var t: Npc = q.get_parent()
		j.trasladar(t.global_position + Vector3(1.3, 0, 0))
		q.usar()
		await esperar(.5)
		comprobar(t.pelea, "el cliente se encara")
		for k in 30:
			if t.ko > 0.0:
				break
			j.salud = 1.0
			j.figura.rotation.y = atan2(j.global_position.x - t.global_position.x, j.global_position.z - t.global_position.z)
			j._golpear()
			await esperar(.5)
		comprobar(t.ko > 0.0, "lo tumba")
		await esperar(2.0)
		comprobar(UI.historial.any(func(h: String) -> bool: return "Nadie había hecho" in h), "ella da la coartada")
	UI.responder = func(t: String, ops: Array) -> int: return 1 if t == "Irina" and ops.size() > 1 else 0
	for p: Punto in get_tree().get_nodes_in_group("puntos"):
		if p.texto == "Hablar con Irina":
			var antes := UI.historial.size()
			p.usar()
			await esperar(1.5)
			comprobar(UI.historial.size() - antes >= 5, "conversación completa (%d)" % (UI.historial.size() - antes))


func _servicio(seg: float) -> void:
	for k in int(seg * 4.0):
		await esperar(.25)
		if Juego.dinero > 2000:
			break
	comprobar(Juego.dinero > 2000, "servicio terminado (+%d €)" % (Juego.dinero - 2000))
	if Juego.dinero <= 2000:
		print("objetivo: ", n.objetivo, " ", n.objetivo_texto, " jugador ", n.jugador.global_position, " ", UI.historial.slice(-4))


func _rescate() -> void:
	var j := n.jugador
	await esperar(1.0)
	var b: Barco = null
	for x: Barco in get_tree().get_nodes_in_group("barcos"):
		if x.policial:
			b = x
	j.trasladar(Vector3(290, .5, 57.8))
	j._subir_cercano()
	comprobar(j.coche == b, "sube a la lancha de la policía")
	while not n.objetivo_texto.begins_with("Llega hasta"):
		await get_tree().physics_frame
	for meta: Vector3 in [Vector3(360, 0, -58), Vector3(268, 0, 64)]:
		for k in 60 * 60:
			var o: Variant = n.objetivo
			var p: Vector3 = o.global_position if o is Node3D and meta.x > 300 else meta
			var d := p - b.global_position
			var l := Vector2(d.x, d.z).length()
			if l < 6.0:
				break
			Juego.mover = Vector2(clampf(-wrapf(atan2(-d.x, -d.z) - b.rotation.y, -PI, PI) * 2.0, -1, 1), -1.0 if l > 25.0 else -.15)
			await get_tree().physics_frame
		Juego.mover = Vector2.ZERO
		b.rapidez = 0.0
		await esperar(.6)
	await _servicio(5.0)


func _bronca() -> void:
	var j := n.jugador
	await esperar(1.0)
	var p: Vector3 = n.objetivo
	j.trasladar(p + Vector3(0, 0, .5))
	await esperar(.6)
	UI.responder = func(t: String, _o: Array) -> int: return 1 if t == "Se te encara" else 0
	punto("Entrar en el bar").usar()
	await esperar(1.5)
	var r := j.rival()
	comprobar(r != null, "el borracho planta cara")
	for k in 40:
		if r == null or not is_instance_valid(r) or r.ko > 0.0:
			break
		j.salud = 1.0
		j.trasladar(r.global_position + Vector3(0, 0, 1.0), -40.0)
		j.figura.rotation.y = 0.0
		j._golpear()
		await esperar(.5)
	await _servicio(4.0)


func _senderista() -> void:
	var j := n.jugador
	await esperar(1.0)
	var x: Npc = n.objetivo
	comprobar(x.global_position.y > 15.0, "el senderista está arriba (%.0f m)" % x.global_position.y)
	j.trasladar(x.global_position + Vector3(1, 0, 0))
	for q: Punto in get_tree().get_nodes_in_group("puntos"):
		if q.texto == "Vendarle el tobillo":
			q.usar()
	await esperar(.5)
	var s: Array = (Campo.d.subida as Array).duplicate()
	s.reverse()
	for p: Array in s.slice(3):
		await andar(Vector3(p[0], 0, p[1]), 4.0, false)
		for k in 200:
			if x.global_position.distance_to(j.global_position) < 5.0:
				break
			await get_tree().physics_frame
	await _servicio(20.0)


func _yate() -> void:
	var noche := n as Noche
	var j := n.jugador
	await esperar(.5)
	comprobar(noche.modo == "yate", "objetivo del yate")
	var q: Punto = null
	for p: Punto in get_tree().get_nodes_in_group("puntos"):
		if p.texto == "Subir a bordo":
			q = p
	j.trasladar(Vector3(q.global_position.x, -2, q.global_position.z))
	comprobar(j.nada, "llega nadando")
	q.usar()
	await esperar(.2)
	comprobar(absf(j.global_position.y - 1.0) < .1, "está en cubierta")
	for v: Npc in get_tree().get_nodes_in_group("vigilantes"):
		v.alcance = .1
	j.trasladar(noche.objetivo_npc.global_position + noche.objetivo_npc.global_basis.z * 1.1, 1.0)
	await esperar(.2)
	var a := punto("Atacar por la espalda")
	comprobar(a != null, "puede atacar")
	a.usar()
	await esperar(1.5)
	punto("Cargar el cuerpo").usar()
	await esperar(.4)
	comprobar(j.carga != null, "carga el cuerpo")
	var b := punto("Echarlo por la borda")
	comprobar(b != null, "punto de la borda")
	b.usar()
	await esperar(.4)
	comprobar(noche.resuelto and j.carga == null, "al fondo")


func _laguna() -> void:
	var noche := n as Noche
	var j := n.jugador
	await esperar(3.0)
	comprobar(noche.modo == "laguna" and Campo.zona(noche.objetivo_npc.global_position) == "La Laguna", "acampa en la laguna (%s)" % noche.objetivo_npc.global_position)
	comprobar(noche.objetivo_npc.global_position.y > .2, "pisa tierra firme")
	for v: Npc in get_tree().get_nodes_in_group("vigilantes"):
		v.alcance = .1
	j.trasladar(noche.objetivo_npc.global_position + noche.objetivo_npc.global_basis.z * 1.1)
	await esperar(.1)
	var a := punto("Atacar por la espalda")
	comprobar(a != null, "puede atacar")
	if a:
		a.usar()
		await esperar(1.5)
		comprobar(noche.muerto, "hecho")

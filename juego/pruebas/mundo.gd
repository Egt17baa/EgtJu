# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## Comprueba lo nuevo de la 0.6: puente, agua, barcos, comercios, azoteas, campo, pelea y vida nocturna.
## Uso: mundo.tscn -- parte

var n: Ciudad
var fallos := 0


func _ready() -> void:
	_rodar.call_deferred()


func comprobar(bien: bool, que: String) -> void:
	print("  %s %s" % ["bien " if bien else "FALLO", que])
	fallos += 0 if bien else 1


func esperar(seg: float) -> void:
	for k in int(seg * 60.0):
		await get_tree().physics_frame


func punto(t: String) -> Punto:
	for q: Punto in get_tree().get_nodes_in_group("puntos"):
		if q.texto.begins_with(t) and not q.is_queued_for_deletion() and q.disponible(n.jugador):
			return q
	return null


func andar(hacia: Vector3, seg: float, correr := true, fuerza := 1.0) -> void:
	var j := n.jugador
	for k in int(seg * 60.0):
		var d := hacia - j.global_position
		d.y = 0.0
		if d.length() < 1.5:
			break
		j.guinada = atan2(-d.x, -d.z)
		Juego.mover = Vector2(0, -fuerza)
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
	if parte == "velada":
		Juego.fase = "titulo"
		Juego.ir_a_granvia()
	if parte.begins_with("gv_"):
		UI.responder = func(_t: String, _o: Array) -> int: return {"gv_seguir": 1, "gv_soltar": 2}.get(parte, 0)
	var de_noche := parte in ["nocturnas", "yate", "laguna", "caida_noche", "aeroclub", "empujon", "arena", "caza_puente", "caza_corredor", "caza_cascada", "caza_megafonia", "caza_taxi", "hablan_noche", "tropiezos"]
	Juego.servicio_forzado = {"rescate": "rescate", "bronca": "bronca", "senderista": "senderista", "aereo": "aereo", "perdidas": "aereo", "fugitivo": "fugitivo", "ladron_playa": "playa", "contrabando": "contrabando", "tejado": "tejado", "busqueda": "busqueda", "gv_detener": "granvia", "gv_seguir": "granvia", "gv_soltar": "granvia"}.get(parte, "paseo")
	if parte.begins_with("enc_"):
		Juego.servicio_forzado = parte.trim_prefix("enc_")
		UI.responder = _respuesta_encargo
	if de_noche:
		for i in Noche.EXPEDIENTES.size():
			if Noche.EXPEDIENTES[i][3] != {"yate": "yate", "laguna": "laguna", "aeroclub": "aeroclub", "empujon": "azotea", "arena": "playa"}.get(parte, parte.trim_prefix("caza_") if parte.begins_with("caza_") else "calle"):
				Juego.victimas.append(i)
	n = load("res://scripts/noche.gd" if de_noche else "res://scripts/dia.gd").new()
	add_child(n)
	await esperar(.5)
	await call("_encargo" if parte.begins_with("enc_") else "_caceria" if parte.begins_with("caza_") else "_" + parte)
	for t: String in Sonido.sin_voz:
		comprobar(false, "sin voz: " + t)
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


## Embiste por detrás a un coche y sigue acelerando: el otro se queda averiado, pero se aparta.
## Vecinos que duran: te reconocen, siguen estando al volver y cambian de sitio con la hora.
## Alguien te busca por la calle: sale en su barrio, se llega andando y lo que decides queda.
func _historias() -> void:
	var j := n.jugador
	Juego.dia = 3
	Juego.victimas = [0]
	for quien: String in Director.GENTE:
		for o: String in Director.GENTE:      # los demás, servidos
			Director.estado(o).paso = 0 if o == quien else 3
		for donde: Vector3 in [n.frente_casa(), n.centro(Vector2i(1, 1)) + Vector3(0, 0, -20)]:
			j.trasladar(donde)
			var p := Director.sacar(n)
			comprobar(p != null, "%s sale a la calle" % quien)
			if p == null:
				continue
			comprobar(Ciudad.barrio(p.global_position) == Director.GENTE[quien].barrio and n.libre(p.global_position), "%s está en su barrio y en sitio libre" % quien)
			comprobar(n.camino(donde, p.global_position).size() > 1, "se puede ir andando hasta %s" % quien)
			if donde.is_equal_approx(n.frente_casa()):
				p.free()
				continue
			j.trasladar(p.global_position + Vector3(1.4, 0, 0))
			await esperar(.4)
			var q: Punto = p.get_children().filter(func(x: Node) -> bool: return x is Punto and x.prioridad == 2)[0]
			comprobar(q.condicion.call(), "se le puede hablar a %s" % quien)
			q.usado.emit()
			for k in 40:
				await esperar(.5)
				if int(Director.estado(quien).paso) == 1 and not Juego.bloqueado:
					break
			comprobar(int(Director.estado(quien).paso) == 1 and not Juego.bloqueado, "la charla con %s termina y avanza" % quien)
			comprobar(Director.quien_toca() == "", "no vuelve el mismo día")
			p.free()


func _vecindario() -> void:
	var j := n.jugador
	var fija := [11.0]      # en una lista: las lambdas copian los números
	n.tick.connect(func() -> void: Juego.hora = fija[0])
	Juego.hora = fija[0]
	j.trasladar(n.acera(Vector2i(4, 4))[0])
	for p in n.peatones:
		n._recolocar(p, 12.0)
	var mios := n.peatones.filter(func(p: Npc) -> bool: return p.vecino >= 0)
	print("  vecinos a la vista: %d de %d" % [mios.size(), n.peatones.size()])
	comprobar(mios.size() >= 6, "hay vecinos del padrón en Gran Vía")
	var ids := {}
	for p: Npc in mios:
		ids[p.vecino] = true
		var v: Dictionary = Padron.todos()[p.vecino]
		if v.look != p.look or v.mujer != p.figura.mujer:
			comprobar(false, "el cuerpo no es el de %s" % v.nombre)
	comprobar(ids.size() == mios.size(), "nadie está en dos sitios")
	var a: Npc = mios[0]
	var id := a.vecino
	await Vecinos.hablar(a)
	comprobar(Juego.vecinos[str(id)].get("hablado") == true, "recuerda haber hablado contigo")
	comprobar(a.mente.charla.texto == "Hablar con " + Padron.todos()[id].nombre, "y ya sabes cómo se llama")
	# lejos: el cuerpo pasa a ser otro
	j.trasladar(Vector3(-200, 0, 214))
	await esperar(3.0)
	comprobar(not n.peatones.any(func(p: Npc) -> bool: return p.vecino == id and p.global_position.distance_to(j.global_position) > 200.0), "al alejarte deja el cuerpo")
	comprobar(Juego.vecinos[str(id)].get("hablado") == true, "pero no la memoria")
	# al volver a donde trabaja, está
	j.trasladar(n.acera(Padron.sitio(Padron.todos()[id], fija[0])[1])[2])
	var vuelve: Npc = null
	for k in 60:
		await esperar(.5)
		for p in n.peatones:
			if p.vecino == id:
				vuelve = p
		if vuelve:
			break
		for p in n.peatones:      # quién se queda cada cuerpo va al azar: se vuelve a repartir hasta que le toque
			if p.vecino < 0 or p.look == Padron.todos()[id].look:
				n._recolocar(p, 12.0)
	comprobar(vuelve != null and vuelve.mente.recuerdo.get("hablado") == true, "al volver te reconoce")
	# cambia la hora y se va andando
	var anda: Npc = null
	for h: float in [13.0, 16.5, 18.5, 20.0]:
		fija[0] = h
		Juego.hora = h
		for p in n.peatones:
			if p.vecino >= 0 and anda == null and not p.huye:
				p.mente.olvidar()
				if p.mente._cambia_de_sitio():
					anda = p
		if anda:
			break
	comprobar(anda != null, "alguien cambia de sitio con la hora")
	if anda:
		j.trasladar(anda.global_position + Vector3(3, 0, 0))
		var meta := anda.mente.sitio
		var d0 := anda.global_position.distance_to(meta)
		await esperar(12.0)
		comprobar(anda.global_position.distance_to(meta) < d0 - minf(8.0, d0 * .4), "y va andando (de %.0f a %.0f m)" % [d0, anda.global_position.distance_to(meta)])
	# de noche no sabe quién fue
	var b: Npc = n.peatones.filter(func(p: Npc) -> bool: return p.vecino >= 0 and p.ko <= 0.0)[0]
	var rel := Padron.relacion(b)
	n.noche = true
	b.encajar(.1, j)
	comprobar(Padron.relacion(b) == rel and not b.mente.recuerdo.has("golpeado"), "de noche no te reconoce")
	n.noche = false
	b.encajar(.1, j)
	comprobar(Padron.relacion(b) == rel - 3 and Juego.hechos.size() > 0, "de día, sí, y se sabe")


func _embestida() -> void:
	var j := n.jugador
	for c: Coche in n.trafico:
		c.global_position += Vector3(0, 0, 4000)
	var o := Coche.crear(n, Vector3(330, 0, 31), -PI / 2, 2)
	o.ruta = [Vector3(330, 0, 31), Vector3(480, 0, 31)] as Array[Vector3]
	o.aturdido = 9.0
	var c := Coche.crear(n, Vector3(322, 0, 31), -PI / 2, 1)
	j.trasladar(c.global_position + Vector3(0, 0, 2.2))
	j._subir_cercano()
	comprobar(j.coche == c, "sube al coche")
	var x := o.global_position.x
	Juego.mover = Vector2(0, -1)
	await esperar(5.0)
	Juego.mover = Vector2.ZERO
	comprobar(o.global_position.x - x > 8.0, "el de delante se aparta (%.1f m)" % (o.global_position.x - x))
	comprobar(c.global_position.x < o.global_position.x - 3.0, "sin meterse dentro (%.1f m)" % (o.global_position.x - c.global_position.x))
	# en el muelle, el coche empujado se queda en la barrera
	var z := Ciudad.centro(Vector2i(8, 3)).z
	var p := Coche.crear(n, Vector3(252, 0, z), -PI / 2, 2)
	c.global_position = Vector3(246, 0, z)
	c.rapidez = 0.0
	c.reset_physics_interpolation()
	Juego.mover = Vector2(0, -1)
	await esperar(12.0)
	Juego.mover = Vector2.ZERO
	comprobar(p.global_position.y > -.3 and p.global_position.x > 252.5, "empujado al muelle, no cae al agua (x=%.1f y=%.1f)" % [p.global_position.x, p.global_position.y])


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
		for k in 60 * (22 if t == "yate" else 14):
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
		var q: Punto = n.p_tienda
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
				await andar(j.global_position + Vector3(30, 0, 0).rotated(Vector3.UP, k * PI / 2), 3.0, false, .5)
			comprobar(absf(j.global_position.x - d.q.x) < 7.6 and absf(j.global_position.z - d.q.z) < 7.6, "andando no se cae")
			UI.responder = func(_t: String, _o: Array) -> int: return 0
			punto("Ascensor").usar()
			await esperar(.6)
			comprobar(n.dentro == null and absf(j.global_position.y) < .2 and not d.forma.disabled, "baja a la calle")


## Trotar contra el pretil avisa y luego tira; correr contra él tira sin más.
func _caidas() -> void:
	var j := n.jugador
	var veces := 0
	for d in [n.puertas[0], n.puertas[9], n.puertas[-1]]:
		for correr: bool in [false, true]:
			if not is_instance_valid(n) or not n.is_inside_tree():
				break
			Interior.entrar(n, d, "azotea", d.portal + (d.portal - d.q).normalized() * .9)
			await esperar(1.0)
			comprobar(n.dentro != null and j.position.y > 10.0, "sube a la azotea")
			var dir := Vector3(0, 0, -1).rotated(Vector3.UP, d.giro + veces * PI / 2)
			# por un costado sin maquinaria: aquí se prueba el borde, no el salto
			for l: float in [5.6, -5.6, 3.5, -3.5, 1.0]:
				var de: Vector3 = d.q + dir * 2.5 + dir.rotated(Vector3.UP, PI / 2) * l
				j.trasladar(de, j.piso)
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = j.forma.shape
				q.collision_mask = 1 | 8
				q.transform.origin = j.global_position + Vector3.UP * 1.0
				q.motion = dir * 4.5
				if j.get_world_3d().direct_space_state.cast_motion(q)[0] > .99:
					break
			j.guinada = atan2(-dir.x, -dir.z)
			var dinero: int = Juego.dinero
			var vidas: int = Juego.vidas
			var aviso := false
			var t := 0.0
			while not j.cae and t < 5.0:
				Juego.mover = Vector2(0, -1)
				Juego.correr_fijo = correr
				j.aguante = 1.0
				await get_tree().physics_frame
				t += 1.0 / 60.0
				aviso = aviso or (n.dentro and n.dentro._avisado)
			Juego.mover = Vector2.ZERO
			comprobar(j.cae and aviso != correr, "%s se cae (%.1f s, aviso: %s)" % ["corriendo" if correr else "trotando", t, aviso])
			t = 0.0
			while j.cae and t < 10.0:
				await get_tree().physics_frame
				t += 1.0 / 60.0
				var v: Vector3 = (j.global_position - d.q)
				if j.position.y < 8.0 and maxf(absf(v.x), absf(v.z)) < 7.8:
					comprobar(false, "atraviesa el edificio")
					break
			comprobar(not j.cae and t > 1.5, "llega al suelo en %.1f s" % t)
			if n.noche:
				comprobar(Juego.vidas == vidas - 1, "de noche cuesta una vida")
				return
			await esperar(1.5)
			comprobar(n.dentro == null and not Juego.bloqueado and absf(j.position.y) < .3 and j.figura.vertigo == 0.0 and not d.forma.disabled, "despierta en la calle")
			comprobar(Juego.vidas == vidas and Juego.dinero <= dinero - dinero / 2 + 1, "de día cuesta dinero")
			veces += 1


func _caminante(p: Vector3, hacia: Vector3) -> Npc:
	var x := Npc.crear(n, "civil", p, randi() % 40)
	x.ruta = [hacia] as Array[Vector3]
	x.pausa_ruta = 999.0
	return x


## Nadie atraviesa a nadie, ni a las cosas.
func _peso() -> void:
	var j := n.jugador
	var c := Ciudad.centro(Vector2i(4, 6)) + Vector3(0, 0, -25)     # en mitad de la calle
	for v: Npc in get_tree().get_nodes_in_group("npcs"):
		v.queue_free()
	for t: Coche in get_tree().get_nodes_in_group("coches"):
		if not t.is_in_group("mio"):
			t.queue_free()
	n.trafico.clear()
	n.set_process(false)
	n.set_physics_process(false)
	await esperar(.1)
	j.trasladar(c + Vector3(0, 0, 9))
	# de frente
	var a := _caminante(c + Vector3(-5, 0, 0), c + Vector3(5, 0, 0))
	var b := _caminante(c + Vector3(5, 0, .02), c + Vector3(-5, 0, .02))
	var m := 9.0
	for k in 600:
		await get_tree().physics_frame
		m = minf(m, a.global_position.distance_to(b.global_position))
	comprobar(m > .5, "dos de frente no se atraviesan (%.2f m)" % m)
	comprobar(a.global_position.distance_to(c + Vector3(5, 0, 0)) < 1.0 and b.global_position.distance_to(c + Vector3(-5, 0, 0)) < 1.0, "y llegan los dos")
	a.queue_free()
	b.queue_free()
	# todos al mismo punto
	var grupo: Array[Npc] = []
	for k in 10:
		grupo.append(_caminante(c + Vector3(4, 0, 0).rotated(Vector3.UP, k * TAU / 10), c))
	await esperar(6.0)
	m = 9.0
	for p in grupo:
		for q in grupo:
			if p != q:
				m = minf(m, p.global_position.distance_to(q.global_position))
	comprobar(m > .42, "diez al mismo sitio se hacen hueco (%.2f m)" % m)
	for p in grupo:
		p.queue_free()
	# coche aparcado en medio
	var coche := Coche.crear(n, c, 0.0, 2)
	a = _caminante(c + Vector3(-5, 0, .1), c + Vector3(5, 0, .1))
	var dentro := 0
	for k in 900:
		await get_tree().physics_frame
		var l := coche.to_local(a.global_position)
		dentro += int(absf(l.x) < .8 and absf(l.z) < 1.9)
	comprobar(dentro == 0 and a.global_position.x > c.x + 4.0, "rodea un coche aparcado (dentro %d, x=%.1f)" % [dentro, a.global_position.x - c.x])
	a.queue_free()
	coche.queue_free()
	# muebles de la calle
	var malos := 0
	var llegan := 0
	var cuantos := 0
	var formas: Array = n.mobiliario.get_children().filter(func(f: CollisionShape3D) -> bool: return absf(f.global_position.x) < 200.0 and absf(f.global_position.z) < 200.0)
	for k in 8:
		var f: CollisionShape3D = formas[k * (formas.size() / 8)]
		var o := Vector3(f.global_position.x, 0, f.global_position.z)
		for d: Vector3 in [Vector3(2.6, 0, 0), Vector3(0, 0, 2.6)]:
			if not n.libre(o + d) or not n.libre(o - d) or not n.paso_directo(o + d, o - d):
				continue
			cuantos += 1
			j.trasladar(o + d * 2.0 + d.rotated(Vector3.UP, PI / 2))
			a = _caminante(o + d, o - d)
			var s: Vector3 = (f.shape as BoxShape3D).size / 2
			for i in 480:
				await get_tree().physics_frame
				var l := f.to_local(a.global_position)
				malos += int(absf(l.x) < s.x and absf(l.z) < s.z)
			llegan += int((a.global_position - o).dot(-d.normalized()) > 1.9)
			a.queue_free()
			break
	comprobar(malos == 0 and cuantos > 3 and llegan == cuantos, "rodean farolas, bancos y papeleras (%d de %d, dentro %d)" % [llegan, cuantos, malos])
	# el jugador contra alguien parado
	j.trasladar(c + Vector3(-4, 0, 0))
	a = Npc.crear(n, "civil", c, 3)
	a.quieto = true
	m = 9.0
	j.guinada = -PI / 2
	for k in 150:
		Juego.mover = Vector2(0, -1)
		Juego.correr_fijo = true
		await get_tree().physics_frame
		m = minf(m, j.global_position.distance_to(a.global_position))
	Juego.mover = Vector2.ZERO
	comprobar(m > .5 and a.global_position.distance_to(c) < .1, "el jugador no atraviesa a quien está quieto (%.2f m)" % m)
	# atropello
	coche = Coche.crear(n, c + Vector3(-16, 0, 0), -PI / 2, 2)
	await esperar(.1)
	j.trasladar(coche.global_position + Vector3(0, 0, 2.2))
	j._subir_cercano()
	coche.rapidez = 15.0
	m = 0.0
	for k in 120:
		Juego.mover = Vector2(0, -1)
		await get_tree().physics_frame
		m = maxf(m, a.ko)
		if a.ko > 0.0:
			break
	Juego.mover = Vector2.ZERO
	comprobar(j.coche == coche and a.ko > 0.0, "a quien atropella un coche, lo tumba")


## Del ático a la azotea y vuelta: el edificio no puede echar al jugador.
func _ascensor() -> void:
	var j := n.jugador
	for d: Dictionary in n.puertas.filter(func(x: Dictionary) -> bool: return x.has("portal")).slice(0, 4):
		for que: String in ["atico", "azotea", "atico"]:
			await Interior.entrar(n, d, que, d.portal)
			await esperar(.3)
			var i := n.dentro as Interior
			var p := j.global_position
			for k in 30:
				Juego.mover = Vector2(0, 1)
				await get_tree().physics_frame
			Juego.mover = Vector2.ZERO
			await esperar(.1)
			comprobar(i != null and i.sitio == que and d.forma.disabled and Vector2(p.x - i.global_position.x, p.z - i.global_position.z).length() < 12.0 and j.global_position.distance_to(p) < 4.0, "%s: dentro y libre (se mueve %.1f m)" % [que, j.global_position.distance_to(p)])
		(n.dentro as Interior).salir()
		await esperar(.5)
		comprobar(not d.forma.disabled and n.dentro == null, "al salir, el edificio vuelve a ser sólido")


func _caida_noche() -> void:
	await _caidas()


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
	var cuantas := get_tree().get_nodes_in_group("puntos").filter(func(p: Punto) -> bool: return p.texto.begins_with("Hablar con ") and p.texto != "Hablar con la instructora").size()
	comprobar(cuantas == 3, "tres mujeres (%d)" % cuantas)
	var todas := get_tree().get_nodes_in_group("nocturnas")
	for a: Npc in todas:
		comprobar(a.global_position.distance_to(todas[0].global_position) < 24.0 and n.libre(a.global_position) and Ciudad.barrio(a.global_position) == "Malasombra", "%s está en la calle del Neón" % a.nombre)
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
		await esperar(4.0)
		comprobar(UI.historial.any(func(h: String) -> bool: return "Nadie había hecho" in h), "ella da la coartada")
	UI.responder = func(t: String, ops: Array) -> int: return ops.find("¿Cómo estás?") if t == "Irina" and "¿Cómo estás?" in ops else 0
	for p: Punto in get_tree().get_nodes_in_group("puntos"):
		if p.texto == "Hablar con Irina":
			var antes := UI.historial.size()
			p.usar()
			await esperar(1.5)
			comprobar(UI.historial.size() - antes >= 5, "conversación completa (%d)" % (UI.historial.size() - antes))
	n.objetivo_npc.vigila = false
	for v: Npc in get_tree().get_nodes_in_group("vigilantes"):
		v.alcance = .1
	for plan: Array in [["Dana", 2, "disco"], ["Irina", 1, "local"]]:      # a bailar con una, al bar con otra
		var x: Npc = todas.filter(func(a: Npc) -> bool: return a.nombre == plan[0])[0]
		var dicho := {}
		UI.responder = func(t: String, ops: Array) -> int:
			if t == "¿Adónde vamos?":
				return plan[1]
			for o: String in ["¿Te vienes a tomar algo?", "Brindar (8 € por los dos)", "Sacarla a bailar", "Hablar un rato", "Despedirte"]:
				if t == plan[0] and o in ops and not dicho.has(o):
					dicho[o] = true
					return ops.find(o)
			return 0
		j.trasladar(x.global_position + x.frente() * 1.2)
		punto("Hablar con " + plan[0]).usar()
		for k in 300:
			await esperar(.1)
			if n.dentro:
				break
			j.trasladar(x.global_position + Vector3(.9, 0, .9))
		await esperar(1.0)
		comprobar(n.dentro != null and n.dentro.sitio == plan[2], "%s te lleva a «%s»" % [plan[0], plan[2]])
		if n.dentro == null:
			continue
		for k in 4:
			var e := punto("Estar con " + plan[0])
			if e == null:
				break
			e.usar()
			await esperar(.6)
			if dicho.has("Sacarla a bailar") and not dicho.has("Hablar un rato"):
				comprobar(j.figura.baile > 0.0, "bailas")
				Juego.mover = Vector2(0, -1)
				await esperar(.3)
				Juego.mover = Vector2.ZERO
				comprobar(j.figura.baile <= 0.0, "al moverte lo dejas")
		comprobar(dicho.has("Despedirte") and punto("Estar con " + plan[0]) == null, "copa, charla y despedida")
		punto("Salir a la calle").usar()
		await esperar(1.5)
		comprobar(n.dentro == null and x.visible and n.libre(j.global_position), "de vuelta en la calle")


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
	for meta: Vector3 in [Vector3(360, 0, -58), Vector3(330, 0, 0), Vector3(300, 0, 50), Vector3(270, 0, 64)]:
		for k in 60 * 60:
			var o: Variant = n.objetivo
			var p: Vector3 = o.global_position if o is Node3D and meta.x > 350 else meta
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
	var casco: Node3D = noche.objetivo
	var p0 := j.global_position
	await andar(casco.global_transform * Vector3(-3, 1, 6.6), 3.0)
	comprobar(j.global_position.distance_to(p0) > 2.0, "anda por la cubierta (%.1f m)" % j.global_position.distance_to(p0))
	await andar(casco.global_transform * Vector3(8, 1, 5), 3.0)
	comprobar(absf(casco.to_local(j.global_position).x) < 2.2 and absf(j.global_position.y - 1.0) < .1, "la borda no deja salirse (%.1f)" % casco.to_local(j.global_position).x)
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


# --- aeropuerto y vuelo (0.7) ---

func aparato(t: String, otro := 0) -> Aeronave:
	var k := 0
	for a: Aeronave in get_tree().get_nodes_in_group("aeronaves"):
		if a.tipo == t and a.cerrado == "":
			if k == otro:
				return a
			k += 1
	return null


func montar(a: Aeronave) -> void:
	n.jugador.trasladar(a.global_position + a.global_basis.x * 2.6)
	await esperar(.2)
	n.jugador._subir_cercano()
	await esperar(.1)


## Pilota hacia un punto a una altura dada. Devuelve si llegó.
func pilotar(a: Aeronave, hacia: Vector3, alto: float, seg: float, cerca := 14.0) -> bool:
	for k in int(seg * 60.0):
		if a.conductor == null:
			break
		var d := hacia - a.global_position
		d.y = 0.0
		var g := angle_difference(a.rotation.y, atan2(-d.x, -d.z))
		var gas := 1.0
		if a.tipo == "helicoptero":
			gas = clampf(d.length() / 90.0, .03, 1.0) * (1.0 if absf(g) < .4 else 0.0)
		if d.length() < cerca and (a.tipo != "helicoptero" or absf(a.rapidez) < 1.5):
			Juego.mover = Vector2.ZERO
			mando(0)
			return true
		Juego.mover = Vector2(-clampf(g * 2.0, -1.0, 1.0), -gas)
		var falta := alto - a.global_position.y
		mando(1 if falta > 1.5 else (-1 if falta < -1.5 else 0))
		await get_tree().physics_frame
	Juego.mover = Vector2.ZERO
	mando(0)
	return false


func mando(s: int) -> void:
	for q: Array in [["subir", s > 0], ["descender", s < 0]]:
		if q[1]:
			Input.action_press(q[0])
		else:
			Input.action_release(q[0])


func bajar_del_todo(a: Aeronave, seg := 60.0) -> void:
	mando(-1)
	for k in int(seg * 60.0):
		if a.en_tierra or a.conductor == null:
			break
		await get_tree().physics_frame
	mando(0)


func _aeropuerto() -> void:
	var j := n.jugador
	# a pie, desde la calle hasta la pista
	j.trasladar(Vector3(28, 0, 250))
	await andar(Vector3(28, 0, 290), 14.0)
	comprobar(j.global_position.z > 285.0, "se entra andando por el vial (%s)" % j.global_position)
	comprobar(Ciudad.barrio(j.global_position) == "Aeropuerto de Almudena", "el sitio tiene nombre")
	var c := n.camino(Vector3(28, 0, 245), Vector3(140, 0, 330))
	comprobar(c.size() > 5 and c[c.size() - 1].distance_to(Vector3(140, 0, 330)) < 4.0, "hay camino de la ciudad al aeroclub")
	j.trasladar(Vector3(0, 0, 470))
	await andar(Vector3(0, 0, 520), 20.0)
	comprobar(j.global_position.z < 512.0, "el límite sur para al jugador (%s)" % j.global_position)
	comprobar(n.suelo(Vector3(0, 0, 508)) < -1.0 and n.suelo(Vector3(0, 0, 490)) == 0.0, "después de la orilla hay mar")
	j.trasladar(Aeropuerto.HANGARES[0] + Vector3(-6.5, 0, 5.2))
	await esperar(.3)
	var q := punto("Hablar con la instructora")
	comprobar(q != null, "la instructora atiende")
	Juego.dinero = 4000
	var pasos := [0]
	UI.responder = func(_t: String, ops: Array) -> int:
		pasos[0] += 1
		return 2 if ops.size() > 2 else 0
	await n.aeropuerto._vender()
	comprobar(Juego.aeronaves.size() == 2 and Juego.dinero == 600, "se compran los dos aparatos (%s, %d €)" % [Juego.aeronaves, Juego.dinero])
	comprobar(get_tree().get_nodes_in_group("aeronaves").filter(func(a: Node) -> bool: return a.is_in_group("mio")).size() == 2, "y esperan en el aeroclub")


func _avioneta() -> void:
	var j := n.jugador
	var a := aparato("avioneta")
	await montar(a)
	comprobar(j.coche == a, "se sube a la avioneta")
	a.global_position = Vector3(-200, 0, Aeropuerto.PISTA_Z)
	a.rotation.y = -PI / 2
	mando(1)
	await esperar(1.0)
	comprobar(a.en_tierra and a.position.y < .1, "parada no despega")
	mando(0)
	Juego.mover = Vector2(0, -1)
	await esperar(3.5)
	mando(1)
	await esperar(3.0)
	var x := a.global_position.x
	comprobar(not a.en_tierra and a.global_position.y > 6.0 and x < 236.0, "despega dentro de la pista (x %.0f, altura %.0f)" % [x, a.global_position.y])
	comprobar(await pilotar(a, Vector3(560, 0, 300), 90.0, 40.0, 25.0), "vuela hacia Puerto Claro (%s)" % a.global_position)
	comprobar(absf(a.global_position.y - 90.0) < 12.0, "mantiene la altura pedida (%.0f)" % a.global_position.y)
	j.bajar()
	comprobar(j.coche == a, "no deja bajarse en el aire")
	await pilotar(a, Vector3(-420, 0, 120), 110.0, 60.0, 30.0)
	comprobar(a.global_position.x < -380.0, "cruza la ciudad hasta el valle")
	# vuelta al oeste y aproximación a la pista
	await pilotar(a, Vector3(-560, 0, 440), 70.0, 60.0, 40.0)
	await pilotar(a, Vector3(-420, 0, Aeropuerto.PISTA_Z), 40.0, 40.0, 30.0)
	await pilotar(a, Vector3(-300, 0, Aeropuerto.PISTA_Z), 18.0, 30.0, 22.0)
	comprobar(a.conductor != null, "sigue entera antes de aterrizar (%s)" % a.global_position)
	mando(-1)
	for k in 1200:
		var g := angle_difference(a.rotation.y, atan2(-1.0, -(Aeropuerto.PISTA_Z - a.global_position.z) * .02))
		Juego.mover = Vector2(-clampf(g * 2.0, -1, 1), .7 if a.rapidez > 22.0 or a.en_tierra else 0.0)
		if a.en_tierra and absf(a.rapidez) < 1.0:
			break
		await get_tree().physics_frame
	mando(0)
	Juego.mover = Vector2.ZERO
	comprobar(a.en_tierra and a.dano < .3 and Aeropuerto.dentro(a.global_position), "aterriza y frena en el aeropuerto (%s, daño %.2f)" % [a.global_position, a.dano])
	j.bajar()
	await esperar(.3)
	comprobar(j.coche == null and j.global_position.y < .2 and j.camara.far < 400.0, "se baja")


func _helicoptero() -> void:
	var j := n.jugador
	var a := aparato("helicoptero")
	await montar(a)
	comprobar(j.coche == a, "se sube al helicóptero")
	mando(1)
	await esperar(1.0)
	comprobar(a.en_tierra, "el rotor tarda en coger vueltas")
	await esperar(8.0)
	mando(0)
	comprobar(a.global_position.y > 25.0, "sube en vertical (%.0f m)" % a.global_position.y)
	var y := a.global_position.y
	await esperar(3.0)
	comprobar(absf(a.global_position.y - y) < 6.0 and absf(a.rapidez) < .5, "se queda quieto en el aire")
	# cerrar un diálogo con Espacio en vuelo no lo hace subir mientras no se suelte y se vuelva a pulsar
	UI.automatico = false
	UI.decir("", "Prueba.", [])
	await esperar(1.0)
	y = a.global_position.y
	espacio(true)
	await esperar(1.5)
	comprobar(not UI.en_dialogo and absf(a.global_position.y - y) < 1.0, "el Espacio que cierra un diálogo no lo sube (%.1f m)" % (a.global_position.y - y))
	espacio(false)
	await esperar(.2)
	espacio(true)
	await esperar(1.5)
	espacio(false)
	comprobar(a.global_position.y - y > 3.0, "y al volver a pulsarlo, sí (%.1f m)" % (a.global_position.y - y))
	UI.automatico = true
	# azotea
	var d: Dictionary = {}
	for p: Dictionary in n.puertas:
		if p.tipo == "edificio_c" and not Ciudad.costera(p.q):
			d = p
			break
	var alto := Interior.cubierta(d)
	await pilotar(a, d.q, maxf(alto, 84.0) + 14.0, 60.0, 3.0)
	await esperar(3.0)
	await pilotar(a, d.q, maxf(alto, 84.0) + 14.0, 20.0, 1.6)
	await esperar(2.5)
	print("  sobre la azotea: ", a.global_position - d.q, " ", a.rapidez)
	await bajar_del_todo(a)
	await esperar(.3)
	comprobar(not a.tejado.is_empty() and absf(a.global_position.y - alto) < .6, "se posa en la azotea (%.1f de %.1f, daño %.2f, a %s)" % [a.global_position.y, alto, a.dano, a.global_position - d.q])
	j.bajar()
	await esperar(1.5)
	comprobar(n.dentro != null and n.dentro.sitio == "azotea" and absf(j.global_position.y - alto) < .5 and j.coche == null, "se baja en la azotea de verdad (%s)" % j.global_position)
	comprobar(j.global_position.distance_to(a.global_position) < 6.0, "al lado del aparato")
	await esperar(1.0)
	comprobar(absf(a.global_position.y - alto) < .6, "el helicóptero no atraviesa el tejado")
	j._subir_cercano()
	await esperar(.3)
	comprobar(j.coche == a and n.dentro == null and not (d.forma as CollisionShape3D).disabled, "vuelve a subirse y el edificio sigue entero")
	mando(1)
	await esperar(6.0)
	mando(0)
	comprobar(a.global_position.y > alto + 8.0, "despega del tejado")
	# contra una fachada, despacio y luego deprisa
	var torre: Dictionary = {}
	for p: Dictionary in n.puertas:
		if p.tipo == "edificio_e" and not Ciudad.costera(p.q):
			torre = p
			break
	a.global_position = torre.q + Vector3(20, 60, 0)
	a.rotation.y = PI / 2
	a.rapidez = 6.0
	a._deriva = Vector3(-6, 0, 0)
	Juego.mover = Vector2(0, -.15)
	await esperar(2.5)
	comprobar(a.conductor != null and a.global_position.x > torre.q.x + 7.0, "las torres altas también chocan arriba (daño %.2f)" % a.dano)
	a.global_position = torre.q + Vector3(45, 60, 0)
	a.rotation.y = PI / 2
	a.rapidez = 38.0
	a._deriva = Vector3(-38, 0, 0)
	Juego.mover = Vector2(0, -1)
	await esperar(5.0)
	Juego.mover = Vector2.ZERO
	comprobar(j.coche == null and j.global_position.distance_to(n.frente_comisaria()) < 12.0 and not Juego.bloqueado, "a toda velocidad se estrella y acaba en el hospital (%s)" % j.global_position)


func _avion() -> void:
	var j := n.jugador
	for a: Aeronave in get_tree().get_nodes_in_group("aeronaves"):
		if a.cerrado != "":
			j.trasladar(a.global_position + Vector3(4.5, 0, -12))
			await esperar(.1)
			j._subir_cercano()
			comprobar(j.coche == null, "el avión que embarca está cerrado")
			break
	var a := aparato("avion")
	j.trasladar(a.global_transform * Vector3(4.5, 0, -12))
	await esperar(.1)
	j._subir_cercano()
	comprobar(j.coche == a, "se sube al avión grande")
	a.global_position = Vector3(-210, 0, Aeropuerto.PISTA_Z)
	a.rotation.y = -PI / 2
	Juego.mover = Vector2(0, -1)
	for k in 1200:
		if a.rapidez > 43.0:
			mando(1)
		if a.global_position.x > 240.0:
			break
		await get_tree().physics_frame
	comprobar(not a.en_tierra and a.global_position.y > 1.5, "despega antes de que acabe la pista (altura %.1f, %.0f m/s)" % [a.global_position.y, a.rapidez])
	await pilotar(a, Vector3(700, 0, 380), 120.0, 30.0, 60.0)
	# fuera del mapa: vira solo
	a.global_position = Vector3(940, 120, 300)
	a.rotation.y = -PI / 2
	Juego.mover = Vector2.ZERO
	await esperar(14.0)
	comprobar(a.global_position.x < 1250.0 and a.conductor != null and (-a.global_basis.z).x < .2, "al borde del espacio aéreo vira hacia dentro (%s)" % a.global_position)
	# al agua, despacio
	a.global_position = Vector3(600, 3, 380)
	a.rapidez = 30.0
	mando(-1)
	await esperar(6.0)
	mando(0)
	comprobar(j.coche == null and j.nada, "en el mar se hunde y el jugador nada (%s)" % j.global_position)


func _linea() -> void:
	var l: AvionLinea = n.aeropuerto.linea
	n.jugador.trasladar(Vector3(28, 0, 285))
	l.t = .1
	Engine.time_scale = 1.0
	var vistas := {}
	for k in 60 * 420:
		vistas[l.fase] = true
		if vistas.size() == 8 and l.fase == AvionLinea.ESPERA:
			break
		if l.fase == AvionLinea.LEJOS:
			l.t = minf(l.t, 1.0)
		await get_tree().physics_frame
	comprobar(vistas.size() == 8 and l.fase == AvionLinea.ESPERA, "el vuelo regular completa su vuelta (fases %s, en %s)" % [vistas.keys(), l.position])
	n.jugador.trasladar(Vector3(-100, 0, Aeropuerto.PISTA_Z))
	l.t = .1
	await esperar(6.0)
	comprobar(l.fase == AvionLinea.ESPERA, "no entra en pista si hay alguien")


# --- mapa y objetos (0.7) ---

func tecla(k: Key) -> void:
	for baja in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.keycode = k
		e.pressed = baja
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	await get_tree().process_frame
	await get_tree().process_frame


func dedo(i: int, p: Vector2, baja: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = get_tree().root.get_final_transform() * p      # de la pantalla lógica a la ventana
	e.pressed = baja
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func mover_dedo(i: int, de: Vector2, a: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	var tr := get_tree().root.get_final_transform()
	e.position = tr * a
	e.relative = tr.basis_xform(a - de)
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _mapa() -> void:
	var j := n.jugador
	j.trasladar(Vector3(28, 0, -140))
	await tecla(KEY_ENTER)
	comprobar(UI.pausa is Libreta and get_tree().paused, "Enter abre el mapa y para el mundo")
	if not UI.pausa is Libreta:
		return
	var m: Mapa = (UI.pausa as Libreta).mapa
	await get_tree().create_timer(.3).timeout
	comprobar(m.visible and m.size.x > 600.0, "el mapa ocupa la pantalla (%s)" % m.size)
	var fuera := 0
	for s in m.sitios:
		if n.suelo(s.p) < -1.0 or not m.limites.has_point(Vector2(s.p.x, s.p.z)):
			fuera += 1
			print("    fuera: ", s.nombre, s.p)
	comprobar(m.sitios.size() > 60 and fuera == 0, "los %d sitios están en tierra" % m.sitios.size())
	# arrastrar con un dedo y pellizcar con dos
	var c := m.centro
	var o := m.global_position + m.size / 2
	dedo(0, o, true)
	for k in 5:
		mover_dedo(0, o + Vector2(20 * k, 0), o + Vector2(20 * k + 20, 0))
	dedo(0, o + Vector2(100, 0), false)
	await get_tree().process_frame
	comprobar(absf(m.centro.x - (c.x - 100.0 / m.esc)) < 1.0, "un dedo lo arrastra (%.1f m)" % (m.centro.x - c.x))
	comprobar(m.elegido.is_empty(), "arrastrar no marca nada")
	var e := m.esc
	dedo(0, o - Vector2(50, 0), true)
	dedo(1, o + Vector2(50, 0), true)
	for k in 5:
		mover_dedo(1, o + Vector2(50 + 20 * k, 0), o + Vector2(70 + 20 * k, 0))
	dedo(0, o - Vector2(50, 0), false)
	dedo(1, o + Vector2(150, 0), false)
	await get_tree().process_frame
	comprobar(absf(m.esc / e - 2.0) < .05, "dos dedos lo amplían (×%.2f)" % (m.esc / e))
	comprobar(m.elegido.is_empty(), "pellizcar no marca nada")
	m._zoom(.0001, m.size / 2)
	comprobar(is_equal_approx(m.esc, Mapa.MIN), "no se aleja más del tope")
	m.centro = Vector2(99999, 0)
	m._sujetar()
	comprobar(m.limites.grow(1).has_point(m.centro), "no se sale del mundo")
	# un toque marca un punto
	m.esc = 3.0
	m.centro = Vector2(28, 28)
	dedo(0, o, true)
	dedo(0, o, false)
	await get_tree().process_frame
	comprobar(not m.elegido.is_empty(), "un toque elige algo (%s)" % m.elegido.get("nombre", ""))
	# buscador
	m.buscador.text = "cafe"
	m._listar()
	comprobar(m._encontrados().size() > 3 and m._encontrados()[0].clase == "cafeteria", "buscar «cafe» encuentra cafeterías (%d)" % m._encontrados().size())
	m.buscador.text = ""
	# rutas
	for q: Array in [["El Salto", 800.0], ["Aeroclub", 400.0], ["Playa de Puerto Claro", 700.0], ["Comisaría", 50.0]]:
		for s in m.sitios:
			if s.nombre == q[0]:
				n.ruta.marcar(s.p, s.nombre)
				var v := n.ruta.puntos
				var malos := 0
				for i in v.size() - 1:
					for f in 10:
						var w := v[i].lerp(v[i + 1], f / 10.0)
						if n.suelo(Vector3(w.x, 99, w.y)) < -1.0:
							malos += 1
				comprobar(v.size() > 1 and v[v.size() - 1].distance_to(Vector2(s.p.x, s.p.z)) < 5.0 and malos == 0 and n.ruta.metros() > q[1] * .8, "ruta a %s: %d m en %d puntos, %d en el agua" % [s.nombre, n.ruta.metros(), v.size(), malos])
	await tecla(KEY_ESCAPE)
	comprobar(UI.pausa == null and not get_tree().paused, "Esc lo cierra")
	# la ruta se acorta al andar y avisa al llegar
	n.ruta.marcar(Vector3(28, 0, -90), "Prueba")
	var antes := n.ruta.metros()
	await andar(Vector3(28, 0, -115), 10.0)
	await esperar(.6)
	comprobar(n.ruta.metros() < antes - 15.0, "la ruta se acorta (%.0f a %.0f m)" % [antes, n.ruta.metros()])
	await andar(Vector3(28, 0, -92), 10.0)
	await esperar(.6)
	comprobar(not n.ruta.activa(), "al llegar se quita sola")


func _objetos() -> void:
	var j := n.jugador
	j.trasladar(Vector3(28, 0, -140))
	comprobar(Juego.objetos.size() == 3, "empieza con tres objetos")
	await tecla(KEY_I)
	comprobar(UI.pausa is Libreta and (UI.pausa as Libreta).bolsa.visible, "I abre los objetos")
	var nombres := {}
	var iconos := {}
	for id: String in Objetos.QUE:
		nombres[Objetos.QUE[id][0]] = true
		iconos[Objetos.icono(id).get_image().get_data().hex_encode().md5_text()] = true
	comprobar(nombres.size() == Objetos.QUE.size() and iconos.size() == Objetos.QUE.size(), "cada objeto tiene su nombre y su dibujo (%d)" % iconos.size())
	(UI.pausa as Libreta).ver(0)
	await tecla(KEY_I)
	comprobar(UI.pausa == null, "la misma tecla cierra")
	Objetos.usar("prismaticos", j)
	await esperar(.3)
	comprobar(j.mira and j.camara.fov < 20.0 and not j.figura.visible, "los prismáticos acercan la vista")
	await andar(j.global_position + Vector3(0, 0, 6), 1.0)
	comprobar(not j.mira and j.figura.visible and j.camara.fov > 60.0, "andar los guarda")
	Juego.a_mano = "linterna"
	await tecla_accion("usar")
	comprobar(j.linterna and j._foco.visible, "el acceso rápido enciende la linterna")
	await tecla_accion("usar")
	comprobar(not j.linterna and not j._foco.visible, "y la apaga")
	var v := Npc.crear(n, "civil", j.global_position + Vector3(0, 0, -3), 72)      # con niebla el filo se ve a menos de 5 m
	v.mente = Mente.new(v, 0)
	v.rotation.y = PI
	await esperar(.2)
	Objetos.usar("cuchillo", j)
	await esperar(1.5)
	comprobar(j.cuchillo and v.mente.ocupado(), "quien ve el cuchillo reacciona (%s; %.1f m, directo %s, bloqueado %s, piso %s, trabajo %s, filo %.1f)" % [v.mente.que, v.global_position.distance_to(j.global_position), n.paso_directo(v.global_position, j.global_position), Juego.bloqueado, j.piso, j.trabajo, j._t_filo])
	Objetos.usar("cuchillo", j)
	j.salud = .3
	Objetos.dar("botiquin")
	comprobar(Objetos.usar("botiquin", j) and j.salud == 1.0 and not Juego.objetos.has("botiquin"), "el botiquín cura y se gasta")
	comprobar(not Objetos.usar("botiquin", j), "sin botiquín no hay cura")
	for k in 9:
		Objetos.dar("cafe")
	comprobar(Juego.objetos.cafe == Objetos.TOPE, "no se llevan más de %d" % Objetos.TOPE)
	Objetos.usar("linterna", j)
	var c: Coche = null
	for x: Coche in get_tree().get_nodes_in_group("coches"):
		if not x is Barco and not x is Aeronave and x.cerrado == "" and not x.con_gente():
			c = x
			break
	j.trasladar(c.global_position + c.global_basis.x * 1.9)
	await esperar(.1)
	j._subir_cercano()
	await esperar(.2)
	comprobar(j.coche != null and not j.linterna, "al subir al coche la linterna se guarda")


func tecla_accion(a: String) -> void:
	Input.action_press(a)
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(a)
	await get_tree().physics_frame


func _aereo() -> void:
	var j := n.jugador
	await esperar(1.0)
	var a := n.objetivo as Aeronave
	comprobar(a != null and a.policial, "el objetivo es el helicóptero de la policía")
	await montar(a)
	comprobar(j.coche == a, "se sube")
	mando(1)
	await esperar(3.0)
	mando(0)
	await esperar(.2)
	comprobar(n.objetivo is Npc, "señala al escalador")
	await pilotar(a, Vector3(-658, 0, -38), 70.0, 120.0, 4.0)
	await esperar(2.0)
	await bajar_del_todo(a)
	await esperar(.5)
	comprobar(a.en_tierra and a.dano < .2 and absf(a.global_position.y - 24.7) < 2.0, "se posa en la cumbre (%s, daño %.2f)" % [a.global_position, a.dano])
	comprobar(n.objetivo is Vector3, "el escalador sube a bordo")
	mando(1)
	await esperar(5.0)
	mando(0)
	await pilotar(a, Vector3(205, 0, 320), 80.0, 120.0, 6.0)
	await bajar_del_todo(a)
	await esperar(1.0)
	comprobar(Juego.dinero > 2000, "servicio cobrado (%d €)" % Juego.dinero)


func _fugitivo() -> void:
	var j := n.jugador
	UI.responder = func(t: String, _ops: Array) -> int: return 1 if t.begins_with("¿Qué haces") else 0
	await esperar(.5)
	j.trasladar(Aeropuerto.TERMINAL + Vector3(0, 0, -16))
	for k in 60:
		await esperar(.5)
		if Juego.dinero > 2000:
			break
		for p: Punto in get_tree().get_nodes_in_group("puntos"):
			if p.texto in ["Hablar con el viajero", "Detener"] and not p.is_queued_for_deletion():
				j.trasladar(p.global_position + Vector3(0, 0, -1.2))
				await esperar(.1)
				if is_instance_valid(p):
					p.usar()
				break
	comprobar(Juego.dinero > 2000, "fugitivo detenido y servicio cobrado (%d €)" % Juego.dinero)


func _aeroclub() -> void:
	var noche := n as Noche
	var j := n.jugador
	await esperar(.5)
	comprobar(noche.modo == "aeroclub" and Aeropuerto.dentro(noche.objetivo_npc.global_position), "el objetivo está en el aeroclub")
	comprobar(n.camino(n.frente_casa(), noche.objetivo_npc.global_position).size() > 20, "se llega andando desde casa")
	var p0 := noche.objetivo_npc.global_position
	await esperar(14.0)
	comprobar(noche.objetivo_npc.global_position.distance_to(p0) > 3.0, "se mueve entre la avioneta y el hangar")
	for v: Npc in get_tree().get_nodes_in_group("vigilantes"):
		v.alcance = .1
	j.trasladar(noche.objetivo_npc.global_position + noche.objetivo_npc.global_basis.z * 1.1)
	await esperar(.1)
	var a := punto("Atacar por la espalda")
	comprobar(a != null, "puede atacar")
	if a:
		a.usar()
		await esperar(1.5)
		comprobar(noche.muerto and punto("Cargar el cuerpo") != null, "y cargar el cuerpo")


## Como lo hace un jugador: entra, busca la puerta en la sala y sube y baja andando.
func _escaleras() -> void:
	var j := n.jugador
	var vistos := {}
	for d: Dictionary in n.puertas:
		if vistos.has(d.tipo) or not d.has("portal"):
			continue
		vistos[d.tipo] = true
		await Interior.entrar(n, d, "atico", d.portal)
		await esperar(.5)
		var i := n.dentro as Interior
		var h := i.position.y
		for q: String in ["Ascensor", "Bajar a la calle", "Subir a la azotea"]:
			var p := punto(q)
			comprobar(p != null and p.haz != null, "%s: se ve «%s»" % [d.tipo, q])
			await andar(i.global_position, 3.0)
			await andar(p.global_position, 5.0)
			await esperar(.2)
			comprobar(j.objetivo_accion == p, "%s: se llega andando a «%s»" % [d.tipo, q])
		var s: float = i._hacia.x
		var z: float = -i._hacia.z
		await andar(i.to_global(Vector3(s * 5.2, 0, z * 6.15)), 3.0, false)
		for k in 200:
			var v := i.to_global(Vector3(s * -3.0, 0, z * 6.15)) - j.global_position
			j.guinada = atan2(-v.x, -v.z)
			Juego.mover = Vector2(0, -1)
			await get_tree().physics_frame
			if k == 45:
				comprobar(j.position.y > h + .3 and j.position.y < h + 2.3, "%s: sube peldaño a peldaño (%.2f)" % [d.tipo, j.position.y - h])
			if n.dentro != i or Juego.bloqueado:
				break
		Juego.mover = Vector2.ZERO
		await esperar(.8)
		i = n.dentro as Interior
		comprobar(i != null and i.sitio == "azotea", "%s: la escalera lleva a la azotea" % d.tipo)
		if i == null or i.sitio != "azotea":
			continue
		for q: String in ["Ascensor", "Escaleras"]:
			var p := punto(q)
			if d.tipo != "edificio_e":
				await andar(i.to_global(Vector3(1.0, 0, 3.9)), 3.0)
			await andar(p.global_position + i.global_basis * (Vector3(.8 if q == "Escaleras" else -.8, 0, -.5) if d.tipo == "edificio_e" else Vector3(-.9, 0, .8 if q == "Escaleras" else -.8)), 3.0)
			await esperar(.2)
			comprobar(j.objetivo_accion == p, "%s: en la azotea se llega a «%s» (%s, a mano %s)" % [d.tipo, q, i.to_local(j.global_position), j.objetivo_accion.texto if j.objetivo_accion else "nada"])
		UI.responder = func(_t: String, _o: Array) -> int: return 0
		punto("Escaleras").usar()
		await esperar(.9)
		i = n.dentro as Interior
		comprobar(i.sitio == "atico" and j.position.y > h + 2.0, "%s: baja por las escaleras al último piso" % d.tipo)
		await andar(i.to_global(Vector3(i._hacia.x * 7.6, 0, -i._hacia.z * 6.15)), 4.0, false)
		comprobar(absf(j.position.y - h) < .05 and n.dentro == i, "%s: y llega abajo andando (%.2f)" % [d.tipo, j.position.y - h])
		punto("Bajar a la calle").usar()
		await esperar(.9)
		comprobar(n.dentro == null and absf(j.position.y) < .2, "%s: y a la calle" % d.tipo)
	# la pausa también saca de cualquier interior
	await Interior.entrar(n, n.puertas[0], "atico", n.puertas[0].portal)
	await esperar(.5)
	UI.alternar_pausa()
	for b: Button in UI.pausa.find_children("*", "Button", true, false):
		if b.text == "Salir a la calle":
			b.pressed.emit()
			break
	await esperar(.9)
	comprobar(n.dentro == null and not get_tree().paused, "desde la pausa se sale a la calle")


## El helicóptero en todos los tipos de azotea, entrando por cualquier lado: se posa, te bajas, vuelves y despega.
func _posadas() -> void:
	var j := n.jugador
	var a := aparato("helicoptero")
	var vistos := {}
	var altos := n.puertas.duplicate()      # de cada clase, el más alto: ahí se nota si algo no crece con el edificio
	altos.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.alto > y.alto)
	for d: Dictionary in altos:
		if vistos.has(d.tipo):
			continue
		vistos[d.tipo] = true
		var torre: bool = d.tipo == "edificio_e"
		var alto := Interior.cubierta(d)
		for de: Vector3 in [Vector3(4, 0, -4), Vector3(-5.5, 0, 5.5), Vector3(6.5, 0, 2)]:
			if j.coche != a:
				await montar(a)
			a.vueltas = 1.0
			a.en_tierra = false
			a.tejado = {}
			a.vy = 0.0
			a.rapidez = 0.0
			a._deriva = Vector3.ZERO
			a.rotation.y = 1.0
			a.global_position = d.q + de + Vector3.UP * (alto + 16.0)
			await get_tree().physics_frame
			await bajar_del_todo(a, 20.0)
			var donde := "%s desde %s" % [d.tipo, de]
			comprobar(a.en_tierra and a.tejado == d and absf(a.global_position.y - alto - (8.0 * d.alto if torre else 0.0)) < .08 and a.dano < .05, "%s: se posa (%.1f sobre la azotea, daño %.2f)" % [donde, a.global_position.y - alto, a.dano])
			j.bajar()
			await esperar(1.2)
			var i := n.dentro as Interior
			comprobar(j.coche == null and i != null and i.sitio == ("helipuerto" if torre else "azotea"), "%s: te bajas" % donde)
			if i == null:
				continue
			var q := PhysicsShapeQueryParameters3D.new()
			q.collision_mask = 1 | 8 | Aeronave.REMATES
			q.exclude = [a.get_rid()]
			for f: CollisionShape3D in a.find_children("*", "CollisionShape3D", true, false):
				q.shape = f.shape
				q.transform = f.global_transform
				q.transform.origin.y += .1
				comprobar(a.get_world_3d().direct_space_state.intersect_shape(q).is_empty(), "%s: nada sólido dentro del aparato" % donde)
			q.shape = j.forma.shape
			q.transform = Transform3D(Basis(), j.global_position + j.forma.position + Vector3.UP * .06)
			q.exclude = []
			q.collision_mask |= 2
			comprobar(a.get_world_3d().direct_space_state.intersect_shape(q).is_empty(), "%s: ni tú" % donde)
			var abajo := a.global_position
			if torre and de.x > 6.0:      # baja por la escala a la azotea y vuelve
				await andar(i.to_global(Vector3(3.2, 0, 2.6)), 3.0, false)
				await esperar(.2)
				comprobar(j.objetivo_accion == punto("Escalera"), "se llega andando a la escalera")
				UI.responder = func(_t: String, _o: Array) -> int: return 0
				punto("Escalera").usar()
				await esperar(1.5)
				i = n.dentro as Interior
				comprobar(i.sitio == "azotea" and absf(j.position.y - alto) < .1, "la escala baja a la azotea")
				await andar(i.to_global(Vector3(4.9, 0, 5.8)), 4.0, false)
				await esperar(.2)
				comprobar(j.objetivo_accion == punto("Subir al helipuerto"), "se llega andando a la escala")
				punto("Subir al helipuerto").usar()
				await esperar(1.5)
				i = n.dentro as Interior
				comprobar(i.sitio == "helipuerto" and absf(j.position.y - alto - 8.0 * d.alto) < .02, "y se vuelve a subir")
				await andar(i.to_global(Vector3(1.6, 0, 1.6)), 2.0, false)
				UI.responder = func(_t: String, _o: Array) -> int: return 1
				punto("Escalera").usar()
				await esperar(1.5)
				comprobar(n.dentro == null and absf(j.position.y) < .2, "la escalera también lleva a la calle")
				await Interior.entrar(n, d, "helipuerto", d.portal)
				await esperar(.5)
				await andar(i.to_global(Vector3(1.6, 0, 1.6)) if is_instance_valid(i) else a.global_position, 2.0, false)
			else:
				await esperar(1.0)
			comprobar(a.global_position.distance_to(abajo) < .05, "%s: el aparato no se mueve" % donde)
			j._subir_cercano()
			await esperar(.2)
			comprobar(j.coche == a and n.dentro == null, "%s: vuelves a subir" % donde)
			mando(1)
			await esperar(5.0)
			mando(0)
			comprobar(not a.en_tierra and a.global_position.y > abajo.y + 8.0 and a.dano < .05, "%s: despega (%.1f m)" % [donde, a.global_position.y - abajo.y])
	# contra el bloque de arriba del rascacielos se choca también de lado
	for d: Dictionary in n.puertas:
		if d.tipo == "edificio_e":
			a.global_position = d.q + Vector3(13, Interior.cubierta(d) + 4.0, 0)
			a.rotation.y = PI / 2
			a.en_tierra = false
			Juego.mover = Vector2(0, -.15)
			await esperar(4.0)
			Juego.mover = Vector2.ZERO
			comprobar(a.global_position.x - d.q.x > 7.0, "no atraviesa el bloque (%.1f)" % (a.global_position.x - d.q.x))
			break


## Con SALTAR en el borde uno se tira, también caminando o parado, y se libra lo que haya debajo.
func _tirarse() -> void:
	var j := n.jugador
	var d: Dictionary = n.puertas.filter(func(x: Dictionary) -> bool: return x.tipo == "edificio_e")[0]
	for que: String in ["azotea", "helipuerto"]:
		for camina: bool in [true, false]:
			await Interior.entrar(n, d, que, d.portal + (d.portal - d.q).normalized() * .9)
			await esperar(.5)
			var i := n.dentro as Interior
			var alto := j.position.y
			var dir := (i.global_basis * Vector3.LEFT).normalized()
			var lim := i._limite
			# lejos del borde, saltar es saltar
			j.trasladar(i.to_global(Vector3(-lim + 2.0 if que == "azotea" else 0.0, 0, 1.0)), j.piso)
			j.figura.rotation.y = atan2(-dir.x, -dir.z)
			espacio(true)
			await esperar(.1)
			espacio(false)
			await esperar(1.0)
			comprobar(not j.cae and absf(j.position.y - alto) < .05, "%s: lejos del borde no se tira" % que)
			j.trasladar(i.to_global(Vector3(-lim + .6, 0, 1.0)), j.piso)
			j.figura.rotation.y = atan2(-dir.x, -dir.z)
			j.camina = camina
			await esperar(1.5)
			comprobar(not j.cae, "%s: quieto en el borde no se cae" % que)
			espacio(true)
			await esperar(.1)
			espacio(false)
			comprobar(j.cae, "%s: SALTAR en el borde lo tira (caminando: %s)" % [que, camina])
			var t := 0.0
			while j.cae and t < 12.0:
				await get_tree().physics_frame
				t += 1.0 / 60.0
				var l: Vector3 = (j.global_position - d.q).rotated(Vector3.UP, -d.giro)
				if j.position.y < Interior.cubierta(d) - .5 and maxf(absf(l.x), absf(l.z)) < 7.7:
					comprobar(false, "%s: atraviesa el edificio" % que)
					break
			comprobar(not j.cae and t > 3.0, "%s: llega a la calle (%.1f s)" % [que, t])
			await esperar(2.0)
			comprobar(n.dentro == null and not Juego.bloqueado, "%s: despierta en la calle" % que)
			j.camina = false


## Perder el aparato no puede dejar la misión ni al jugador colgados.
func _perdidas() -> void:
	var j := n.jugador
	await esperar(1.0)
	var a := n.objetivo as Aeronave
	await montar(a)
	a.en_tierra = false
	a.global_position = Vector3(380, 1.0, 100)
	a.rapidez = 0.0
	mando(-1)
	await esperar(2.0)
	mando(0)
	comprobar(j.coche == null and j.nada, "al hundirse, el piloto queda nadando")
	await esperar(11.0)
	comprobar(is_instance_valid(n.objetivo) and n.objetivo is Aeronave and n.objetivo != a, "hay otro helicóptero y la misión sigue")
	a = n.objetivo
	j.trasladar(a.global_position + Vector3(4, 0, 0))
	await montar(a)
	a.en_tierra = false
	a.global_position = Vector3(0, 1.0, 560)
	mando(-1)
	await esperar(2.0)
	mando(0)
	comprobar(j.coche == null and j.global_position.z < 502.0 and n.libre(j.global_position), "fuera del límite, lo recogen y lo dejan en un muelle %s" % j.global_position)
	a = Aeronave.aparcar(n, "helicoptero", Vector3(-500, n.suelo(Vector3(-500, 0, 300)), 300), 0.0, Color.WHITE)
	await esperar(.2)
	j.coche = null
	j.trasladar(a.global_position + Vector3(2, 0, 0))
	await montar(a)
	comprobar(j.coche == a and not n.libre(a.global_position), "a los mandos, en una ladera sin salida (salida %s)" % a.salida())
	a.dano = 1.0
	a._roto = true
	j.bajar()
	await esperar(.3)
	comprobar(j.coche == null and n.libre(j.global_position), "averiado en la ladera, se puede salir %s" % j.global_position)


## Al volante, contra el cortado: cae, se destroza y se vuelve a empezar, con otro coche.
func _despenado() -> void:
	var j := n.jugador
	await esperar(.5)
	var c: Coche = get_tree().get_nodes_in_group("mio").filter(func(x: Coche) -> bool: return not x is Barco and not x is Aeronave)[0]
	# busca un borde de verdad por encima de la cascada
	var p := Vector3.INF
	var dir := Vector3.ZERO
	for x in range(-700, -560, 4):
		for z in range(-120, 60, 4):
			for k in 8:
				var d := Vector3.FORWARD.rotated(Vector3.UP, k * PI / 4)
				var q := Vector3(x, 0, z)
				if p == Vector3.INF and n.suelo(q) - n.suelo(q + d * 4.0) > 12.0 and absf(n.suelo(q) - n.suelo(q - d * 14.0)) < 1.5 and absf(n.suelo(q) - n.suelo(q - d * 7.0)) < 1.0:
					p = q - d * 14.0
					dir = d
	comprobar(p != Vector3.INF, "hay un cortado %s" % p)
	j.trasladar(c.global_position + c.global_basis.x * 2.0)
	await esperar(.1)
	j._subir_cercano()
	comprobar(j.coche == c, "al volante")
	c.global_position = Vector3(p.x, n.suelo(p), p.z)
	c.rotation = Vector3(0, atan2(-dir.x, -dir.z), 0)
	var alto := n.suelo(p)
	var dinero := Juego.dinero
	Juego.mover = Vector2(0, -1)
	var cayo := false
	var bajo := 0.0
	for k in 900:
		await get_tree().physics_frame
		cayo = cayo or c.cae
		bajo = maxf(bajo, alto - c.global_position.y)
		if j.coche == null:
			break
	Juego.mover = Vector2.ZERO
	comprobar(cayo and bajo > 10.0, "el coche cae %.1f m" % bajo)
	await esperar(3.0)
	if Juego.fase == "noche":
		return
	comprobar(j.coche == null and not Juego.bloqueado and absf(j.global_position.y) < .3 and j.figura.visible, "vuelves a empezar junto a la comisaría %s" % j.global_position)
	comprobar(Juego.dinero < dinero, "y pagas la factura (%d €)" % (dinero - Juego.dinero))
	comprobar(c.dano == 0.0 and not c.cae and c.global_position.distance_to(j.global_position) < 70.0 and c.ruedas[0].visible, "con un coche nuevo esperando")
	# los aparcados delante y detrás cambian con el azar: se apartan para medir solo si este coche anda
	for o: Coche in get_tree().get_nodes_in_group("coches"):
		if o != c and o.global_position.distance_to(c.global_position) < 20.0:
			o.global_position.y = -60.0
			o.set_physics_process(false)
	j.trasladar(c.global_position + c.global_basis.x * 2.0)
	await esperar(.1)
	j._subir_cercano()
	var sale := c.global_position
	Juego.mover = Vector2(0, -1)
	await esperar(1.0)
	Juego.mover = Vector2.ZERO
	comprobar(j.coche == c and c.rapidez > 2.0 and c.global_position.distance_to(sale) > 2.0, "que se conduce (%.1f m/s, %.1f m)" % [c.rapidez, c.global_position.distance_to(sale)])
	j.coche.rapidez = 0.0
	j.bajar()
	# a pie y corriendo, también
	j.trasladar(Vector3(p.x, 0, p.z) + dir * 6.0)
	for k in 240:
		j.guinada = atan2(-dir.x, -dir.z)
		j.aguante = 1.0
		Juego.mover = Vector2(0, -1)
		Juego.correr_fijo = true
		await get_tree().physics_frame
		if j.cae:
			break
	Juego.mover = Vector2.ZERO
	comprobar(j.cae, "corriendo, también se cae uno")
	await esperar(6.0)
	comprobar(not j.cae and not Juego.bloqueado, "y se vuelve a empezar")


## Se ve a quien conduce, y lo que no pasa de la cintura se salta; lo alto no se atraviesa.
func _salto() -> void:
	var j := n.jugador
	for x: Array in [["coche", n.centro(Ciudad.COMISARIA) + Vector3(9, 0, -23.2)]]:
		j.trasladar(x[1] + Vector3(0, 0, 2.6))
		await esperar(.1)
		j._subir_cercano()
		await esperar(.3)
		comprobar(j.coche != null and j.figura.visible and j.figura.asiento > 0.0 and j.figura.global_position.distance_to(j.coche.global_position) < 1.5, "se le ve sentado al volante")
		j.bajar()
		await esperar(.3)
		comprobar(j.coche == null and j.figura.asiento == 0.0 and j.figura.position.length() < .2, "y al bajar, de pie")
	for t: String in ["lancha", "velero", "yate"]:
		var b: Barco = null
		for o: Barco in get_tree().get_nodes_in_group("barcos"):
			if o.tipo == t and not o.policial and o.ruta.is_empty():
				b = o
		if b == null:
			b = Barco.botar(n, t, Vector3(330, 0, -60), 0.0)
			await esperar(.1)
		j.coche = b
		b.ocupar(j)
		await esperar(.3)
		comprobar(j.figura.visible and j.figura.global_position.distance_to(b.global_position) < 7.0, "se le ve a bordo: " + t)
		j.abandonar()
	var d: Dictionary = n.puertas.filter(func(p: Dictionary) -> bool: return p.tipo == "edificio_d")[0]
	await Interior.entrar(n, d, "azotea", d.portal)
	await esperar(.5)
	var i := n.dentro as Interior
	var lado := Vector3(4.3, 0, -6).normalized()      # perpendicular a la tubería
	# andando despacio no la cruza
	j.trasladar(i.to_global(Vector3(-1, 0, -.65) - lado * 1.6), i.position.y)
	j.camina = true
	for k in 90:
		_hacia_local(i, lado)
		await get_tree().physics_frame
	var p := i.to_local(j.global_position) - Vector3(-1, 0, -.65)
	comprobar(p.dot(lado) < -.3, "andando, la tubería para (%.2f)" % p.dot(lado))
	Input.action_press("subir")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("subir")
	var alto := 0.0
	for k in 60:
		_hacia_local(i, lado)
		alto = maxf(alto, j.figura.position.y)
		await get_tree().physics_frame
	p = i.to_local(j.global_position) - Vector3(-1, 0, -.65)
	comprobar(p.dot(lado) > .4 and alto > .6, "con SALTAR pasa por encima (%.2f, sube %.2f m)" % [p.dot(lado), alto])
	j.camina = false
	j.trasladar(i.to_global(Vector3(-1, 0, -.65) - lado * 1.6), i.position.y)
	for k in 90:
		_hacia_local(i, lado)
		await get_tree().physics_frame
	p = i.to_local(j.global_position) - Vector3(-1, 0, -.65)
	comprobar(p.dot(lado) > .4, "trotando la salta solo (%.2f)" % p.dot(lado))
	# cerrar un diálogo con Espacio no hace saltar, aunque se mantenga; al soltar y volver a pulsar, sí
	j.trasladar(i.to_global(Vector3(-1, 0, 5.5)), i.position.y)
	Juego.mover = Vector2.ZERO
	await esperar(1.0)
	UI.automatico = false
	for k in 2:
		UI.decir("", "Prueba.", [])
		await esperar(1.0)
		espacio(true)
		if k == 0:
			espacio(false)      # pulsación más corta que un fotograma
		alto = 0.0
		for q in 40:
			await get_tree().physics_frame
			alto = maxf(alto, j.salto)
		comprobar(not UI.en_dialogo and alto == 0.0, "cerrar el diálogo con Espacio no salta (%s)" % ["toque", "mantenido"][k])
	espacio(false)
	await esperar(.2)
	espacio(true)
	for q in 10:
		await get_tree().physics_frame
		alto = maxf(alto, j.salto)
	espacio(false)
	comprobar(alto > 0.0, "y después Espacio vuelve a saltar")
	UI.automatico = true
	await esperar(1.0)
	# la máquina de 1,8 m no se salta
	j.trasladar(i.to_global(Vector3(5.2, 0, 2)), i.position.y)
	Input.action_press("subir")
	for k in 90:
		_hacia_local(i, Vector3(-1, 0, 0))
		await get_tree().physics_frame
	Input.action_release("subir")
	p = i.to_local(j.global_position)
	comprobar(p.x > 4.2, "lo alto no se atraviesa (%.2f)" % p.x)
	Juego.mover = Vector2.ZERO


func espacio(baja: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_SPACE
	e.physical_keycode = KEY_SPACE
	e.pressed = baja
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _hacia_local(i: Node3D, d: Vector3) -> void:
	var v := i.global_basis * d
	n.jugador.guinada = atan2(-v.x, -v.z)
	Juego.mover = Vector2(0, -1)


# --- misiones de lo nuevo (0.7) ---
func _ladron_playa() -> void:
	var j := n.jugador
	await esperar(.5)
	j.trasladar(Vector3(772, 0, 4))
	await esperar(.5)
	var visto: Npc = null
	for k in 60 * 40:
		for x: Npc in get_tree().get_nodes_in_group("npcs"):
			if x.figura.agachado > .5 and x.global_position.x > 766.0:
				visto = x
		if visto:
			break
		await get_tree().physics_frame
	comprobar(visto != null, "se ve a uno agacharse junto a las toallas")
	for k in 200:
		if Juego.dinero > 2000:
			break
		for p: Punto in get_tree().get_nodes_in_group("puntos"):
			if p.texto == "Detener" and p.get_parent() == visto and not p.is_queued_for_deletion():
				j.trasladar(visto.global_position + Vector3(-1, 0, 0))
				await esperar(.05)
				if is_instance_valid(p):
					p.usar()
				break
		await esperar(.2)
	comprobar(Juego.dinero > 2000, "ladrón de la playa detenido (%d €)" % Juego.dinero)


func _contrabando() -> void:
	var j := n.jugador
	await esperar(.5)
	var b: Barco = null
	var malos: Barco = null
	for x: Barco in get_tree().get_nodes_in_group("barcos"):
		if x.policial:
			b = x
		elif x.ruta.size() == 5:
			malos = x
	j.trasladar(Vector3(290, 0, 58))
	j.coche = b
	b.ocupar(j)
	j.forma.disabled = true
	await esperar(.5)
	# se tira al agua a media misión y la lancha se queda lejos: le mandan volver y se la acercan
	b.global_position = Vector3(380, Costa.MAR, -150)
	await esperar(.3)
	j.bajar()
	await esperar(.5)
	comprobar(j.nada and j.coche == null, "se baja en alta mar y nada")
	comprobar(n.posicion_objetivo().distance_to(b.global_position) < 6.0, "el objetivo pasa a ser la lancha")
	b.global_position = Vector3(380, Costa.MAR, -210)
	await esperar(7.0)
	comprobar(b.global_position.distance_to(j.global_position) < 16.0, "se la acercan (%.0f m)" % b.global_position.distance_to(j.global_position))
	for k in 60 * 8:
		if j.coche_cercano() == b:
			break
		await andar(b.global_position, .1)
	j._subir_cercano()
	await esperar(.5)
	comprobar(j.coche == b and n.posicion_objetivo().distance_to(malos.global_position) < 8.0, "vuelve a subir y sigue la misión")
	b.global_position = malos.global_position + Vector3(-45, 0, 0)
	await esperar(2.0)
	comprobar(malos.rapidez > 8.0, "huyen al verte (%.1f m/s)" % malos.rapidez)
	var t := 0.0
	while not malos.ruta.is_empty() and t < 90.0:      # se pilota de verdad: rumbo a ellos y gas
		var d := b.to_local(malos.global_position)
		Juego.mover = Vector2(clampf(d.x / 12.0, -1, 1) if d.z < 0.0 else signf(d.x), -1.0 if d.length() > 7.0 else -.4)
		await get_tree().physics_frame
		t += 1.0 / 60.0
	comprobar(malos.ruta.is_empty(), "se les alcanza pilotando (%.0f s)" % t)
	t = 0.0
	while Juego.dinero <= 2000 and t < 120.0:
		var o: Variant = n.posicion_objetivo()
		var d: Vector3 = b.to_local(o) if o != Vector3.INF else Vector3.ZERO
		Juego.mover = Vector2(clampf(d.x / 8.0, -1, 1) if d.z < 0.0 else signf(d.x), -.45)
		await get_tree().physics_frame
		t += 1.0 / 60.0
	Juego.mover = Vector2.ZERO
	comprobar(Juego.dinero > 2000, "fardos recogidos y servicio cobrado (%d €)" % Juego.dinero)


func _tejado() -> void:
	var j := n.jugador
	await esperar(.5)
	var portal: Vector3 = n.objetivo
	var d: Dictionary = n.puertas.filter(func(x: Dictionary) -> bool: return x.has("portal") and x.portal.distance_to(portal) < 1.0)[0]
	await Interior.entrar(n, d, "azotea", d.portal)
	await esperar(1.0)
	var l: Npc = null
	for x: Npc in get_tree().get_nodes_in_group("npcs"):
		if x.has_meta("rival"):
			l = x
	comprobar(l != null and absf(l.global_position.y - j.global_position.y) < .2, "el ladrón está en la azotea")
	var p0 := l.global_position
	var seg := 0.0
	while Juego.dinero <= 2000 and seg < 60.0:
		if is_instance_valid(l):
			await andar(l.global_position, .2)
			await esperar(.05)
			if is_instance_valid(l) and l.global_position.distance_to(p0) > 5.0 and seg < 1000.0:
				p0 = Vector3.INF
			var q := punto("Detener")
			if q and p0 == Vector3.INF and j.objetivo_accion == q:
				q.usar()
		else:
			await esperar(.25)
		seg += .25
	comprobar(p0 == Vector3.INF, "echa a correr por el tejado")
	comprobar(Juego.dinero > 2000 and not j.cae, "se le alcanza corriendo y saltando (%.0f s, %d €)" % [seg, Juego.dinero])


func _busqueda() -> void:
	var j := n.jugador
	await esperar(1.0)
	var a := n.objetivo as Aeronave
	comprobar(a != null, "señala un aparato")
	# sin nada que vuele en todo el aeropuerto, traen otro helicóptero
	for x: Aeronave in get_tree().get_nodes_in_group("aeronaves"):
		if x.tipo != "avion":
			x._estrellarse()
	await esperar(8.0)
	a = n.objetivo as Aeronave if is_instance_valid(n.objetivo) else null
	comprobar(a != null and a.tipo == "helicoptero" and a.is_in_group("aeronaves") and a.dano == 0.0, "si se pierden todos, hay otro esperando")
	if a == null:
		return
	# de una zona a la siguiente se puede pasar sin querer por la tercera: se apunta cada una según la señalan
	var zonas := {}
	var apuntar := func() -> void:
		if n.objetivo_texto.begins_with("Sobrevuela") and n.objetivo is Vector3:
			var lejos := Vector2(a.global_position.x - n.objetivo.x, a.global_position.z - n.objetivo.z).length()
			zonas[n.objetivo] = minf(zonas.get(n.objetivo, INF), lejos)
	get_tree().physics_frame.connect(apuntar)
	await montar(a)
	mando(1)
	await esperar(8.0)
	mando(0)
	for k in 3:
		await esperar(.3)
		if not n.objetivo_texto.begins_with("Sobrevuela"):
			break
		var z: Vector3 = n.objetivo
		await pilotar(a, Vector3(z.x, 0, z.z), 70.0, 90.0, 20.0)
	get_tree().physics_frame.disconnect(apuntar)
	comprobar(zonas.size() == 3, "señala tres zonas distintas (%d)" % zonas.size())
	for z: Vector3 in zonas:
		comprobar(z.x < -258.0 and zonas[z] < 80.0, "zona %s en el valle y sobrevolada (a %.0f m)" % [z, zonas[z]])
	comprobar(n.objetivo_texto.begins_with("Vuelve"), "encuentra la avioneta (%s)" % n.objetivo_texto)
	await pilotar(a, Vector3(205, 0, 320), 80.0, 120.0, 6.0)
	await bajar_del_todo(a)
	await esperar(1.0)
	comprobar(Juego.dinero > 2000, "servicio cobrado (%d €)" % Juego.dinero)


func _empujon() -> void:
	var noche := n as Noche
	var j := n.jugador
	await esperar(.5)
	var o := noche.objetivo_npc
	comprobar(noche.modo == "azotea" and o.global_position.y > 8.0, "está en una azotea (%.0f m)" % o.global_position.y)
	var portal: Vector3 = n.objetivo
	var d: Dictionary = n.puertas.filter(func(x: Dictionary) -> bool: return x.has("portal") and x.portal.distance_to(portal) < 1.0)[0]
	await Interior.entrar(n, d, "azotea", d.portal)
	var p0 := o.global_position
	await esperar(10.0)
	comprobar(o.global_position.distance_to(p0) > 2.0 and absf(o.global_position.y - p0.y) < .1, "pasea por el borde")
	o.alcance = .1
	# algo que mirar en la calle, a cada lado: va hacia allí, pero no atraviesa el pretil
	var i := n.dentro as Interior
	var peor := 0.0
	var corre := 0.0
	for v: Vector3 in [Vector3(20, 0, 0), Vector3(0, 0, 20), Vector3(-20, 0, 3), Vector3(3, 0, -20)]:
		o.investigar(i.to_global(v))
		var antes := o.global_position
		for k in 360:
			await get_tree().physics_frame
			var l := i.to_local(o.global_position)
			peor = maxf(peor, maxf(absf(l.x), absf(l.z)))
		corre = maxf(corre, o.global_position.distance_to(antes))
		o.investiga = Vector3.INF
		o.espera = 0.0
	comprobar(peor < 6.9 and corre > 2.0, "al sospechar se mueve %.1f m y no sale de la azotea (%.2f; pretil a 7)" % [corre, peor])
	var q: Punto = null
	for k in 120:
		j.trasladar(o.global_position - o.frente() * 1.0, j.piso)
		await esperar(.1)
		q = punto("Empujarlo")
		if q:
			break
	comprobar(q != null, "se le puede empujar por la espalda")
	if q:
		q.usar()
		await esperar(3.5)
		comprobar(noche.resuelto and o.global_position.y < .5, "cae a la calle (%.1f m)" % o.global_position.y)
		comprobar(noche.i_exp in Juego.victimas, "cuenta como objetivo")
		Juego.pistas.erase("cuerpo")
		for v: Npc in get_tree().get_nodes_in_group("vigilantes"):
			if v.policial:
				v.global_position = o.global_position + Vector3(0, -o.global_position.y, 3)
				v.rotation = Vector3.ZERO
				v.quieto = true
				break
		await esperar(1.5)
		comprobar(not noche.hallado and "cuerpo" not in Juego.pistas, "una patrulla al lado no lo toma por un crimen")


func _arena() -> void:
	var noche := n as Noche
	var j := n.jugador
	await esperar(.5)
	var o := noche.objetivo_npc
	comprobar(noche.modo == "playa" and o.global_position.x > 766.0, "pasea por la playa")
	comprobar(n.camino(n.frente_casa(), o.global_position).size() > 50, "se llega andando desde casa")
	var p0 := o.global_position
	await esperar(8.0)
	comprobar(o.global_position.distance_to(p0) > 4.0, "se mueve")
	for v: Npc in get_tree().get_nodes_in_group("vigilantes"):
		v.alcance = .1
	j.trasladar(o.global_position - o.frente() * 1.0)
	await esperar(.1)
	var q := punto("Atacar por la espalda")
	comprobar(q != null, "puede atacar")
	q.usar()
	await esperar(1.5)
	punto("Cargar el cuerpo").usar()
	await esperar(.5)
	j.trasladar(Vector3(776, 0, 94))
	await esperar(.2)
	q = punto("Enterrarlo en la arena")
	comprobar(q != null, "se puede enterrar en la arena")
	if q:
		q.usar()
		await esperar(.3)
		comprobar(noche.resuelto, "enterrado")


## Nadando: la cabeza fuera, el cuerpo dentro y la cámara siempre por encima del agua. Y a bordo, igual.
func _flota() -> void:
	var j := n.jugador
	var hueso := func(b: String) -> float:
		return (j.figura.esq.global_transform * j.figura.esq.get_bone_global_pose(j.figura.h[b])).origin.y
	j.trasladar(Vector3(400, -2, -150))
	for que: String in ["quieto", "nadando", "deprisa"]:
		Juego.mover = Vector2.ZERO if que == "quieto" else Vector2(0, -1)
		Juego.correr_fijo = que == "deprisa"
		j.guinada = 0.0
		await esperar(2.5)
		j.cabeceo = .35      # mirando todo lo arriba que se puede
		var bajo := INF
		for k in 120:
			await get_tree().process_frame
			bajo = minf(bajo, j.camara.global_position.y)
		comprobar(bajo > Costa.MAR + .2, "%s: la cámara no baja del agua (%.2f)" % [que, bajo])
		comprobar(hueso.call("Head") > -.15 and hueso.call("Head") < .4 and hueso.call("Pelvis") < 0.0, "%s: cabeza %.2f, cadera %.2f" % [que, hueso.call("Head"), hueso.call("Pelvis")])
		comprobar(j._ondas.visible, "%s: hace ondas" % que)
	Juego.mover = Vector2.ZERO
	Juego.correr_fijo = false
	j.trasladar(Vector3(10, 0, -23))
	await esperar(2.0)
	comprobar(not j._ondas.visible, "en tierra no hay ondas")
	for t: String in ["lancha", "velero", "yate"]:
		n.amarrar(t)
		for b: Node in get_tree().get_nodes_in_group("mio"):
			if b is Barco and b.tipo == t:
				j.trasladar(Vector3(b.global_position.x, .5, 57.0 + signf(b.global_position.z - 57.0) * .8))
				j._subir_cercano()
				await esperar(3.0)
				j.cabeceo = .35
				await esperar(1.0)
				comprobar(j.coche != null and j.camara.global_position.y > Costa.MAR + .2, "%s: la cámara no baja del agua (%.2f)" % [t, j.camara.global_position.y])
				j.abandonar()
				break


## Hasta tener a Nico delante, como lo haría cualquiera: la dueña, tres vecinos y el parque.
func _hasta_nico() -> void:
	var j := n.jugador
	await esperar(1.0)
	comprobar(Director.puntuar("granvia", false) > 0.0, "el caso puede salir el segundo día")
	comprobar(not GranVia.cafe(n).is_empty() and not GranVia.cafe(n).abre, "el café está cerrado")
	for k in 5:
		var q: Punto = null
		for t in 200:
			q = punto(["Hablar con Remedios", "Preguntar por el café", "Preguntar por el café", "Preguntar por el café", "Hablar con Nico"][k])
			if q:
				break
			# los puntos lejanos no están disponibles: se va a donde señala el objetivo
			if is_instance_valid(n.objetivo) or n.posicion_objetivo() != Vector3.INF:
				j.trasladar(n.posicion_objetivo() + Vector3(0, 0, 1.6))
			await esperar(.1)
		comprobar(q != null, "paso %d: %s" % [k + 1, q.texto if q else "nadie"])
		if q == null:
			return
		q.usado.emit()
		await esperar(.4)


func _final_gv(como: String) -> void:
	for k in 100:
		if n.fin_turno:
			break
		await esperar(.1)
	comprobar(n.fin_turno, "el servicio termina")
	comprobar(GranVia.trato() == como, "acaba en «%s» (%s)" % [como, GranVia.trato()])
	comprobar(Director.puntuar("granvia", false) == 0.0, "no se repite")
	var v := Director.cargar(JSON.parse_string(JSON.stringify(Juego.historias)))
	comprobar(v.get("granvia", {}).get("trato") == como and v.granvia.dia == Juego.dia, "se guarda")
	comprobar(get_tree().get_nodes_in_group("historias").filter(func(x: Node) -> bool: return x is Npc and x.vecino >= 0).is_empty(), "los testigos vuelven a lo suyo")


func _gv_detener() -> void:
	await _hasta_nico()
	await _final_gv("detenido")
	comprobar(Noche.disponible(GranVia.i_galvez()), "Gálvez sigue suelto de noche")


func _gv_soltar() -> void:
	await _hasta_nico()
	await _final_gv("suelto")
	comprobar(GranVia.i_galvez() in Juego.soplos, "hay soplo sobre Gálvez")


func _gv_seguir() -> void:
	await _hasta_nico()
	var j := n.jugador
	var nico: Npc
	for x in n.get_children():
		if x is Npc and x.nombre == "Nico":
			nico = x
	comprobar(nico != null, "Nico sigue ahí")
	var q: Punto
	var t := 0
	while t < 1500 and not n.fin_turno:
		t += 1
		q = null
		for x in n.get_children():
			if x is Npc and x.nombre == GranVia.GALVEZ:
				for h in x.get_children():
					if h is Punto and h.texto == "Detener a Gálvez":
						q = h
		if q:
			break
		if is_instance_valid(nico) and j.global_position.distance_to(nico.global_position) > 20.0:
			var r := n.camino(j.global_position, nico.global_position)
			for p in r:
				if p.distance_to(j.global_position) > 2.0:
					await andar(p, .2)
					break
		await esperar(.05)
	comprobar(q != null, "la entrega se ve de lejos (%d vueltas)" % t)
	if q:
		j.trasladar(q.global_position + Vector3(0, 0, 1.5))
		await esperar(.1)
		q.usado.emit()
	await _final_gv("galvez")
	comprobar(not Noche.disponible(GranVia.i_galvez()), "de noche ya no está en la calle")
	comprobar(int(Juego.confianza.get("Gran Vía", 0)) >= 2, "Gran Vía se fía más")


## El día suelto: no guarda, se hace de noche desde el café y vuelve al menú con el balance.
func _velada() -> void:
	comprobar(Juego.vitrina and Juego.repaso, "va aparte de la partida")
	await _hasta_nico()
	await _final_gv("detenido")
	comprobar(punto("Esperar a que anochezca") != null or n.posicion_objetivo() != Vector3.INF, "se puede esperar a la noche")
	for como: String in GranVia.TRATOS:
		Juego.victimas = [0]
		Juego.soplos.clear()
		GranVia.cerrar(como)
		n.queue_free()
		await esperar(.2)
		UI.responder = func(_t: String, _o: Array) -> int: return 1
		n = load("res://scripts/noche.gd").new()
		add_child(n)
		await esperar(.6)
		comprobar(GranVia.cafe(n).abre == (como == "galvez"), como + ": el café está " + ("abierto" if como == "galvez" else "cerrado"))
		n.jugador.trasladar(GranVia.cafe(n).tienda + Vector3(1.4, 0, GranVia._fuera(GranVia.cafe(n)) * 1.6))
		await esperar(.3)
		var q := punto("Hablar con Nico" if como == "suelto" else "Hablar con Remedios")
		comprobar(q != null, como + ": hay quien lo cuente")
		if q:
			q.usado.emit()
		await esperar(.6)
		comprobar((GranVia.i_galvez() in Juego.soplos) == (como != "galvez"), como + ": el soplo llega solo si Gálvez sigue suelto")
		comprobar(get_tree().get_nodes_in_group("puntos").any(func(x: Punto) -> bool: return x.texto == "Irte a casa"), como + ": se puede acabar la noche en paz")
		var b := GranVia.balance()
		comprobar(b.size() >= 2 and b.all(func(x: Variant) -> bool: return x is String and "%" not in x), como + ": balance de %d líneas" % b.size())
	# y si se elige ir a por él, el objetivo es él y no el café
	Juego.victimas = [0]
	GranVia.cerrar("escapa")
	n.queue_free()
	await esperar(.2)
	UI.responder = func(_t: String, _o: Array) -> int: return 0
	n = load("res://scripts/noche.gd").new()
	add_child(n)
	await esperar(.6)
	n.jugador.trasladar(GranVia.cafe(n).tienda + Vector3(1.4, 0, GranVia._fuera(GranVia.cafe(n)) * 1.6))
	await esperar(.3)
	var r := punto("Hablar con Remedios")
	comprobar(r != null, "escapa: Remedios está en la puerta")
	if r:
		r.usado.emit()
	await esperar(1.5)
	comprobar(is_instance_valid(n.objetivo_npc) and n.objetivo == n.objetivo_npc, "ir a por él: la marca señala a Gálvez")
	# por la mañana
	for como: String in GranVia.TRATOS:
		GranVia.cerrar(como)
		for muerto in [false, true]:
			if muerto and como != "galvez":
				Juego.victimas.append(GranVia.i_galvez())
			await GranVia._de_dia(como)
			Juego.victimas.erase(GranVia.i_galvez())


## La calle no parece llena de gemelos, ni al empezar ni después de moverse por la ciudad.
func _variedad() -> void:
	for b: Vector2i in [Vector2i(4, 5), Vector2i(2, 3), Vector2i(5, 2)]:
		n.jugador.trasladar(Ciudad.centro(b) + Vector3(-12, 0, 19.5))
		await esperar(12.0)
		var v := n.peatones.filter(func(x: Variant) -> bool: return is_instance_valid(x) and x.global_position.distance_to(n.jugador.global_position) < 60.0)
		var aspectos := {}
		var juntos := 0
		for x: Npc in v:
			aspectos[x.look] = true
			for y: Npc in v:
				juntos += int(x != y and x.look == y.look and x.global_position.distance_to(y.global_position) < 20.0)
			comprobar(x.figura.mujer == (Figura.ROPAS.calle[x.look] in Figura.MUJERES), "el aspecto %d es el que lleva" % x.look)
		print("  ", v.size(), " personas cerca, ", aspectos.size(), " aspectos")
		comprobar(v.size() >= 5 and aspectos.size() >= v.size() * .6, "variedad en %s" % b)
		comprobar(juntos <= 2, "%s: no hay iguales juntos (%d)" % [b, juntos])


func _sucesos() -> void:
	var s: Sucesos = n.sucesos
	var j := n.jugador
	j.trasladar(Ciudad.centro(Vector2i(4, 5)) + Vector3(-12, 0, 19.5))
	await esperar(.5)
	var textos := {"tiron": ["Agarrarlo"], "desmayo": ["Atender"], "cartera": ["Recoger la cartera", "Devolver la cartera"], "discusion": ["Meterte en la discusión"]}
	for r in 3:
		for que: String in Sucesos.TIPOS:
			UI.responder = func(_t: String, _o: Array) -> int: return r
			var antes := Juego.hechos.size()
			s.lanzar(que)
			await esperar(.3)
			comprobar(s.ahora == que, "%s: empieza" % que)
			for t: String in textos[que]:
				if que == "cartera" and t.begins_with("Devolver") and r != 0:
					continue
				var q: Punto = null
				for x: Punto in get_tree().get_nodes_in_group("puntos"):
					if x.texto.begins_with(t) and not x.is_queued_for_deletion():
						q = x
				comprobar(q != null, "%s: se puede %s" % [que, t.to_lower()])
				if q:
					# el del tirón va corriendo: puede rozar la casilla de al lado de un banco
					var c := n.celda_libre(q.global_position, 2)
					var a := n.celda(q.global_position)
					comprobar(n.libre(q.global_position) or que == "tiron" and maxi(absi(c.x - a.x), absi(c.y - a.y)) == 1, "%s: en sitio libre" % que)
					q.usado.emit()
				await esperar(.4)
			comprobar(s.ahora == "", "%s: termina" % que)
			if que != "discusion" and not (que == "cartera" and r > 0):
				comprobar(Juego.hechos.size() > antes, "%s: se sabe en la calle" % que)
	# si no haces nada, tampoco se queda colgado
	for que: String in Sucesos.TIPOS:
		s.lanzar(que)
		for k in 120:
			if s.ahora == "":
				break
			await esperar(1.0)
		comprobar(s.ahora == "", "%s: se acaba solo" % que)
	comprobar(get_tree().get_nodes_in_group("historias").is_empty(), "no quedan marcas en el mapa")
	var vistos := {}
	for k in 300:
		vistos[s.elegir()] = true
	comprobar(vistos.size() == 4, "salen los cuatro")
	for x in n.get_children():
		if x is Npc and x.vecino >= 0:
			comprobar(not x.quieto, "%s vuelve a andar" % Padron.todos()[x.vecino].nombre)
	# todas las voces de cada frase, no solo las que hayan salido
	for l: Array in Sucesos.MAREO + Sucesos.MONEDERO + GranVia.PISTAS[0] + GranVia.PISTAS[1] + GranVia.PISTAS[2]:
		Sonido.hablar(l[0], [l[1]])


## Los cuerpos caen por su peso: acaban en el suelo, enteros, y quien solo estaba aturdido se levanta.
func _desplomes() -> void:
	var j := n.jugador
	var aqui := Vector3(28, 0, 8)
	j.trasladar(aqui)
	await esperar(.3)
	for caso: Array in [["golpe", Vector3(0, .5, -3)], ["coche", Vector3(7, 2.5, 0)], ["sin fuerzas", Vector3.ZERO]]:
		var m := Npc.crear(n, "calle", aqui + Vector3(0, 0, -4), 501 + str(caso[0]).length())
		await esperar(.3)
		var largos := _huesos(m.figura)
		m.golpe = caso[1]
		m._caer(caso[0] == "golpe")
		comprobar(m.figura.desplome != null, "%s: cae por su peso" % caso[0])
		var d := m.figura.desplome
		await esperar(4.0)
		comprobar(d.fin, "%s: se queda quieto" % caso[0])
		var alto := -INF
		var bajo := INF
		for h: String in Desplome.PUNTOS:
			var y := (m.figura.esq.global_transform * m.figura._global(h).origin).y - n.suelo(m.global_position)
			alto = maxf(alto, y)
			bajo = minf(bajo, y)
		comprobar(alto < .62 and bajo > -.1, "%s: tendido en el suelo (de %.2f a %.2f m)" % [caso[0], bajo, alto])
		var peor := 0.0
		var ahora := _huesos(m.figura)
		for k in largos.size():
			peor = maxf(peor, absf(ahora[k] - largos[k]))
		comprobar(peor < .01, "%s: los huesos no se estiran (%.3f m)" % [caso[0], peor])
		var cadera := m.figura.esq.global_transform * m.figura._global("Pelvis").origin
		comprobar(Vector2(cadera.x - m.global_position.x, cadera.z - m.global_position.z).length() < .3, "%s: el personaje está donde su cuerpo" % caso[0])
		if caso[0] == "golpe":
			m.ko = 1.4
			await esperar(1.7)
			comprobar(m.ko <= 0.0 and m.figura.desplome == null and not m.figura.cerrados, "se levanta")
			await esperar(.6)
			var cabeza := (m.figura.esq.global_transform * m.figura._global("Head").origin).y - m.global_position.y
			comprobar(cabeza > 1.35, "queda de pie (cabeza a %.2f m)" % cabeza)
		else:
			m.morir()
			comprobar(m.figura.desplome != null, "si muere en el suelo, no vuelve a caerse")
			j.coger(m)
			await esperar(.1)
			comprobar(m.figura.desplome == null, "se le puede cargar")
			j.soltar_cuerpo()
		m.queue_free()
		await esperar(.1)
	comprobar(Desplome.activos == 0, "no queda ninguno calculándose (%d)" % Desplome.activos)
	# el mar no se acelera al cambiar el tiempo
	var c := n.clima
	c.cambiar("tormenta", true)
	await esperar(.2)
	var antes := c.racha
	c.cambiar("despejado", true)
	await esperar(1.0)
	comprobar(c.racha - antes < 1.3, "las olas no dan saltos al cambiar el viento (%.2f)" % (c.racha - antes))


func _huesos(f: Figura) -> Array:
	return Desplome.HUESOS.slice(13).map(func(h: Array) -> float: return f._global(Desplome.PUNTOS[h[0]]).origin.distance_to(f._global(Desplome.PUNTOS[h[1]]).origin))


# --- Encargos: los juega de principio a fin, yendo a cada sitio al que manda el objetivo ---

func _respuesta_encargo(t: String, ops: Array) -> int:
	if t == "En su documento pone":      # lo que no cuadra con lo que han dicho
		return 1 if UI.ultimo_detalle.contains("1979") or UI.ultimo_detalle.contains("Casablanca") or UI.ultimo_detalle.contains("dentista") else 0
	return 0


func _encargo() -> void:
	var j := n.jugador
	var id := Juego.servicio_forzado
	var vistos := {}
	var quieto := 0.0
	var volvio := not id in ["silencio", "impago"]
	await esperar(.5)
	for paso in 900:
		await esperar(.2)
		if Juego.servicios.has(id) and Juego.dinero != 2000:
			break
		if Juego.bloqueado:
			continue
		j.salud = 1.0
		vistos[n.objetivo_texto] = true
		if not volvio and n.dentro and n.objetivo is Npc:      # se va a media misión y vuelve: tiene que poder seguir
			volvio = true
			var d0: Dictionary = n.dentro.dato
			var sitio: String = n.dentro.sitio
			var puerta: Vector3 = d0.portal if sitio == "atico" else d0.tienda
			await n.dentro.salir()
			await esperar(2.0)
			j.trasladar(puerta)
			await esperar(.3)
			comprobar(j.objetivo_accion != null, "al volver, la puerta se puede abrir (%s)" % (j.objetivo_accion.texto if j.objetivo_accion else "nada"))
			await Interior.entrar(n, d0, sitio, puerta)
			await esperar(.5)
			comprobar(n.dentro != null and is_instance_valid(n.objetivo) and absf(n.objetivo.global_position.y - j.piso) < 1.0, "y sigue ahí")
		var hecho := false
		if j.coche is Barco and id == "deriva":
			var b: Barco = j.coche
			var v: Vector3 = n.posicion_objetivo()
			var d := v - b.global_position
			d.y = 0.0
			if d.length() > 9.0:
				b.global_position += d.normalized() * minf(d.length() - 8.0, 3.0)
				b.rotation.y = atan2(-d.x, -d.z)
			continue
		if id == "deriva" and n.objetivo is Barco and j.coche == null:
			for b: Node in get_tree().get_nodes_in_group("coches"):
				if b is Barco and b.has_meta("cerrado"):
					j.trasladar(b.global_position + Vector3(1.5, 0, 0))
					j._subir_cercano()
					comprobar(j.coche == null, "al velero a la deriva no se sube")
			j.trasladar(Vector3(625.6, 0, 176))
			j._subir_cercano()
			continue
		for q: Punto in get_tree().get_nodes_in_group("encargo"):
			if q.is_queued_for_deletion() or q.texto == "Pedir el pasaporte" and q.get_parent() != n.objetivo and n.objetivo is Npc:
				continue
			if n.dentro and not n.dentro is Terminal and q.global_position.y > -50.0 and not n.dentro.is_ancestor_of(q) and q.global_position.distance_to(j.global_position) > 60.0:
				continue
			if not q.get_parent() is Npc and n.dentro == null:
				comprobar(n.camino(n.frente_casa(), q.global_position).size() > 1 or id in ["pista", "socorro"], "se llega andando a «%s»" % q.texto)
			if id == "socorro":
				j.trasladar(Vector3(q.global_position.x - 1.5, -1.3, q.global_position.z))
				await esperar(.3)
				comprobar(j.nada, "el bañista está donde cubre")
			else:
				j.trasladar(q.global_position + Vector3(0, 30.0, 1.2), j.piso if n.dentro else NAN)      # desde arriba: cae sobre el tablero, no bajo el puente
			await esperar(.15)
			if is_instance_valid(q) and not q.is_queued_for_deletion():
				comprobar(q.disponible(j) or q.get_parent() is Npc and (q.get_parent() as Npc).huye, "«%s» se puede pulsar" % q.texto)
				if not (q.get_parent() is Npc and (q.get_parent() as Npc).huye):
					comprobar(j.objetivo_accion == q, "«%s» queda a mano (%s, jugador %s, a mano %s)" % [q.texto, q.global_position, j.global_position, j.objetivo_accion.texto if j.objetivo_accion else "nada"])
				q.usar()
			hecho = true
			break
		if hecho:
			continue
		if id == "socorro" and n.objetivo is Vector3:
			await andar(n.objetivo, 1.0)
			continue
		var o := n.posicion_objetivo()
		if n.dentro and not n.dentro is Terminal:
			quieto += .2
			if quieto > 1.5:
				quieto = 0.0
				n.dentro.salir()
				await esperar(1.0)
			continue
		for d in n.puertas:
			if d.tienda.is_equal_approx(o) or d.portal.is_equal_approx(o):
				j.trasladar(o)
				await Interior.entrar(n, d, "local" if d.tienda.is_equal_approx(o) else "atico", o)
				hecho = true
				break
		if not hecho and o != Vector3.INF and n.dentro == null:
			if o.is_equal_approx(Aeropuerto.TERMINAL + Vector3(-24, 0, -9.6)):
				var q := punto("Entrar en la terminal")
				if q == null:
					j.trasladar(o)
				else:
					q.usar()
				await esperar(1.5)
			else:
				j.trasladar(o + Vector3(0, 0, 1.0))
	print("  pasos: ", vistos.keys())
	comprobar(Juego.dinero > 2000 or id == "desahucio" and Juego.dinero != 2000, "termina y se cobra (%d €) · extra %d" % [Juego.dinero - 2000, n.get("extra")])
	if Juego.dinero == 2000:
		print("  se queda en: ", n.objetivo_texto, " ", n.posicion_objetivo(), " jugador ", j.global_position, " bloqueado ", Juego.bloqueado, " ", UI.historial.slice(-3))


func _caceria() -> void:
	var noche := n as Noche
	var j := n.jugador
	await esperar(.5)
	var o := noche.objetivo_npc
	var modo := noche.modo
	comprobar(modo in Cacerias.MODOS, "toca «%s»" % modo)
	for v: Npc in get_tree().get_nodes_in_group("vigilantes"):
		v.alcance = .1
	if modo == "megafonia":
		comprobar(not o.visible and noche.encerrado and o.global_position.y < -20.0, "está dentro de la terminal, no invisible en la calle")
		comprobar(n.camino(n.frente_casa(), punto("Llamar a información").global_position).size() > 20, "se llega a la cabina")
		punto("Llamar a información").usar()
		await esperar(7.0)
		comprobar(o.visible and not noche.encerrado, "sale al llamarlo")
		await esperar(14.0)
		comprobar(o.global_position.x > 42.0, "se va al lado oscuro (%.0f, %.0f)" % [o.global_position.x, o.global_position.z])
	elif modo == "taxi":
		var c := Coche.crear(n, o.global_position + Vector3(0, 0, 4.5), PI / 2, 1)
		j.trasladar(c.global_position + Vector3(0, 0, 2.2))
		j._subir_cercano()
		comprobar(j.coche == c, "al volante")
		await esperar(1.5)
		comprobar(not o.visible, "sube al coche")
		var q: Array = n.calzada(Noche.BOSQUE)
		c.global_position = q[0]
		await esperar(1.5)
		comprobar(o.visible and o.global_position.distance_to(c.global_position) < 8.0 and n.libre(o.global_position), "se baja en el pinar, junto al coche (%s; coche %s; libre %s)" % [o.global_position, c.global_position, n.libre(o.global_position)])
		j.bajar()
		await esperar(.3)
		comprobar(j.coche == null, "tú también te bajas")
	else:
		if modo != "cascada":
			comprobar(n.camino(n.frente_casa(), o.global_position).size() > 20, "se llega andando desde casa")
		var p0 := o.global_position
		var lejos := 0.0
		var agachado := false
		for k in 120:
			await esperar(.2)
			lejos = maxf(lejos, o.global_position.distance_to(p0))
			agachado = agachado or o.quieto
			comprobar(absf(o.global_position.y - n.suelo(o.global_position + Vector3(0, .5, 0))) < 1.0, "pisa el suelo") if k % 40 == 0 else null
		comprobar(lejos > 4.0, "se mueve (%.0f m)" % lejos)
		if modo == "corredor":
			comprobar(agachado and lejos > 20.0, "corre y se para a atarse los cordones")
	var que: String = {"puente": "Empujarlo al agua", "cascada": "Empujarlo por la cascada"}.get(modo, "Atacar por la espalda")
	var q: Punto = null
	for k in 400:
		o.alcance = .1
		j.trasladar(o.global_position - o.frente() * 1.0, 0.0)
		await esperar(.1)
		q = punto(que)
		if q:
			break
	comprobar(q != null, "puede «%s»" % que)
	if q == null:
		return
	q.usar()
	await esperar(4.0)
	comprobar(noche.muerto, "hecho")
	if que.begins_with("Empujar"):
		comprobar(noche.resuelto and noche.casa != null, "parece un accidente y toca volver a casa")
		comprobar(o.global_position.y < 3.0 or modo == "cascada" and o.global_position.y < 18.0, "ha caído (%s)" % o.global_position)
		if modo == "puente":
			comprobar(not o.visible, "se lo traga el agua")
	else:
		comprobar(punto("Cargar el cuerpo") != null, "se puede cargar el cuerpo")


## La terminal por dentro: se entra, se ve la pista, el panel cuenta lo que hace el avión, el arco pita y se vuela de pasajero.
func _terminal() -> void:
	var j := n.jugador
	var a := n.aeropuerto
	comprobar(n.camino(n.frente_casa(), Vector3(-24, 0, 297)).size() > 20, "se llega andando a la puerta")
	for lado: float in Terminal.ACCESOS:
		j.trasladar(Vector3(lado, 0, 296))
		await esperar(.2)
		var q: Punto = null
		for p: Punto in get_tree().get_nodes_in_group("puntos"):
			if p.texto == "Entrar en la terminal" and absf(p.global_position.x - lado) < 3.0:
				q = p
		q.usar()
		await esperar(1.2)
		var t := n.dentro as Terminal
		comprobar(t != null and absf(j.global_position.x - lado) < 1.0 and j.global_position.z > 301.0, "entras por la puerta %d (%s)" % [lado, j.global_position])
		comprobar(not a._terminal.visible and a._forma_terminal.disabled, "el edificio macizo se aparta")
		await andar(Vector3(lado, 0, 307), 5.0)
		comprobar(j.global_position.z > 305.0 and absf(j.global_position.y - .1) < .05, "se anda por el vestíbulo (%s)" % j.global_position)
		await andar(Vector3(lado, 0, 330), 4.0)
		comprobar(j.global_position.z < 310.5, "la mampara no se atraviesa")
		await andar(Vector3(lado, 0, 305.5), 3.0)
		await andar(Vector3(0, 0, 305.5), 9.0)
		Juego.objetos["cuchillo"] = 1
		await andar(Vector3(0, 0, 313), 5.0)
		comprobar(j.global_position.z > 311.0, "se pasa por el arco (%s)" % j.global_position)
		comprobar(t._pitado, "el arco pita con un cuchillo")
		await andar(Vector3(0, 0, 340), 3.0)
		comprobar(j.global_position.z < 316.0, "el ventanal no se atraviesa")
		Juego.objetos.erase("cuchillo")
		for g: Npc in t.gente:
			comprobar(g.global_position.z > 301.0 and g.global_position.z < 316.5 and absf(g.global_position.y - .1) < .1, "el pasaje está dentro (%s)" % g.global_position) if g == t.gente[0] or not g.quieto else null
		j.trasladar(t.to_global(Vector3(lado, 0, -6.0)), Terminal.CENTRO.y)
		punto("Salir a la calle").usar()
		await esperar(1.0)
		comprobar(n.dentro == null and j.global_position.z < 300.0 and n.libre(j.global_position) and a._terminal.visible and not a._forma_terminal.disabled, "fuera otra vez (%s)" % j.global_position)
	for f: int in [AvionLinea.ESPERA, AvionLinea.CARRERA, AvionLinea.LEJOS, AvionLinea.FRENA]:
		a.linea.fase = f
		comprobar(Terminal.estado_linea(a.linea) == {AvionLinea.ESPERA: "EMBARCADO", AvionLinea.CARRERA: "DESPEGANDO", AvionLinea.LEJOS: "EN VUELO", AvionLinea.FRENA: "EN TIERRA"}[f], "el panel dice lo que hace el avión")
	for h: float in [8.0, 12.3, 19.9, 23.9, 28.5]:
		var v := Terminal.vuelos(h, 3)
		comprobar(v.size() == 6 and v.all(func(x: Array) -> bool: return x[0] > h * 60.0) and v[0][0] <= v[1][0], "panel de las %.1f: seis vuelos por salir y en orden" % h)


func _panoramico() -> void:
	var j := n.jugador
	var antes := Juego.hora
	VueloPanoramico.salir(n, {"q": Aeropuerto.TERMINAL, "clase": "cafeteria", "nombre": "", "tienda": Vector3(-24, 0, 298)})
	await esperar(1.0)
	var v: VueloPanoramico = n.get_children().filter(func(x: Node) -> bool: return x is VueloPanoramico)[0]
	var alto := 0.0
	var peor := 999.0
	var corta := 9999.0
	for k in 76 * 4:
		await esperar(.25)
		if not is_instance_valid(v):
			break
		var p := v.avion.global_position
		alto = maxf(alto, p.y)
		if p.y > 30.0:
			corta = minf(corta, j.camara.far)
			peor = minf(peor, p.y - maxf(n.suelo(p) + n.altura(p), 0.0))
	await esperar(1.5)
	comprobar(alto > 100.0 and peor > 15.0, "vuela alto (%.0f m) y no roza nada (%.0f m)" % [alto, peor])
	comprobar(not is_instance_valid(v) and n.dentro is Terminal and j.figura.visible and not j.forma.disabled and j.is_physics_processing(), "aterriza y estás en la puerta")
	comprobar(corta >= 500.0 and not VueloPanoramico.en_vuelo, "la ciudad no se corta (%.0f m)" % corta)
	comprobar(Juego.hora > antes + .4, "ha pasado media hora")
	await andar(Vector3(0, 0, 306), 4.0)
	comprobar(not Juego.bloqueado and j.global_position.distance_to(Vector3(-3.85, .1, 313.8)) > 2.0, "puedes andar")


## La radio: suena al subir, cambia de emisora, calla al bajar y no está en barcos ni aviones.
func _radio_coche() -> void:
	var j := n.jugador
	var r: RadioCoche = j.radio
	r.emisora = 1
	await esperar(.3)
	comprobar(not r.playing, "a pie no suena")
	var c := Coche.crear(n, Vector3(246, 0, 31), -PI / 2, 1)
	j.trasladar(c.global_position + Vector3(0, 0, 2.2))
	await esperar(.2)
	j._subir_cercano()
	await esperar(.6)
	comprobar(r.playing and r.volume_db > -20.0, "suena al subir (%.0f dB)" % r.volume_db)
	comprobar(UI.tactil.botones.has("radio"), "botón táctil")
	for esperado: int in [2, 3, 0, 1]:
		Input.action_press("radio")
		await esperar(.1)
		Input.action_release("radio")
		await esperar(.5)
		comprobar(r.emisora == esperado and r.playing == (esperado > 0), "emisora %s" % RadioCoche.EMISORAS[esperado][1])
	for e in RadioCoche.EMISORAS.slice(1):
		for k in RadioCoche.TEMAS:
			comprobar(Sonido.pista("radio_%s_%d" % [e[0], k + 1]).get_length() > 35.0, "tema %s %d" % [e[0], k + 1])
	var tema := r.tema
	r.finished.emit()
	comprobar(r.tema != tema and r.playing, "al acabar pone el otro tema")
	j.bajar()
	await esperar(.8)
	comprobar(not r.playing, "calla al bajar")


## Todo el que está en la calle contesta: o tiene conversación, o al menos suelta una frase con voz.
func _hablan() -> void:
	Vecinos.en_pruebas = true
	var c: Ciudad = n
	await esperar(2.0)
	var mudos := 0
	var gente := 0
	var timbres := {}
	for x: Node in get_tree().get_nodes_in_group("npcs"):
		var p := x as Npc
		if p == null or p.ko > 0.0 or p.muerto or p.velocidad_real >= 2.5:
			continue
		gente += 1
		if p.mente:
			timbres[Vecinos.cual(p)] = true
			if not Vecinos.disponible(p) and p.mente.que != "cruzar":      # a media calzada nadie se para a charlar
				mudos += 1
				print("  mudo: ", p.mente.que, " ", p.global_position, " huye ", p.huye, " pelea ", p.pelea)
			continue
		var s := p.get_children().filter(func(h: Node) -> bool: return h is Punto and h.texto == "Saludar")
		if s.is_empty():
			mudos += 1
			print("  mudo: ", p.name, " ", p.global_position)
	comprobar(gente > 10 and mudos == 0, "%d personas, %d mudas" % [gente, mudos])
	comprobar(timbres.size() >= 6, "%d voces distintas" % timbres.size())
	for p: Npc in c.peatones.slice(0, 8):
		UI.responder = func(_t: String, ops: Array) -> int: return 0 if randf() < .6 else ops.size() - 1
		await Vecinos.hablar(p)
		comprobar(not Juego.bloqueado, "la conversación con %s termina" % Vecinos.cual(p))


func _hablan_noche() -> void:
	await _hablan()


## Muchas caídas a la vez en sitios distintos: ningún hueso acaba bajo el suelo ni flotando.
func _caidas_muchas() -> void:
	var j := n.jugador
	j.trasladar(Vector3(28, 0, 8))
	await esperar(.3)
	var malas := 0
	var total := 0
	var peor := {}
	for tanda in 6:
		var ms: Array[Npc] = []
		for k in 10:
			var m := Npc.crear(n, "calle", Vector3(28 + (k % 5) * 3.0 - 6.0, 0, 4.0 - (k / 5) * 4.0), 300 + tanda * 10 + k)
			ms.append(m)
		await esperar(.2)
		for k in 10:
			ms[k].golpe = [Vector3.ZERO, Vector3.ZERO, Vector3(0, .5, -3), Vector3(7, 2.5, 0)][k % 4]
			ms[k]._caer(k % 4 == 2)
		await esperar(3.8)
		for m in ms:
			total += 1
			var mal := ""
			for h: String in Desplome.PUNTOS:
				var q := m.figura.esq.global_transform * m.figura._global(h).origin
				var y := q.y - n.suelo(q) - n.altura(q)
				if y < -.05 or y > .7:
					mal += " %s %.2f (punto %.2f)" % [h, y, m.figura.desplome.p[Desplome.PUNTOS.find(h)].y if m.figura.desplome else NAN]
			if mal != "":
				malas += 1
				print("  mal tendido:", mal, " bruces=", m.figura.desplome.de_bruces() if m.figura.desplome else null)
			m.queue_free()
		await esperar(.1)
	comprobar(malas == 0, "nadie acaba hundido ni flotando (%d de %d)" % [malas, total])


## Lo que encontró la revisión de la 0.9: cita fallida, caer encima de algo, vecinos de noche y aterrizar con la alarma dada.
func _tropiezos() -> void:
	var j := n.jugador
	var noche := n as Noche
	await esperar(1.0)
	noche.objetivo_npc.vigila = false
	for v: Npc in get_tree().get_nodes_in_group("vigilantes"):
		v.alcance = .1
	var x: Npc = get_tree().get_nodes_in_group("nocturnas").filter(func(a: Npc) -> bool: return a.nombre == "Dana")[0]
	UI.responder = func(t: String, ops: Array) -> int:
		return 2 if t == "¿Adónde vamos?" else maxi(ops.find("¿Te vienes a tomar algo?"), 0)
	j.trasladar(x.global_position + x.frente() * 1.2)
	punto("Hablar con Dana").usar()
	for k in 60:
		await esperar(.1)
		if x.has_meta("guia") and not x.ruta.is_empty() and not Juego.bloqueado:
			break
	comprobar(x.has_meta("guia"), "va delante")
	x.ko = .3
	await esperar(1.5)
	comprobar(not x.has_meta("guia") and not x.mente.recuerdo.has("salido"), "si la cita se tuerce, se le puede volver a pedir")
	UI.responder = func(_t: String, _o: Array) -> int: return 0
	# encima de una caja no se queda cayendo para siempre
	var caja := StaticBody3D.new()
	var f := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(6, 1.4, 6)
	f.shape = b
	caja.add_child(f)
	n.add_child(caja)
	caja.global_position = Vector3(28, .7, 8)
	j.trasladar(Vector3(28, 0, 8))
	j.global_position.y = 9.0
	j.cae = true
	j._caida_de = 9.0
	j.figura.desplomar(j, n, Vector3(0, 0, -.5), .7)
	comprobar(j.figura.desplome != null, "cae")
	if j.figura.desplome:
		j.figura.desplome.fijo_y = NAN      # como al saltar de verdad: el suelo es el de la calle y choca con la caja
	for k in 150:
		await esperar(.1)
		if not j.cae:
			break
	comprobar(not j.cae, "la caída termina aunque quede encima de algo")
	caja.queue_free()
	await esperar(4.0)
	# junto a una puerta, por la espalda manda el ataque
	var o := noche.objetivo_npc
	var puerta := punto("Entrar en la terminal")
	comprobar(puerta != null, "hay una puerta")
	if puerta:
		o.quieto = true
		o.solo_cerca = false
		o.global_position = puerta.global_position + Vector3(0, 0, -1.2)
		o.rotation.y = 0.0
		await esperar(.1)
		j.trasladar(Vector3(puerta.global_position.x, 0, puerta.global_position.z) + Vector3(0, 0, -.2))
		if o.frente().z > 0.0:
			o.rotation.y = PI
		await esperar(.2)
		comprobar(j.objetivo_accion != null and j.objetivo_accion.texto == "Atacar por la espalda", "junto a la puerta se ataca, no se entra (%s, puerta a %.1f, objetivo a %.1f)" % [j.objetivo_accion.texto if j.objetivo_accion else "nada", j.global_position.distance_to(puerta.global_position), j.global_position.distance_to(o.global_position)])
		if j.objetivo_accion and j.objetivo_accion.texto == "Atacar por la espalda":
			j.objetivo_accion.usar()
			await esperar(2.0)
			j.trasladar(Vector3(puerta.global_position.x, 0, puerta.global_position.z) + Vector3(0, 0, -.2))
			await esperar(.2)
			comprobar(noche.muerto and j.objetivo_accion != null and j.objetivo_accion.texto == "Cargar el cuerpo", "y se carga el cuerpo, no se entra (%s)" % (j.objetivo_accion.texto if j.objetivo_accion else "nada"))
	# los temas de noche vuelven al día siguiente
	var vec: Npc = null
	for p in n.peatones:
		if p.vecino >= 0:
			vec = p
	if vec:
		for t: String in Vecinos.NOCHE_TEMAS:
			vec.mente.recuerdo[t] = true
		Juego.dia += 1
		Padron.encarnar(vec, vec.vecino)
		comprobar(not vec.mente.recuerdo.has(Vecinos.NOCHE_TEMAS[0]), "otra noche se le puede volver a preguntar")
	# aterriza aunque lo estén buscando
	VueloPanoramico.salir(n, {"q": Aeropuerto.TERMINAL, "clase": "cafeteria", "nombre": "", "tienda": Vector3(-24, 0, 298)})
	await esperar(1.5)
	var vuelos := n.get_children().filter(func(h: Node) -> bool: return h is VueloPanoramico)
	comprobar(vuelos.size() == 1, "despega")
	var g: Npc = get_tree().get_first_node_in_group("vigilantes")
	comprobar(g != null, "hay quien vigile")
	if g and vuelos:
		g.set_physics_process(false)
		g.alerta = 1.0
		comprobar(n.alerta_maxima() > .6, "la alarma está dada")
		vuelos[0]._llegar()
		await esperar(3.0)
		comprobar(n.dentro is Terminal and not Juego.bloqueado and j.figura.visible, "aterriza aunque lo estén buscando")

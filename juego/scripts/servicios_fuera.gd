# SPDX-License-Identifier: AGPL-3.0-or-later
class_name ServiciosFuera extends Ciudad
## Servicios de día fuera de las calles: mar, aire, playa, azoteas y valle. También lo que comparten todos los servicios.

var extra := 0
var necesita_coche := false


## Un vecino tirado en el suelo, precintos y tres indicios. Uno de ellos eres tú.
## Aviso de la emisora: el barrio y el mensaje se locutan por separado.
func _radio(donde: Vector3, mensaje: String) -> void:
	var b := barrio(donde) + "."
	await UI.decir("Emisora", b + " " + mensaje, [b, mensaje])


func _cansar(n: Npc) -> void:
	var t := Time.get_ticks_msec()
	while is_instance_valid(n) and n.huye:
		n.vel_carrera = maxf(3.0, 5.4 - (Time.get_ticks_msec() - t) / 9000.0)
		await tick


## Se va corriendo y, cuando ya nadie lo ve, desaparece.
func _dispersar(n: Npc) -> void:
	n.quieto = false
	n.huye = true
	n.vel_carrera = 4.4
	while is_instance_valid(n) and n.global_position.distance_to(jugador.global_position) < 42.0:
		await tick
	if is_instance_valid(n):
		n.queue_free()


func _humo(padre: Node3D) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.1, 1.1)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true      # sin esto, las que aún no han salido se ven como un disco negro
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = Recursos.mancha()
	q.material = m
	p.mesh = q
	p.amount = 26
	p.lifetime = 3.2
	p.direction = Vector3(.25, 1, .1)
	p.spread = 14.0
	p.initial_velocity_min = .8
	p.initial_velocity_max = 1.6
	p.gravity = Vector3(.3, .25, .1)
	p.scale_amount_min = .7
	p.scale_amount_max = 2.2
	p.color = Color(.34, .34, .35, .22)
	p.position = Vector3(0, 1.0, -1.7)
	padre.add_child(p)
	return p


func _cono_en(p: Vector3) -> Node3D:
	var n := Recursos.cono()
	n.position = p + Vector3(0, altura(p), 0)
	add_child(n)
	return n


const PANTALAN := Vector3(262, 0, 57)
const CUMBRE := Vector3(-658, 24.7, -38)       ## Llano sobre la cascada donde cabe un helicóptero.
const RESTOS := [Vector3(-420, 0, -150), Vector3(-560, 0, 190), Vector3(-470, 0, 250)]
var t_aviso_espera := 0.0


## Se lo lleva la corriente bajo el puente: hay que llegar en la lancha de la policía.
func _rescate() -> void:
	var p := Vector3(360, 0, -58)
	var n := Npc.crear(self, "civil", p, 74)
	n.fijo = true
	n.quieto = true
	n.figura.nado = 1.0
	n.global_position.y = -1.3
	var lancha: Coche = null
	for b: Coche in get_tree().get_nodes_in_group("barcos"):
		if b.policial:
			lancha = b
	fijar_objetivo("Corre a la lancha de la policía, en el pantalán del puente", lancha)
	await _radio(PANTALAN, "Un bañista a la deriva en el estrecho. No le quedan fuerzas. Coge la lancha.")
	while is_instance_valid(n) and not jugador.coche is Barco:
		await tick
	fijar_objetivo("Llega hasta el bañista y para a su lado", n)
	var t := 0.0
	var largo := 120.0 if not UI.automatico else 999.0
	while jugador.global_position.distance_to(n.global_position) > 7.5 or jugador.coche == null or absf(jugador.coche.rapidez) > 4.0:
		await tick
		if not Juego.bloqueado:
			t += get_process_delta_time()
			if n.global_position.distance_to(p) < 80.0:      # más allá se saldría del mapa
				n.global_position += Vector3(.16, 0, -.28) * get_process_delta_time()
	n.reparent(jugador.coche.modelo, false)
	n.figura.nado = 0.0
	n.position = Vector3(.35, .3, 1.9)
	n.rotation = Vector3.ZERO
	n.agachar()
	var b: Coche = jugador.coche
	extra = 30 if t < largo * .6 else (0 if t < largo else -40)
	await UI.decir("Estudiante", "Creía que... creía que no venía nadie. Gracias. Gracias." if t < largo else "He tragado medio mar. Un poco más y no lo cuento.")
	fijar_objetivo("Llévalo al pantalán", PANTALAN)
	while b.global_position.distance_to(PANTALAN) > 16.0:
		await tick
	n.reparent(self, false)
	n.agachar(false)
	n.global_position = PANTALAN
	n.fijo = false
	await UI.decir("Médica", "Hipotermia leve. Otro cuarto de hora ahí fuera y estaríamos hablando de otra cosa.")
	n.solo_cerca = true


func _helicoptero_policial() -> Aeronave:
	for a: Aeronave in get_tree().get_nodes_in_group("aeronaves"):
		if a.policial and a.tipo == "helicoptero" and not a.is_queued_for_deletion() and a.dano < 1.0:
			return a
	return Aeronave.aparcar(self, "helicoptero", Aeropuerto.HELIPUERTOS[1], PI, Color(.06, .1, .22), true)


## Sin camino a pie: hay que ir y volver volando. Si el aparato se pierde, hay otro en el helipuerto.
func _aereo() -> void:
	var n := Npc.crear(self, "civil", CUMBRE + Vector3(7, 0, 5), 74)
	n.fijo = true
	n.quieto = true
	n.global_position.y = suelo(n.global_position)
	n.agachar()
	fijar_objetivo("Ve al aeropuerto y sube al helicóptero de la policía", _helicoptero_policial())
	await _radio(CUMBRE, "Un escalador herido en lo alto de la cascada. Por tierra no se llega. Coge el helicóptero.")
	UI.aviso("El aeropuerto está al sur: baja por la calle que lleva a la terminal.")
	var t := 0.0
	while true:
		await tick
		var a := jugador.coche as Aeronave
		if a == null or a.tipo != "helicoptero":
			if not is_instance_valid(objetivo) or not objetivo is Aeronave or not (objetivo as Node).is_in_group("aeronaves"):
				fijar_objetivo("Sube a un helicóptero en el helipuerto", _helicoptero_policial())
			continue
		if objetivo != n:
			fijar_objetivo("Pósate en lo alto, junto al escalador", n)
		if not Juego.bloqueado:
			t += get_process_delta_time()
		if a.en_tierra and a.global_position.distance_to(n.global_position) < 18.0:
			break
	n.agachar(false)
	n.visible = false      # va en la cabina, detrás del piloto
	n.global_position.y = -900.0
	await UI.decir("Estudiante", "Llevo seis horas oyendo esa cascada. Creía que iba a ser lo último que oyera.")
	fijar_objetivo("Llévalo al helipuerto del aeropuerto", Aeropuerto.HELIPUERTOS[0])
	extra = 0
	var caido := false
	while true:
		await tick
		var a := jugador.coche as Aeronave
		if a == null and not caido and jugador.global_position.distance_to(CUMBRE) > 60.0 and not Aeropuerto.dentro(jugador.global_position):
			caido = true
			extra = -90
			UI.aviso("El servicio de montaña se ocupa del escalador. Vuelve al aeropuerto.", true)
			fijar_objetivo("Vuelve al helipuerto", Aeropuerto.HELIPUERTOS[0])
		var cerca := Vector2(jugador.global_position.x - Aeropuerto.HELIPUERTOS[0].x, jugador.global_position.z - Aeropuerto.HELIPUERTOS[0].z).length() < 40.0
		if cerca and (a == null or a.en_tierra) and not Juego.bloqueado:
			break
	if caido:
		n.queue_free()
		await UI.decir("Emisora", "El escalador está a salvo. El helicóptero, no. Alguien tendrá que rellenar muchos papeles.")
		return
	n.visible = true
	n.global_position = Aeropuerto.HELIPUERTOS[0] + Vector3(-9, 0, 4)
	n.fijo = false
	n.solo_cerca = true
	extra = 30 if t < 150.0 else 0
	await UI.decir("Médica", "Una pierna rota y mucho frío. Lo ha traído a tiempo.")


## Una descripción por la emisora y cuatro viajeros que se parecen: hay que escuchar.
func _fugitivo() -> void:
	var sitio := Aeropuerto.TERMINAL + Vector3(0, 0, -12)
	var dichos := [
		["Conductor", "Voy a ver a mi madre, a Oporto. Hace tres años que no piso su casa.", false],
		["Agente", "Soy piloto, voy de pasajero. Mañana saco el vuelo de las seis.", false],
		["Estudiante", "Un curso fuera. Mi hermano se ha quedado llorando en la puerta.", false],
		["Ladrón", "Negocios. Solo ida. ¿Maleta? No, viajo sin nada, así es más cómodo.", true]]
	dichos.shuffle()
	var gente: Array[Npc] = []
	for k in 4:
		var n := Npc.crear(self, "civil", sitio + Vector3(-24 + k * 15, 0, 1.5), 210 + k * 7)
		n.fijo = true
		n.quieto = true
		n.rotation.y = 0.0
		gente.append(n)
	fijar_objetivo("Ve a la terminal del aeropuerto", sitio)
	await _radio(sitio, "Un hombre buscado por estafa va a coger un avión. Sin equipaje y con billete de ida. Encuéntralo antes de que embarque.")
	while jugador.global_position.distance_to(sitio) > 34.0 or Juego.bloqueado:
		await tick
	var oidos := {}
	var fallos := 0
	while true:
		var falta: Variant = sitio
		for g in 4:
			if not oidos.has(g):
				falta = gente[g]
				break
		fijar_objetivo("Habla con los viajeros (%d/4)" % oidos.size() if oidos.size() < 4 else "¿Cuál de ellos miente? Detenlo", falta)
		var quien := [-1]
		var puntos: Array[Punto] = []
		for k in 4:
			if not gente[k].quieto:
				continue
			var q := Punto.crear("Hablar con el viajero", 2.2, 0.0, Color.TRANSPARENT)
			gente[k].add_child(q)
			q.usado.connect(func() -> void: quien[0] = k)
			puntos.append(q)
		while quien[0] < 0:
			await tick
		for q in puntos:
			q.queue_free()
		var k: int = quien[0]
		oidos[k] = true
		gente[k].mirar_a(jugador.global_position, 1.0)
		await UI.decir(dichos[k][0], dichos[k][1])
		if await UI.elegir("¿Qué haces?", ["Dejarle seguir", "Pedirle que te acompañe"]) == 0:
			continue
		if not dichos[k][2]:
			fallos += 1
			gente[k].quieto = false
			gente[k].fijo = false
			gente[k].solo_cerca = true
			UI.aviso("Sus papeles están en regla. Ha perdido el avión por tu culpa.", true)
			continue
		var n := gente[k]
		n.fijo = false
		n.quieto = false
		n.huye = true
		n.vel_carrera = 5.4
		_cansar(n)
		UI.aviso("¡Echa a correr!")
		fijar_objetivo("¡Atrápalo!", n)
		var q := Punto.crear("Detener", 2.6, 0.0, Color.TRANSPARENT)
		n.add_child(q)
		await q.usado
		n.huye = false
		n.quieto = true
		n.ruta.clear()
		q.queue_free()
		break
	extra = 20 - fallos * 30
	await UI.conversar([["Ladrón", "Cuatro minutos. Me faltaban cuatro minutos para no volver a veros."], ["Tú", "(Él también pensaba que bastaba con irse lejos.)"]])
	for g in gente:
		g.solo_cerca = true


## Cuatro personas pasean por la arena. Una se agacha donde no debe: hay que mirar antes de detener.
func _playa() -> void:
	var gente: Array[Npc] = []
	var culpable := azar.randi() % 4
	for k in 4:
		var n := Npc.crear(self, "civil", Vector3(775 + k % 2 * 4, 0, -36 + k * 22), 230 + k * 7)
		n.solo_cerca = false
		n.vel = 1.3
		for q in 4:
			var c := celda_libre(Vector3(774.0 + (q % 2) * 7.0, 0, -44 + k * 22 + (q / 2) * 16))
			n.ruta.append(Vector3(c.x + .5, 0, c.y + .5) * CELDA)
		n.pausa_ruta = 3.0
		gente.append(n)
	var sitio := Vector3(770, 0, 4)
	fijar_objetivo("Ve a la playa, al otro lado del puente", sitio)
	await _radio(sitio, "Están robando bolsos en la playa de Puerto Claro. Nadie ha visto quién. Cruza el puente y observa.")
	while jugador.global_position.distance_to(sitio) > 60.0 or Juego.bloqueado:
		await tick
	fijar_objetivo("Fíjate en quién se agacha junto a las toallas y detenlo", Vector3(777, 0, 0))
	UI.aviso("Uno de los cuatro que pasean es el ladrón.")
	var quien := [-1]
	var puntos: Array[Punto] = []
	for k in 4:
		var q := Punto.crear("Detener", 2.2, 0.0, Color.TRANSPARENT)
		gente[k].add_child(q)
		q.usado.connect(func() -> void: quien[0] = k)
		puntos.append(q)
	var fallos := 0
	while true:
		await tick
		var l := gente[culpable]
		l.agachar(l.espera > .5 and not l.quieto)
		if quien[0] < 0:
			continue
		var k: int = quien[0]
		quien[0] = -1
		if k == culpable:
			break
		puntos[k].queue_free()
		fallos += 1
		gente[k].mirar_a(jugador.global_position, 1.0)
		await UI.decir("Vecina" if gente[k].figura.mujer else "Conductor", "¿Yo? Yo estoy paseando, agente. Mire en mi bolsa si quiere: una toalla y arena.")
	for q in puntos:
		if is_instance_valid(q):
			q.queue_free()
	var n := gente[culpable]
	n.agachar(false)
	n.ruta.clear()
	n.huye = true
	n.vel_carrera = 5.4
	_cansar(n)
	UI.aviso("¡Echa a correr con los bolsos!")
	fijar_objetivo("¡Atrápalo!", n)
	var q := Punto.crear("Detener", 2.6, 0.0, Color.TRANSPARENT)
	n.add_child(q)
	await q.usado
	q.queue_free()
	n.huye = false
	n.quieto = true
	extra = 30 - fallos * 25
	await UI.conversar([["Ladrón", "En la playa nadie mira a nadie. Por eso vengo. Por eso venía."], ["Tú", "(Tiene razón. Nadie mira a nadie.)"]])
	for g in gente:
		g.solo_cerca = true


## Hay que pegarse a ellos con una lancha hasta que paren, y luego recoger lo que han ido tirando.
func _contrabando() -> void:
	var malos := Barco.botar(self, "lancha", Vector3(330, 0, -215), -PI / 2, Color(.04, .04, .05))
	for p: Vector3 in [Vector3(405, 0, -215), Vector3(412, 0, -130), Vector3(385, 0, -75), Vector3(330, 0, -90), Vector3(318, 0, -160)]:
		malos.ruta.append(p)
	malos.crucero = 5.0
	malos.tripular()
	var lancha: Coche = null
	for b: Coche in get_tree().get_nodes_in_group("barcos"):
		if b.policial:
			lancha = b
	fijar_objetivo("Corre a la lancha de la policía, en el pantalán del puente", lancha)
	await _radio(PANTALAN, "Lancha negra sin luces al norte del puente. Descargan tabaco, o algo peor. Coge la lancha y córtales el paso.")
	while not jugador.coche is Barco or Juego.bloqueado:
		await tick
	fijar_objetivo("Pégate a la lancha negra hasta que paren", malos)
	var fardos: Array[Node3D] = []
	var pegado := 0.0
	var t := 0.0
	var dicho := false
	var a_nado := [0.0, false]
	while pegado < 4.0:
		await tick
		if Juego.bloqueado:
			continue
		var dt := get_process_delta_time()
		_sin_lancha(lancha, dt, a_nado, "Pégate a la lancha negra hasta que paren", malos)
		var d := jugador.global_position.distance_to(malos.global_position)
		if d < 70.0 and jugador.coche is Barco:
			malos.crucero = 12.0
			if not dicho:
				dicho = true
				UI.aviso("Te han visto. ¡Están tirando la carga!")
			t += dt
			if fardos.size() < 3 and t > 1.5 + fardos.size() * 3.0:
				fardos.append(_fardo(malos.global_position + malos.global_basis.z * 5.0))
		pegado = pegado + dt if d < 13.0 and jugador.coche is Barco else maxf(pegado - dt * .5, 0.0)
	malos.ruta.clear()
	while fardos.size() < 3:
		fardos.append(_fardo(malos.global_position + Vector3(8 + fardos.size() * 5, 0, 9)))
	await UI.decir("Ladrón", "¡Vale! ¡Paro motores! Ahí no queda nada, agente. Mire, mire usted. Vacía.")
	a_nado = [0.0, false]
	while not fardos.is_empty():
		if not a_nado[1]:
			fijar_objetivo("Recoge los fardos del agua (%d)" % fardos.size(), fardos[0])
		await tick
		if not Juego.bloqueado:
			_sin_lancha(lancha, get_process_delta_time(), a_nado, "Recoge los fardos del agua (%d)" % fardos.size(), fardos[0])
		for f in fardos.duplicate():
			if jugador.coche is Barco and Vector2(f.global_position.x - jugador.global_position.x, f.global_position.z - jugador.global_position.z).length() < 6.0:
				fardos.erase(f)
				f.queue_free()
				Sonido.tocar("chapuzon", -8.0)
	extra = 30 if t < 60.0 else 0
	await UI.decir("Emisora", "Recibido. La patrullera se queda con ellos. Buen trabajo ahí fuera.")


## Quien se baja de la lancha a media misión tiene que saber volver; si se ha quedado lejos, se la acercan.
## [param e]: segundos a nado lejos de ella y si ya se le ha mandado volver.
func _sin_lancha(lancha: Coche, dt: float, e: Array, texto: String, donde: Node3D) -> void:
	if jugador.coche is Barco:
		if e[1]:
			fijar_objetivo(texto, donde)
		e[0] = 0.0
		e[1] = false
		return
	if not e[1]:
		e[1] = true
		fijar_objetivo("Vuelve a la lancha", lancha)
	if not jugador.nada or jugador.global_position.distance_to(lancha.global_position) < 25.0:
		e[0] = 0.0
		return
	e[0] += dt
	if e[0] < 5.0:
		return
	for k in 12:
		var p := jugador.global_position + Vector3(9, 0, 0).rotated(Vector3.UP, jugador.guinada + k * TAU / 12.0)
		if [Vector3.ZERO, Vector3(5, 0, 0), Vector3(-5, 0, 0), Vector3(0, 0, 5), Vector3(0, 0, -5)].all(func(o: Vector3) -> bool: return suelo(Vector3(p.x, -2, p.z) + o) < -1.0 and not Costa.en_puente(p + o)):
			lancha.global_position = Vector3(p.x, Costa.MAR, p.z)
			lancha.rapidez = 0.0
			lancha.reset_physics_interpolation()
			e[0] = 0.0
			UI.aviso("Un compañero te ha acercado la lancha.")
			return


func _fardo(p: Vector3) -> Node3D:
	var f := Recursos.caja_suelta(Vector3(1.1, .55, .75), Color(.34, .25, .13), .95)
	f.position = Vector3(p.x, Costa.MAR + .1, p.z)
	f.rotation.y = azar.randf() * TAU
	add_child(f)
	var t := f.create_tween().set_loops()
	t.tween_property(f, "position:y", Costa.MAR + .22, 1.1).set_trans(Tween.TRANS_SINE)
	t.tween_property(f, "position:y", Costa.MAR + .04, 1.1).set_trans(Tween.TRANS_SINE)
	return f


func _edificio_lejos(tipos: Array, cerca: float) -> Dictionary:
	var d := {}
	var mejor := INF
	for x: Dictionary in puertas:
		var l: float = x.portal.distance_to(jugador.global_position) if x.has("portal") else INF
		if x.tipo in tipos and l > cerca and l < mejor and x.portal.x < MEDIO:
			mejor = l
			d = x
	return d


## Se sube por dentro y se le persigue entre la maquinaria, saltando tuberías.
func _tejado() -> void:
	var d := _edificio_lejos(["edificio_c", "edificio_d"], 50.0)
	fijar_objetivo("Entra en el edificio y sube a la azotea", d.portal)
	await _radio(d.portal, "Un ladrón de pisos ha subido a una azotea y no tiene por dónde bajar. Ve con cuidado: el pretil es bajo.")
	while dentro == null or (dentro as Interior).dato.q != d.q or (dentro as Interior).sitio != "azotea" or Juego.bloqueado:
		await tick
	var arriba := dentro as Interior
	var sitios := [Vector3(5.6, 0, 5.6), Vector3(4.7, 0, -5.8), Vector3(-5.7, 0, -5.7), Vector3(-5.7, 0, 5.7)]      # las esquinas, por fuera de la maquinaria
	var n := Npc.crear(self, "civil", arriba.to_global(sitios[0]), 79)
	n.fijo = true
	n.set_meta("rival", true)
	if n.mente:      # aquí manda la persecución: ni charla ni se entretiene
		n.mente.charla.queue_free()
		n.mente = null
	n.vel = 4.6
	n.pausa_ruta = 99.0
	n.mirar_a(jugador.global_position, 1.0)
	fijar_objetivo("Atrápalo. Salta las tuberías para cortarle el paso")
	await UI.decir("Ladrón", "¡No se acerque! ¡Que salto! Bueno, no salto. ¡Pero no se acerque!")
	var q := Punto.crear("Detener", 2.0, 0.0, Color.TRANSPARENT)
	n.add_child(q)
	var hecho := [false]
	q.usado.connect(func() -> void: hecho[0] = true)
	var i := 0
	var carreras := 0
	while not hecho[0]:
		await tick
		if dentro != arriba:
			if is_instance_valid(n):
				n.visible = false
			fijar_objetivo("Vuelve a la azotea", d.portal)
			while dentro == null or (dentro as Interior).dato.q != d.q or (dentro as Interior).sitio != "azotea" or Juego.bloqueado:
				await tick
			arriba = dentro as Interior
			n.visible = true
			fijar_objetivo("Atrápalo. Salta las tuberías para cortarle el paso")
		if Juego.bloqueado or carreras >= 4:
			continue
		if n.global_position.distance_to(jugador.global_position) < 3.4 and (n.ruta.is_empty() or n.espera > 0.0):
			# a la esquina de al lado que le aleje de ti
			var yo := arriba.to_local(jugador.global_position) - arriba.to_local(n.global_position)
			var una := (i + 1) % 4
			var otra := (i + 3) % 4
			i = una if yo.normalized().dot((sitios[una] - sitios[i]).normalized()) < yo.normalized().dot((sitios[otra] - sitios[i]).normalized()) else otra
			carreras += 1
			n.espera = 0.0
			n.i_ruta = 0
			n.ruta = [arriba.to_global(sitios[i])] as Array[Vector3]
			n.vel = 4.8 - carreras * .5
			if carreras == 4:
				UI.aviso("Ya no puede más. ¡Ahora!")
	q.queue_free()
	n.ruta.clear()
	n.quieto = true
	extra = 20
	await UI.conversar([["Ladrón", "Cuatro plantas con una tele al hombro y me para una tubería. Una tubería."], ["Tú", "(Desde aquí arriba se ve mi casa. Y la ventana que dejé abierta.)"]])
	await get_tree().create_timer(.1).timeout
	n.queue_free()


func _vuela(a: Aeronave) -> bool:
	return a.tipo != "avion" and a.cerrado == "" and a.dano < 1.0 and a.is_in_group("aeronaves") and not a.is_queued_for_deletion()


## El helicóptero de la policía; si se ha perdido, la avioneta o el helicóptero que quede más cerca; y si no queda nada, traen otro.
func _aparato_de_busqueda() -> Aeronave:
	var otro: Aeronave = null
	for a: Aeronave in get_tree().get_nodes_in_group("aeronaves"):
		if _vuela(a):
			if a.policial:
				return a
			if otro == null or a.global_position.distance_squared_to(jugador.global_position) < otro.global_position.distance_squared_to(jugador.global_position):
				otro = a
	return otro if otro else _helicoptero_policial()


## Se busca desde el aire una columna de humo en el valle.
func _busqueda() -> void:
	var zonas: Array = RESTOS.duplicate()
	zonas.shuffle()
	var p: Vector3 = zonas[2]
	p.y = suelo(p)
	var caida := Recursos.modelo("avioneta", {"pintura": Color(.75, .72, .2)})
	caida.position = p + Vector3(0, -.15, 0)
	caida.rotation = Vector3(-.16, azar.randf() * TAU, .22)
	add_child(caida)
	var humo := _humo(self)
	humo.position = p + Vector3(0, 1.5, 0)
	humo.scale = Vector3.ONE * 3.0
	var n := Npc.crear(self, "civil", p + Vector3(5, 0, 4), 74)
	n.fijo = true
	n.quieto = true
	n.global_position.y = suelo(n.global_position)
	var aparato := _aparato_de_busqueda()
	fijar_objetivo("Ve al aeropuerto y sube a un helicóptero o a una avioneta", aparato)
	await _radio(Aeropuerto.HELIPUERTOS[0], "Una avioneta ha dejado de contestar sobre el valle. Necesitamos ojos en el aire. Busca humo.")
	var i := 0
	while i < 3:
		await tick
		var a := jugador.coche as Aeronave
		if a == null or a.tipo == "avion":
			if not is_instance_valid(objetivo) or not objetivo is Aeronave or not _vuela(objetivo):
				fijar_objetivo("Sube a un helicóptero o a una avioneta", _aparato_de_busqueda())
			continue
		var z: Vector3 = zonas[i]
		if not objetivo is Vector3 or objetivo.distance_to(z) > 1.0:
			fijar_objetivo("Sobrevuela el valle (%d/3)" % (i + 1), z)
		if not a.en_tierra and Vector2(a.global_position.x - z.x, a.global_position.z - z.z).length() < 75.0:
			i += 1
			if i < 3:
				UI.aviso("Aquí no hay nada. Sigue buscando.")
	await UI.decir("Estudiante", "¡Aquí! ¡Aquí abajo! ¡Estoy bien! ¡La avioneta no, pero yo sí!")
	UI.aviso("Posición enviada. Los equipos de tierra van para allá.")
	fijar_objetivo("Vuelve y aterriza en el aeropuerto", Aeropuerto.HELIPUERTOS[0])
	while true:
		await tick
		var a := jugador.coche as Aeronave
		if not Juego.bloqueado and (a == null and jugador.figura.visible or a != null and a.en_tierra) and Aeropuerto.dentro(jugador.global_position):
			break
	humo.emitting = false
	extra = 20
	await UI.decir("Médica", "Dos costillas y un susto. Dice que lo primero que vio fue su sombra pasándole por encima.")


## Arriba de la cascada, con el tobillo torcido. Hay que bajarlo andando por el sendero.
func _senderista() -> void:
	var s: Array = Campo.d.subida
	var q: Array = s[s.size() - 3]
	var p := Vector3(q[0], q[2], q[1])
	var n := Npc.crear(self, "civil", p, 78)
	n.quieto = true
	n.solo_cerca = true
	n.agachar()
	var ir := Punto.crear("Vendarle el tobillo", 2.4, 4.0)
	n.add_child(ir)
	fijar_objetivo("Busca al senderista en lo alto del Salto", n)
	await _radio(p, "Un senderista salió de madrugada hacia el Salto del Ciervo y no contesta. Carretera del oeste, pasado el puente de madera.")
	await ir.usado
	ir.queue_free()
	await UI.conversar([["Conductor", "Me resbalé haciendo una foto. Qué tontería, ¿verdad? Toda la noche oyendo el agua."], ["Tú", "(Desde aquí arriba la ciudad parece un sitio tranquilo.)"]])
	n.agachar(false)
	n.quieto = false
	n.seguir_a = jugador
	n.seguir_vel = 1.9
	var fin := Vector3(-556, 0, 4)
	fin.y = suelo(fin)
	fijar_objetivo("Acompáñalo sendero abajo, sin dejarlo atrás", fin)
	while n.global_position.distance_to(fin) > 7.0:
		await tick
		if not Juego.bloqueado and n.global_position.distance_to(jugador.global_position) > 30.0 and t_aviso_espera <= 0.0:
			t_aviso_espera = 8.0
			UI.aviso("Espéralo: cojea.")
		t_aviso_espera -= get_process_delta_time()
	extra = 20
	n.seguir_a = null
	await UI.decir("Conductor", "Desde aquí me apaño. Le debo una, agente. Una de verdad.")
	_dispersar(n)

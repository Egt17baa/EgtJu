# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Coche extends CharacterBody3D
## Coche arcade. Lo conduce el jugador o sigue una ruta de tráfico.

const COLORES := [Color(.5, .05, .04), Color(.75, .74, .7), Color(.05, .05, .06), Color(.08, .16, .3), Color(.3, .32, .34), Color(.5, .36, .1)]
var nivel: Nivel
var modelo: Node3D
var rapidez := 0.0
var maxima := 21.0
var ruta: Array[Vector3] = []
var i_ruta := 0
var conductor: Jugador
var policial := false
var persigue := false
var cuerpo: Npc                ## Lo que llevas en el maletero.
var maletero: Punto
var ruedas: Array[Node3D] = []
var motor := AudioStreamPlayer3D.new()
var luces: Array[OmniLight3D] = []
var faros: SpotLight3D
var haz: MeshInstance3D
var camino := PackedVector3Array()
var i_camino := 0
var recalcular := 0.0
var crucero := 7.0
var t := 0.0
var atascado := 0.0
var _meta := 0.0
var _mira := randf() * .15      ## Cada coche mira la calle por turnos.
var claxon := AudioStreamPlayer3D.new()
var deambula := false           ## Tráfico corriente: elige calle en cada cruce y respeta los semáforos.
var nodo := Vector2i.ZERO
var rumbo := Vector2i.ZERO
var parada := Vector3.INF       ## Línea de detención del próximo cruce.
var parada_nodo := Vector2i.ZERO
var parada_eje := false
var en_rojo := false            ## Espera un semáforo, o va en la cola de uno.
var bloqueo := 0.0              ## Segundos sin poder avanzar por otra causa.
var adelanta := 0.0


static func crear(n: Nivel, pos: Vector3, giro: float, col: int, poli := false) -> Coche:
	var c := Coche.new()
	c.nivel = n
	c.policial = poli
	c.position = pos
	c.rotation.y = giro
	c.collision_layer = 2
	c.collision_mask = 1 | 2
	c.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	c.modelo = Recursos.modelo("coche", {"carroceria": Color(.8, .82, .85, 0) if poli else COLORES[col % COLORES.size()]})
	c.add_child(c.modelo)
	for r in ["RuedaDI", "RuedaDD", "RuedaTI", "RuedaTD"]:
		c.ruedas.append(c.modelo.find_child(r, true, false))
	c.modelo.find_child("Sirena", true, false).visible = poli
	c.modelo.find_child("Taxi", true, false).visible = not poli and col % 6 == 1
	c.add_child(Recursos.sombra(2.5, 5.4, .8))
	if n.noche:
		c.haz = Recursos.haz_faros()
		c.haz.visible = false
		c.add_child(c.haz)
	var f := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(1.8, 1.3, 4.4)
	f.shape = b
	f.position.y = 0.8
	c.add_child(f)
	c.maletero = Punto.crear("Meter en el maletero", 3.2, 1.0, Color.TRANSPARENT)
	c.maletero.ilegal = true
	c.maletero.position.z = 2.0
	c.add_child(c.maletero)
	c.maletero.condicion = func() -> bool: return n.jugador.carga != null and c.cuerpo == null and absf(c.rapidez) < 1.5
	c.maletero.usado.connect(func() -> void: n.meter_en_maletero(c))
	c.motor.stream = Sonido.pista("motor", true)
	c.motor.unit_size = 5.0
	c.motor.max_distance = 45.0
	c.motor.volume_db = -10
	c.add_child(c.motor)
	c.claxon.stream = Sonido.pista("claxon")
	c.claxon.unit_size = 7.0
	c.claxon.max_distance = 60.0
	c.add_child(c.claxon)
	c.add_to_group("coches")
	n.add_child(c)
	return c


func sirena(si: bool) -> void:
	if si and luces.is_empty():
		for k in 2:
			var l := OmniLight3D.new()
			l.light_color = Color(.15, .3, 1) if k == 0 else Color(1, .1, .1)
			l.omni_range = 14
			l.position = Vector3(-.4 + .8 * k, 2, .3)
			add_child(l)
			luces.append(l)
		var s := AudioStreamPlayer3D.new()
		s.name = "SonidoSirena"
		s.stream = Sonido.pista("sirena", true)
		s.unit_size = 9.0
		s.max_distance = 90.0
		s.volume_db = -12
		add_child(s)
		s.play()
	elif not si:
		for l in luces:
			l.queue_free()
		luces.clear()
		if has_node("SonidoSirena"):
			get_node("SonidoSirena").queue_free()


func ocupar(j: Jugador) -> void:
	conductor = j
	collision_mask = 1 | 2 | 8
	deambula = false
	adelanta = 0.0
	ruta.clear()
	rapidez = 0.0
	motor.play()
	if nivel.noche and faros == null:
		faros = SpotLight3D.new()
		faros.position = Vector3(0, 1.1, -2.2)
		faros.rotation.x = -0.16
		faros.spot_range = 32
		faros.spot_angle = 34
		faros.light_energy = 14.0
		faros.light_color = Color(1, .93, .78)
		add_child(faros)


func soltar() -> void:
	conductor = null
	collision_mask = 1 | 2
	rapidez = 0.0
	motor.stop()


func _physics_process(dt: float) -> void:
	t += dt
	for k in luces.size():
		luces[k].light_energy = 5.0 if (int(t * 5.0) + k) % 2 == 0 else 0.0
	if haz:
		haz.visible = conductor == null and (persigue or not ruta.is_empty())
	if Juego.bloqueado or nivel.jugador == null:
		return
	var giro := 0.0
	if conductor:
		var e := conductor.entrada()
		var gas := -e.y
		if gas * rapidez < 0.0:
			rapidez = move_toward(rapidez, 0.0, (26.0 - 11.0 * (nivel.clima.mojado if nivel.clima else 0.0)) * dt)
		else:
			rapidez = move_toward(rapidez, gas * (maxima if gas > 0.0 else 7.0), (9.0 if gas != 0.0 else 5.0) * dt)
		giro = -e.x * clampf(absf(rapidez) / 7.0, 0.0, 1.0) * lerpf(2.1, 1.1, absf(rapidez) / maxima) * signf(rapidez) * (1.0 - .22 * (nivel.clima.mojado if nivel.clima else 0.0))
		motor.pitch_scale = 0.8 + absf(rapidez) / maxima * 1.6
	elif persigue:
		giro = _perseguir(dt)
	elif not ruta.is_empty():
		giro = _trafico(dt)
	else:
		return
	rotate_y(giro * dt)
	velocity = -global_basis.z * rapidez
	if absf(rapidez) > 0.05:
		move_and_slide()
		position.y = 0.0
		if get_slide_collision_count() > 0 and conductor:
			var n := get_slide_collision(0).get_normal()
			var frontal := absf(n.dot(global_basis.z))
			if frontal > 0.5:
				if absf(rapidez) > 6.0:
					Sonido.tocar("golpe", -8.0, 1.4)
					nivel.suceso("choque", global_position, 26.0)
				rapidez *= -0.15
			else:
				rapidez *= 1.0 - dt
	for k in ruedas.size():
		ruedas[k].rotate_object_local(Vector3.RIGHT, -rapidez * dt / 0.34) if k > 1 else ruedas[k].set("rotation", Vector3(ruedas[k].rotation.x - rapidez * dt / 0.34, clampf(giro * 0.35, -0.38, 0.38), 0))


func _hacia(p: Vector3) -> float:
	var l := global_transform.affine_inverse() * p
	return clampf(atan2(-l.x, -l.z) * 2.6, -2.4, 2.4)


func _trafico(dt: float) -> float:
	var p := ruta[i_ruta]
	if deambula:
		var llega := (p - global_position).dot(-global_basis.z) < .6 if p == parada else global_position.distance_to(p) < 5.5
		if llega:
			if p == parada:
				parada = Vector3.INF
			ruta.pop_front()
			if ruta.is_empty():
				(nivel as Ciudad).tramo(self)
			p = ruta[0]
	elif global_position.distance_to(p) < 5.5:
		i_ruta = (i_ruta + 1) % ruta.size()
		p = ruta[i_ruta]
	adelanta = maxf(adelanta - dt, 0.0)
	if adelanta > 0.0 and deambula:      # rodea lo que le corta el paso por el carril contrario
		p = global_position + Vector3(rumbo.x, 0, rumbo.y) * 7.0 if parada == Vector3.INF else p
		p -= global_basis.x * 3.4
	var g := _hacia(p)
	_mira -= dt
	if _mira <= 0.0:
		_mira = .15
		_meta = _velocidad_libre(g)
	var meta := _meta
	atascado = atascado + dt if meta == 0.0 and not en_rojo else 0.0
	bloqueo = bloqueo + dt if meta == 0.0 and not en_rojo else maxf(bloqueo - dt * 2.0, 0.0)
	if bloqueo > 7.0 and adelanta <= 0.0 and deambula:
		adelanta = 3.0
	if atascado > 3.5:
		atascado = randf_range(-6.0, 0.0)
		claxon.pitch_scale = randf_range(.85, 1.15)
		if not UI.automatico:
			claxon.play()
	rapidez = move_toward(rapidez, meta, (14.0 if meta < rapidez else 4.0) * dt)
	return g if rapidez > 0.3 else 0.0


## A cuánto puede ir: despacio en las curvas y 0 si tiene algo delante.
func _velocidad_libre(g: float) -> float:
	var inv := global_transform.affine_inverse()
	en_rojo = false
	var tope := crucero
	if deambula and parada != Vector3.INF:
		var f := (nivel as Ciudad).fase(parada_nodo, parada_eje)
		var falta := (parada - global_position).dot(-global_basis.z)
		if f >= 10.0 and falta < 26.0 and (f >= 12.5 or falta > 6.0):
			tope = 0.0 if falta < 1.0 else minf(crucero, sqrt(8.0 * falta))
			en_rojo = tope == 0.0
	var cerca := adelanta > 0.0
	for o: Node3D in get_tree().get_nodes_in_group("coches"):
		if o != self and global_position.distance_squared_to(o.global_position) < 76.0 and _delante(inv * o.global_position, cerca):
			en_rojo = en_rojo or (o as Coche).en_rojo
			return 0.0
	if _delante(inv * nivel.jugador.global_position):
		return 0.0
	# frena también ante la gente que cruza corriendo, si hay alguien cerca para verlo
	if global_position.distance_squared_to(nivel.jugador.global_position) < 4900.0:
		for n: Node3D in get_tree().get_nodes_in_group("npcs"):
			if global_position.distance_squared_to(n.global_position) < 60.0 and _delante(inv * n.global_position):
				return 0.0
	if cerca:
		return 4.0
	return minf(tope, 5.1) if absf(g) > 0.6 else tope


func _delante(l: Vector3, estrecho := false) -> bool:
	return l.z < 0.0 and l.z > (-5.2 if estrecho else -8.5) and absf(l.x) < (1.1 if estrecho else 1.6)


func _perseguir(dt: float) -> float:
	var j := nivel.jugador
	recalcular -= dt
	if recalcular <= 0.0:
		recalcular = 0.6
		camino = nivel.camino(global_position, j.global_position)
		i_camino = mini(2, camino.size())
	while i_camino < camino.size() and global_position.distance_to(camino[i_camino]) < 4.0:
		i_camino += 1
	var d := global_position.distance_to(j.global_position)
	var p := j.global_position if i_camino >= camino.size() else camino[i_camino]
	var g := _hacia(p)
	rapidez = move_toward(rapidez, 5.0 if absf(g) > 1.4 else 14.5, 9.0 * dt)
	if d < 5.0:
		rapidez = move_toward(rapidez, 0.0, 30.0 * dt)
		if (j.coche == null and d < 3.0) or (j.coche and absf(j.coche.rapidez) < 3.0):
			nivel.pillado(self)
	return g

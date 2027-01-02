# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Coche extends CharacterBody3D
## Coche arcade. Lo conduce el jugador o sigue una ruta de tráfico.

const COLORES := [Color(.5, .05, .04), Color(.75, .74, .7), Color(.05, .05, .06), Color(.08, .16, .3), Color(.3, .32, .34), Color(.5, .36, .1)]
var nivel: Nivel
var modelo: Node3D
var rapidez := 0.0
var maxima := 21.0
var camara_lejos := 7.5
var alcance := 3.6              ## Desde qué distancia se puede subir.
var ruta: Array[Vector3] = []
var i_ruta := 0
var conductor: Jugador
var policial := false
var cerrado := ""                 ## Si no está vacío, por qué no se puede subir nadie.
var persigue := false
var cuerpo: Npc                ## Lo que llevas en el maletero.
var maletero: Punto
var chapa: MeshInstance3D
var tapa: Node3D                ## Tapa del maletero, suelta mientras se abre.
var golpes: Array[Vector4] = []  ## Abolladuras: punto de la chapa y metros hundidos.
var dano := 0.0                 ## De 0 a 1: pierde fuerza y echa humo.
var empuje := Vector3.ZERO      ## Velocidad de patinazo tras un golpe.
var trompo := 0.0
var aturdido := 0.0             ## Segundos que se queda parado tras un choque.
var humo: CPUParticles3D
var _sin_golpes := 0.0
var _intermitentes: Node3D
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
var _clavado := 0.0
var _recula := 0.0
var bloqueo := 0.0              ## Segundos sin poder avanzar por otra causa.
var cae := false               ## Despeñándose.
var _vcae := Vector3.ZERO
var _desde := 0.0
var _en_el_aire := false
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
	c.chapa = c.modelo.find_child("Carroceria", true, false)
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
	c.maletero = Punto.crear("Meter en el maletero", 3.2, 3.2, Color.TRANSPARENT).hacer("maletero", c._ante_maletero)
	c.maletero.ilegal = true
	c.maletero.position.z = 2.0
	c.add_child(c.maletero)
	c.maletero.condicion = func() -> bool: return n.jugador.carga != null and c.cuerpo == null and absf(c.rapidez) < 1.5
	c.maletero.usado.connect(func() -> void: n.meter_en_maletero(c))
	var saca := Punto.crear("Sacar el cuerpo", 3.2, 3.0, Color.TRANSPARENT).hacer("sacar", c._ante_maletero)
	saca.ilegal = true
	saca.prioridad = 1
	saca.position.z = 2.0
	c.add_child(saca)
	saca.condicion = func() -> bool: return n.noche and n.jugador.carga == null and n.jugador.coche == null and c.cuerpo != null and absf(c.rapidez) < 1.5
	saca.usado.connect(func() -> void: n.sacar_del_maletero(c))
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


## Dónde se coloca quien trabaja en el maletero.
func _ante_maletero() -> Array:
	var z := global_basis.z
	return [global_transform * Vector3(0, .8, 2.92), z, true]


const BISAGRA := Vector3(0, 1.02, 1.45)


## Levanta la tapa: 0 cerrada, 1 abierta del todo.
func abrir_maletero(w: float) -> void:
	if w <= 0.001:
		if tapa:
			chapa.set_surface_override_material(0, tapa.get_meta("pintura"))
			tapa.queue_free()
			tapa = null
		return
	if tapa == null:
		tapa = Node3D.new()
		tapa.position = BISAGRA
		add_child(tapa)
		var pintura: ShaderMaterial = chapa.get_surface_override_material(0)
		tapa.set_meta("pintura", pintura)
		chapa.set_surface_override_material(0, Recursos.carroceria_abierta(pintura, false))
		var m := MeshInstance3D.new()
		m.mesh = chapa.mesh
		m.set_surface_override_material(0, Recursos.carroceria_abierta(pintura, true))
		var nada := StandardMaterial3D.new()
		nada.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		nada.albedo_color.a = 0.0
		m.set_surface_override_material(1, nada)
		m.position = -BISAGRA
		tapa.add_child(m)
		_pasar_golpes(m)
		var hueco := Recursos.caja_suelta(Vector3(1.42, .62, .84), Color(.035, .035, .04), .95)
		var dentro: StandardMaterial3D = Recursos.color(Color(.035, .035, .04), .95).duplicate()
		dentro.cull_mode = BaseMaterial3D.CULL_FRONT
		hueco.material_override = dentro
		hueco.position = Vector3(0, .70, 1.86) - BISAGRA
		var fijo := Node3D.new()
		fijo.name = "Hueco"
		tapa.add_child(fijo)
		fijo.add_child(hueco)
	tapa.rotation.x = -1.15 * w
	tapa.get_node("Hueco").rotation.x = 1.15 * w


## Borde trasero de la tapa, de donde se agarra, en el espacio del coche.
func borde_maletero() -> Vector3:
	return BISAGRA + Vector3(0, -.06, .74).rotated(Vector3.RIGHT, tapa.rotation.x if tapa else 0.0)


## Lo lleva alguien del tráfico corriente.
func con_gente() -> bool:
	return conductor == null and deambula and not ruta.is_empty()


## Al reaparecer lejos es otro coche: sin golpes ni humo.
func reparar() -> void:
	golpes.clear()
	for i in 4:
		chapa.set_instance_shader_parameter("golpe%d" % i, Vector4.ZERO)
	dano = 0.0
	aturdido = 0.0
	empuje = Vector3.ZERO
	trompo = 0.0
	_averia(false)
	if humo:
		humo.queue_free()
		humo = null
	collision_mask = 1 | 2


# --- Choques ---
func _pasar_golpes(m: MeshInstance3D) -> void:
	for i in golpes.size():
		m.set_instance_shader_parameter("golpe%d" % i, golpes[i])


## Hunde la chapa en [param en] (global). Los golpes cercanos se suman; con más de cuatro sitios, crece el más próximo.
func abollar(en: Vector3, fuerza: float) -> void:
	var l := global_transform.affine_inverse() * en
	l = Vector3(clampf(l.x, -.92, .92), clampf(l.y, .45, .85), clampf(l.z, -2.2, 2.2))
	if absf(l.x) / .92 > absf(l.z) / 2.2:
		l.x = .92 * signf(l.x)
	else:
		l.z = 2.2 * signf(l.z)
	var hondo := clampf(fuerza * .034, .04, .42)
	var i := -1
	for k in golpes.size():
		if i < 0 or Vector3(golpes[k].x, golpes[k].y, golpes[k].z).distance_to(l) < Vector3(golpes[i].x, golpes[i].y, golpes[i].z).distance_to(l):
			i = k
	if i >= 0 and (golpes.size() == 4 or Vector3(golpes[i].x, golpes[i].y, golpes[i].z).distance_to(l) < .7):
		golpes[i].w = minf(golpes[i].w + hondo * .6, .55)
	else:
		golpes.append(Vector4(l.x, l.y, l.z, hondo))
	_pasar_golpes(chapa)
	dano = minf(dano + fuerza * .016, 1.0)
	if dano > .55 and humo == null and not (UI.automatico and DisplayServer.get_name() == "headless"):
		_echar_humo()


func _echar_humo() -> void:
	humo = CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(.9, .9)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true      # sin esto, las que aún no han salido se ven como un disco negro
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = Recursos.mancha()
	q.material = m
	humo.mesh = q
	humo.amount = 22
	humo.lifetime = 2.6
	humo.direction = Vector3.UP
	humo.spread = 16.0
	humo.gravity = Vector3(.3, .6, 0)
	humo.initial_velocity_min = .5
	humo.initial_velocity_max = 1.1
	humo.scale_amount_min = .5
	humo.scale_amount_max = 1.5
	humo.angle_max = 360.0
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(.5, .5, .5, 0), Color(.42, .42, .42, .38), Color(.3, .3, .3, 0)])
	g.offsets = PackedFloat32Array([0, .2, 1])
	humo.color_ramp = g
	humo.position = Vector3(0, .95, -1.6)
	add_child(humo)


## Golpe de otro coche: se hunde, sale despedido y quien conduce se queda parado un momento.
func recibir_golpe(en: Vector3, hacia: Vector3, dv: float) -> void:
	hacia.y = 0.0
	hacia = hacia.normalized()
	empuje = (empuje + hacia * dv).limit_length(13.0)
	var r := en - global_position
	trompo = clampf(trompo + Vector3(r.x, 0, r.z).cross(hacia).y * dv * .16, -2.6, 2.6)
	if conductor:
		rapidez += hacia.dot(-global_basis.z) * dv
		empuje -= -global_basis.z * empuje.dot(-global_basis.z)
	else:
		rapidez = 0.0
		if ruta.is_empty():
			collision_mask |= SUELTO
	if dv > 1.2:
		abollar(en, dv * 1.7)
		if not conductor and not ruta.is_empty():
			aturdido = maxf(aturdido, 2.5 + dv * .5 if dano < .6 else 25.0)
			_averia(true)
			if not UI.automatico:
				claxon.pitch_scale = randf_range(.9, 1.1)
				claxon.play()


func _averia(si: bool) -> void:
	if si and _intermitentes == null:
		_intermitentes = Node3D.new()
		for v: Vector3 in [Vector3(-.78, .68, -2.16), Vector3(.78, .68, -2.16), Vector3(-.80, .78, 2.16), Vector3(.80, .78, 2.16)]:
			var l := MeshInstance3D.new()
			l.mesh = Recursos.malla_caja(Vector3(.16, .07, .10), Recursos.brillo(Color(1, .45, .05), 5.0))
			l.position = v
			_intermitentes.add_child(l)
		add_child(_intermitentes)
	elif not si and _intermitentes:
		_intermitentes.queue_free()
		_intermitentes = null


## Trozos de faro, cristal y chispas en el punto del golpe.
func _esquirlas(en: Vector3, fuerza: float) -> void:
	if UI.automatico and DisplayServer.get_name() == "headless":
		return
	for k in 2:
		var c := CPUParticles3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(.05, .012, .035) if k == 0 else Vector3(.008, .008, .09)
		b.material = Recursos.color(Color(.55, .58, .6), .12) if k == 0 else Recursos.brillo(Color(1, .7, .3), 8.0)
		c.mesh = b
		c.one_shot = true
		c.explosiveness = .95
		c.amount = int(clampf(fuerza * 3.0, 8, 40))
		c.lifetime = 1.1 if k == 0 else .45
		c.direction = Vector3.UP
		c.spread = 75.0
		c.initial_velocity_min = 1.5
		c.initial_velocity_max = 3.0 + fuerza * .25
		c.angle_max = 360.0
		c.scale_amount_min = .4
		c.emitting = true
		nivel.add_child(c)
		c.global_position = en
		c.finished.connect(c.queue_free)


## Reparte el choque según lo que ha tocado: otro coche sale empujado; una pared lo para en seco.
func _chocar(antes_v: Vector3) -> void:
	for i in get_slide_collision_count():
		var k := get_slide_collision(i)
		var n := k.get_normal()
		n.y = 0.0
		if n.length() < .3:
			continue
		n = n.normalized()
		var en := Vector3(k.get_position().x, .65, k.get_position().z)
		var o := k.get_collider() as Coche
		var v := (antes_v - (o.velocity if o else Vector3.ZERO)).dot(-n)
		if o and conductor and v < 2.0 and not o.conductor and not o is Aeronave and -conductor.entrada().y * rapidez > 0.0:
			_apartar(o, n)
			return
		if v < .25:
			continue
		if o:
			# masas iguales y choque casi plástico
			var dv := v * .58
			if v > 2.0 and _sin_golpes <= 0.0:
				_sin_golpes = .35
				_ruido_choque(en, v)
				o.recibir_golpe(en, -n, dv)
				abollar(en, dv * 1.5)
				nivel.suceso("choque", global_position, 26.0)
			else:
				o.empuje = o.empuje - n * maxf(0.0, v * .6 - o.empuje.dot(-n))
			if conductor:
				rapidez -= signf(rapidez) * minf(absf(rapidez), dv * absf(n.dot(global_basis.z)))
			else:
				empuje *= .5
		else:
			var frontal := absf(n.dot(global_basis.z))
			if v > 4.0 and _sin_golpes <= 0.0:
				_sin_golpes = .35
				_ruido_choque(en, v)
				abollar(en, v)
				if conductor:
					nivel.suceso("choque", global_position, 26.0)
			if conductor or persigue:
				if frontal > .5:
					rapidez *= -.15
					_recula = .8 if persigue else 0.0
				else:
					rapidez *= .985
			empuje = empuje.slide(n) * .8
		return


const SUELTO := 8 | 16 | 32      ## Empujado, choca con farolas y bancos, y con las barreras del muelle.
const EMPUJON := 4.0            ## A lo que se aparta un coche parado pisando a fondo contra él.


## Ya pegado a otro coche y acelerando: lo va moviendo, en vez de quedarse contra él como contra un muro.
func _apartar(o: Coche, n: Vector3) -> void:
	var lleva := o.velocity.dot(-n)
	var p := minf(lleva + 16.0 * get_physics_process_delta_time(), EMPUJON)
	o.empuje -= n * maxf(0.0, p - lleva)
	if o.ruta.is_empty():
		o.collision_mask |= SUELTO
	rapidez = signf(rapidez) * minf(absf(rapidez), maxf(p, lleva) + .3)


func _ruido_choque(en: Vector3, v: float) -> void:
	var d := en.distance_to(nivel.jugador.global_position)
	if d < 60.0:
		Sonido.tocar("choque" if v > 7.0 else "choque_leve", -2.0 - d * .35 if v > 7.0 else -5.0 - d * .35, randf_range(.9, 1.1))
	_esquirlas(en, v)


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


## Coloca a quien conduce donde se le vea. En un coche va dentro.
const PLAZA := Vector3(-.37, .17, .22)
var cabina: Node3D


func sentar(f: Figura) -> void:
	f.global_transform = modelo.global_transform * Transform3D(Basis(), PLAZA)
	f.asiento = .34
	f.timon = Vector3(0, .66, -.42)


func _levantar(f: Figura) -> void:
	f.asiento = 0.0
	f.timon = Vector3.ZERO
	f.transform = Transform3D(Basis(Vector3.UP, f.global_rotation.y), Vector3.ZERO)


## Cristales que dejan ver y un interior sencillo: solo en el coche que conduce el jugador.
func _ver_dentro(si: bool) -> void:
	if chapa == null:
		return
	if si and not chapa.has_meta("pintura"):
		var base: ShaderMaterial = chapa.get_surface_override_material(0)
		chapa.set_meta("pintura", base)
		chapa.set_surface_override_material(0, Recursos.carroceria_lunas(base))
	elif not si and chapa.has_meta("pintura"):
		chapa.set_surface_override_material(0, chapa.get_meta("pintura"))
		chapa.remove_meta("pintura")
	if si and cabina == null:
		cabina = Node3D.new()
		modelo.add_child(cabina)
		var tela := Color(.2, .19, .18)
		for q: Array in [[Vector3(0, .25, .1), Vector3(1.5, .06, 2.6), tela], [Vector3(0, .74, -.72), Vector3(1.42, .26, .42), Color(.03, .03, .032)],
				[Vector3(-.37, .40, .24), Vector3(.5, .14, .5), tela], [Vector3(.37, .40, .24), Vector3(.5, .14, .5), tela], [Vector3(-.37, .74, .53), Vector3(.48, .62, .13), tela], [Vector3(.37, .74, .53), Vector3(.48, .62, .13), tela],
				[Vector3(-.37, 1.12, .58), Vector3(.24, .15, .08), tela], [Vector3(.37, 1.12, .58), Vector3(.24, .15, .08), tela], [Vector3(0, .62, 1.3), Vector3(1.36, .5, .2), tela]]:
			var m := Recursos.caja_suelta(q[1], q[2], .9)
			m.position = q[0]
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cabina.add_child(m)
		var v := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = .155
		t.outer_radius = .185
		t.rings = 20
		t.ring_segments = 6
		t.material = Recursos.color(Color(.02, .02, .02), .6)
		v.mesh = t
		v.position = PLAZA + Vector3(0, .66, -.42)
		v.rotation.x = 1.15
		cabina.add_child(v)
	if cabina:
		cabina.visible = si


## Por dónde se baja, o INF si no hay sitio.
func salida() -> Vector3:
	for l: Vector3 in [Vector3(-1.7, 0, 0), Vector3(1.7, 0, 0), Vector3(0, 0, 3.2), Vector3(0, 0, -3.2)]:
		var p := global_transform * l
		if nivel.libre(p):
			return p
	return Vector3.INF


func ocupar(j: Jugador) -> void:
	conductor = j
	collision_mask = 1 | 2 | 8 | 16 | 32
	deambula = false
	aturdido = 0.0
	_averia(false)
	adelanta = 0.0
	ruta.clear()
	rapidez = 0.0
	j.figura.visible = true
	_ver_dentro(true)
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
	if conductor:
		_levantar(conductor.figura)
	_ver_dentro(false)
	conductor = null
	collision_mask = 1 | 2 | 8 | 16 | 32
	rapidez = 0.0
	velocity = Vector3.ZERO
	motor.stop()


var _sobra := 0.0
var _paso := randi() % 2


func _physics_process(dt: float) -> void:
	t += dt
	for k in luces.size():
		luces[k].light_energy = 5.0 if (int(t * 5.0) + k) % 2 == 0 else 0.0
	if haz:
		haz.visible = conductor == null and (persigue or not ruta.is_empty())
	if Juego.bloqueado or nivel.jugador == null:
		return
	if cae:
		_caer(dt)
		return
	# el tráfico lejano avanza a la mitad de pasos y sin buscar choques: lleva su carril y ya frena ante lo que tiene delante
	var lejos := conductor == null and not persigue and aturdido <= 0.0 and not ruta.is_empty() and empuje == Vector3.ZERO and trompo == 0.0 and not _cerca_del_jugador()
	if lejos:
		_sobra += dt
		_paso += 1
		if _paso % 2 != 0:
			return
		dt = _sobra
		_sobra = 0.0
	var giro := 0.0
	_sin_golpes -= dt
	var patina := empuje.length() > .05 or absf(trompo) > .02
	if aturdido > 0.0:
		aturdido -= dt
		if _intermitentes:
			_intermitentes.visible = fmod(t, .8) < .42
		if aturdido <= 0.0:
			_averia(false)
	if conductor:
		var e := conductor.entrada()
		var gas := -e.y
		if gas * rapidez < 0.0:
			rapidez = move_toward(rapidez, 0.0, (26.0 - 11.0 * (nivel.clima.mojado if nivel.clima else 0.0)) * dt)
		else:
			rapidez = move_toward(rapidez, gas * (maxima * (1.0 - .45 * dano) if gas > 0.0 else 7.0), (9.0 if gas != 0.0 else 5.0) * dt)
		giro = -e.x * clampf(absf(rapidez) / 7.0, 0.0, 1.0) * lerpf(2.1, 1.1, absf(rapidez) / maxima) * signf(rapidez) * (1.0 - .22 * (nivel.clima.mojado if nivel.clima else 0.0))
		motor.pitch_scale = 0.8 + absf(rapidez) / maxima * 1.6
	elif aturdido > 0.0:
		rapidez = move_toward(rapidez, 0.0, 12.0 * dt)
	elif persigue:
		giro = _perseguir(dt)
	elif not ruta.is_empty():
		giro = _trafico(dt)
	elif not patina:
		return
	rotate_y((giro + trompo) * dt)
	velocity = -global_basis.z * rapidez + empuje
	empuje = empuje.move_toward(Vector3.ZERO, (7.5 - 3.5 * (nivel.clima.mojado if nivel.clima else 0.0)) * dt)
	trompo = move_toward(trompo, 0.0, 3.2 * dt)
	var antes_v := velocity
	if absf(rapidez) > 0.05 or patina:
		if global_position.x < -256.0:
			if conductor and _borde_del_cortado():
				_despenarse()
				return
			var v := nivel.ladera(global_position, Vector3(velocity.x, 0, velocity.z), 2.6, .75)
			if nivel.suelo(global_position + v.normalized() * 2.6) < -.35:      # al río no se entra
				v = Vector3.ZERO
			if v.length() < velocity.length() * .7:
				rapidez *= .8
			velocity = v
		if lejos:
			global_position += velocity * dt
		else:
			move_and_slide()
		_asentar()
		if not lejos and get_slide_collision_count() > 0 and (conductor or patina or persigue):
			_chocar(antes_v)
	for k in ruedas.size():
		ruedas[k].rotate_object_local(Vector3.RIGHT, -rapidez * dt / 0.34) if k > 1 else ruedas[k].set("rotation", Vector3(ruedas[k].rotation.x - rapidez * dt / 0.34, clampf(giro * 0.35, -0.38, 0.38), 0))


# --- Despeñarse ---
## Delante no hay cuesta sino vacío, y va lo bastante rápido para no quedarse en el borde.
func _borde_del_cortado() -> bool:
	var v := Vector3(velocity.x, 0, velocity.z)
	if v.length() < 2.0:
		return false
	var p := global_position
	return nivel.suelo(p) - nivel.suelo(p + v.normalized() * 4.0) > 5.0


func _despenarse() -> void:
	cae = true
	_en_el_aire = false
	_desde = global_position.y
	_vcae = Vector3(velocity.x, 0, velocity.z)
	_vcae = _vcae.normalized() * maxf(_vcae.length(), 6.0)      # lo justo para separarse de la pared
	motor.pitch_scale = 2.2
	Sonido.tocar("latido", 2.0)


func _caer(dt: float) -> void:
	var s := nivel.suelo(global_position)
	var morro := 1.0 if _vcae.dot(-global_basis.z) >= 0.0 else -1.0
	if not _en_el_aire:      # las ruedas de delante ya cuelgan
		global_position += _vcae * dt
		global_position.y = maxf(global_position.y - dt * 1.5, nivel.suelo(global_position) if nivel.suelo(global_position) > _desde - 1.0 else -INF)
		rotate_object_local(Vector3.RIGHT, -morro * .5 * dt)
		_en_el_aire = nivel.suelo(global_position) < _desde - 2.5
		return
	_vcae.y -= 11.0 * dt
	global_position += _vcae * dt
	rotate_object_local(Vector3.RIGHT, -morro * .95 * dt)
	rotate_object_local(Vector3.BACK, .35 * dt)
	var agua := s < -.35
	if global_position.y <= maxf(s, -.6) + .5:
		global_position.y = maxf(s, -.6) + .5
		_destrozarse(agua)


func _destrozarse(agua: bool) -> void:
	cae = false
	var j := conductor
	if j:
		j.figura.visible = false
	var metros := _desde - global_position.y
	rapidez = 0.0
	velocity = Vector3.ZERO
	for p: Vector3 in [Vector3(-.5, .7, -2.2), Vector3(.9, .7, .2), Vector3(-.9, .7, -.6), Vector3(.3, .7, 2.2)]:
		for k in 3:
			abollar(global_transform * p, 14.0)
	dano = 1.0
	motor.stop()
	Sonido.tocar("splash" if agua else "choque", 4.0, .8)
	Sonido.tocar("estallido", 2.0)
	_soltar_piezas()
	if not agua:
		_bola_de_fuego()
	_esquirlas(global_position + Vector3.UP * .6, 20.0)
	set_physics_process(false)
	var w: Tween = null
	if agua:
		w = create_tween()
		w.tween_property(self, "position:y", -4.5, 3.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if j:
		Juego.bloqueado = true
		UI.sacudir()
	await get_tree().create_timer(2.2).timeout
	if not is_inside_tree() or not is_instance_valid(nivel):
		return
	if w:
		w.kill()
	if j and is_instance_valid(j):
		j.abandonar()
		j.velocity = Vector3.ZERO
		nivel.accidentado(self, metros)
		await get_tree().create_timer(.3).timeout      # ya en negro
	if not is_inside_tree() or not nivel is Ciudad:
		return
	# el que queda al volver a empezar es otro igual: los encargos siguen contando con él
	_rehacer()
	(nivel as Ciudad).grua(self)


## Ruedas, puertas y chapas sueltas que ruedan por el suelo.
func _soltar_piezas() -> void:
	for r in ruedas:
		r.visible = false
	for k in 10:
		var c := RigidBody3D.new()
		c.collision_layer = 0
		c.collision_mask = 1 | 128
		var f := CollisionShape3D.new()
		var m := MeshInstance3D.new()
		if k < 4:
			var cil := CylinderMesh.new()
			cil.top_radius = .33
			cil.bottom_radius = .33
			cil.height = .22
			cil.radial_segments = 18
			cil.material = Recursos.color(Color(.03, .03, .03), .9)
			m.mesh = cil
			var fc := CylinderShape3D.new()
			fc.radius = .33
			fc.height = .22
			f.shape = fc
		else:
			var t3 := Vector3(.9, .07, .7) if k < 7 else Vector3(.5, .05, .3)
			m.mesh = Recursos.malla_caja(t3, Recursos.color(Color(.62, .63, .65) if policial else Color(.3, .31, .33), .45))
			var fb := BoxShape3D.new()
			fb.size = t3
			f.shape = fb
		c.add_child(f)
		c.add_child(m)
		nivel.add_child(c)
		c.global_transform = global_transform * Transform3D(Basis(Vector3.BACK, PI / 2) if k < 4 else Basis(Vector3.UP, k), Vector3((-1.0 if k % 2 else 1.0) * 1.0, .8, -1.5 + (k % 4)))
		c.linear_velocity = Vector3(randf_range(-5, 5), randf_range(3, 8), randf_range(-5, 5))
		c.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		nivel.get_tree().create_timer(12.0).timeout.connect(c.queue_free)


func _rehacer() -> void:
	reparar()
	for r in ruedas:
		r.visible = true
	rotation = Vector3.ZERO
	rapidez = 0.0
	_vcae = Vector3.ZERO
	set_physics_process(true)


func _bola_de_fuego() -> void:
	if UI.automatico and DisplayServer.get_name() == "headless":
		return
	for q: Array in [[Color(1, .55, .12), 26, 1.0, 9.0, 3.2], [Color(.06, .055, .05), 30, 4.5, 4.5, 5.5]]:
		var p := CPUParticles3D.new()
		var b := QuadMesh.new()
		b.size = Vector2.ONE * q[4]
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = Recursos.mancha()
		if q[0].r > .5:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		b.material = m
		p.mesh = b
		p.amount = q[1]
		p.lifetime = q[2]
		p.one_shot = true
		p.explosiveness = .9
		p.direction = Vector3.UP
		p.spread = 80.0
		p.gravity = Vector3(0, 1.5, 0)
		p.initial_velocity_min = q[3] * .3
		p.initial_velocity_max = q[3]
		p.damping_min = 3.0
		p.damping_max = 5.0
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(q[0], .0), Color(q[0], .9), Color(q[0], 0)])
		g.offsets = PackedFloat32Array([0, .08, 1])
		p.color_ramp = g
		p.position = Vector3(0, 1.5, 0)
		add_child(p)
		p.emitting = true


## Altura y cabeceo según la cuesta (solo la hay en el puente y en la playa).
func _asentar() -> void:
	var s := nivel.suelo(global_position)
	position.y = maxf(s, -.6)
	var f := -global_basis.z
	f.y = 0.0
	f = f.normalized() * 1.4
	var cuesta := 0.0
	if s != 0.0 or absf(global_position.x) > 250.0:
		cuesta = atan2(nivel.suelo(global_position + f) - nivel.suelo(global_position - f), 2.8)
	var ladeo := 0.0
	if global_position.x < -256.0:
		var l := f.cross(Vector3.UP) * .6
		ladeo = atan2(nivel.suelo(global_position + l) - nivel.suelo(global_position - l), 1.7)
	rotation = Vector3(clampf(cuesta, -.4, .4), rotation.y, clampf(ladeo, -.35, .35))


func _hacia(p: Vector3) -> float:
	var l := global_transform.affine_inverse() * p
	return clampf(atan2(-l.x, -l.z) * 2.6, -2.4, 2.4)


func _cerca_del_jugador() -> bool:
	return nivel.jugador.mira or global_position.distance_squared_to(nivel.jugador.global_position) <= 4900.0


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
	if bloqueo > 13.0 and deambula:      # ni rodeándolo: hace sitio marcha atrás
		bloqueo = 5.0
		_recula = 1.6
	# empotrado contra algo tras un choque: recula girando y vuelve a intentarlo
	_clavado = _clavado + dt if _cerca_del_jugador() and rapidez > 1.0 and get_real_velocity().length() < .4 else maxf(_clavado - dt, 0.0)
	if _clavado > 1.0:
		_clavado = 0.0
		_recula = 1.8
	if _recula > 0.0:
		_recula -= dt
		rapidez = move_toward(rapidez, -2.6, 8.0 * dt)
		return -g * .5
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
			tope = 0.0 if falta < 1.3 else minf(crucero, sqrt(8.0 * (falta - 1.0)))
			en_rojo = tope == 0.0
	var cerca := adelanta > 0.0
	for o: Node3D in get_tree().get_nodes_in_group("coches"):
		if o != self and global_position.distance_squared_to(o.global_position) < 76.0 and _delante(inv * o.global_position, cerca):
			# el rojo se hereda en la cola, no de quien viene de frente: dos morro con morro se lo contagiaban para siempre
			en_rojo = en_rojo or ((o as Coche).en_rojo and o.global_basis.z.dot(global_basis.z) > .5)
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
	while i_camino < camino.size() and Vector2(global_position.x - camino[i_camino].x, global_position.z - camino[i_camino].z).length() < 4.0:
		i_camino += 1
	var d := global_position.distance_to(j.global_position)
	var p := j.global_position if i_camino >= camino.size() else camino[i_camino]
	var g := _hacia(p)
	if _recula > 0.0:
		_recula -= dt
		rapidez = move_toward(rapidez, -4.0, 12.0 * dt)
		return -g * .5
	rapidez = move_toward(rapidez, 5.0 if absf(g) > 1.4 else 14.5, 9.0 * dt)
	if d < 5.0:
		rapidez = move_toward(rapidez, 0.0, 30.0 * dt)
		if (j.coche == null and d < 3.0) or (j.coche and absf(j.coche.rapidez) < 3.0):
			nivel.pillado(self)
	return g

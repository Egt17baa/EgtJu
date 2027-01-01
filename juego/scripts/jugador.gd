# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Jugador extends CharacterBody3D
## Protagonista en tercera persona: a pie, agachado, cargando un cuerpo o al volante.

var nivel: Nivel
var figura := Figura.new()
var brazo := SpringArm3D.new()
var camara := Camera3D.new()
var forma := CollisionShape3D.new()
var guinada := 0.0
var cabeceo := -0.28
var agachado := false
var aguante := 1.0
var agotado := false
var ruido := 0.0               ## Metros a los que se oyen tus pasos.
var camina := false            ## Ritmo elegido: caminar en vez de trotar.
var coche: Coche
var carga: Npc
var progreso := 0.0
var ilegal := false            ## Está haciendo algo que no debería verse.
var objetivo_accion: Punto
var trabajo: Punto             ## Lo que está haciendo: se empieza con un toque y se deja al moverse.
var gesto: Gesto
var _colocado := false
var _limite := .9
var _t_coloca := 0.0
var _neutro := false
var _mirado := 0.0
var paso := 0.0
var soltado := true


static func crear(n: Nivel, ropa: String, pos: Vector3, giro := 0.0) -> Jugador:
	var j := Jugador.new()
	j.nivel = n
	j.position = pos
	j.guinada = giro
	j.collision_layer = 4
	j.collision_mask = 1 | 2 | 8
	j.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var c := CapsuleShape3D.new()
	c.radius = 0.32
	c.height = 1.7
	j.forma.shape = c
	j.forma.position.y = 0.88
	j.add_child(j.forma)
	j.add_child(j.figura)
	j.figura.vestir(ropa)
	j.figura.rotation.y = giro
	var esf := SphereShape3D.new()
	esf.radius = 0.25
	j.brazo.shape = esf
	j.brazo.collision_mask = 1
	j.brazo.spring_length = 4.3
	j.brazo.top_level = true
	j.brazo.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	j.brazo.add_child(j.camara)
	j.camara.fov = 68
	j.camara.far = 330
	j.add_child(j.brazo)
	n.add_child(j)
	j.camara.make_current()
	return j


func entrada() -> Vector2:
	var v := Input.get_vector("izquierda", "derecha", "adelante", "atras") + Juego.mover
	return v.limit_length(1.0)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Juego.girar += e.relative * 0.0026


func _process(dt: float) -> void:
	var pad := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if pad.length() > 0.2:
		Juego.girar += pad * dt * 2.6
	_mirado = 1.5 if Juego.girar.length() > .002 else maxf(_mirado - dt, 0.0)
	if not Juego.bloqueado:
		guinada -= Juego.girar.x * Juego.sensibilidad
		cabeceo = clampf(cabeceo - Juego.girar.y * Juego.sensibilidad, -1.25, 0.35)
	Juego.girar = Vector2.ZERO
	var foco: Vector3 = (coche if coche else self).get_global_transform_interpolated().origin
	foco.y += 1.9 if coche else (1.05 if agachado else 1.55)
	if coche and absf(coche.rapidez) > 3.0:
		var detras := coche.rotation.y + (PI if coche.rapidez < -3.0 else 0.0)
		guinada = lerp_angle(guinada, detras, dt * 1.6)
	brazo.global_position = brazo.global_position.lerp(foco, minf(dt * 18.0, 1.0)) if brazo.global_position.distance_to(foco) < 12.0 else foco
	brazo.rotation = Vector3(cabeceo, guinada, 0)
	_repasar_trabajo()
	# la cámara se acerca y se ladea para que se vea lo que hacen las manos
	var cerca := gesto != null and trabajo != null and trabajo.duracion >= 2.0
	if cerca and _mirado <= 0.0 and not Juego.bloqueado:
		var base := figura.global_rotation.y
		guinada = lerp_angle(guinada, base + (.95 if angle_difference(base, guinada) > 0.0 else -.95), minf(dt * 1.5, 1.0))
		cabeceo = lerpf(cabeceo, -.34, minf(dt * 1.5, 1.0))
	brazo.spring_length = lerpf(brazo.spring_length, 7.5 if coche else (3.3 if cerca else 4.3), minf(dt * (2.0 if cerca else 4.0), 1.0))


## El punto puede desaparecer a mitad de trabajo (un testigo que cuelga, un nivel que se cierra).
func _repasar_trabajo() -> void:
	if not is_instance_valid(trabajo):
		trabajo = null
		if gesto:
			dejar_trabajo()


func _physics_process(dt: float) -> void:
	_repasar_trabajo()
	if Juego.bloqueado:
		figura.animar(dt, 0.0)
		if trabajo == null:
			progreso = 0.0
		ilegal = false
		soltado = false
		return
	if not Input.is_action_pressed("accion"):
		soltado = true
	if Input.is_action_just_pressed("coche"):
		if coche:
			bajar()
		elif carga == null:
			dejar_trabajo()
			_subir_cercano()
	if coche:
		global_position = coche.global_position
	else:
		_andar(dt)
	_interactuar(dt)


func _andar(dt: float) -> void:
	if Input.is_action_just_pressed("agachar"):
		if carga:
			if trabajo:
				dejar_trabajo()
			if carga:
				soltar_cuerpo()
		else:
			agachado = not agachado
	var e := Vector2.ZERO if trabajo else entrada()
	var dir := Vector3(e.x, 0, e.y).rotated(Vector3.UP, guinada)
	if Input.is_action_just_pressed("ritmo"):
		camina = not camina
		UI.aviso("Caminas: nadie oye tus pasos." if camina else "Trotas.")
	if e.length() < .2:
		Juego.correr_fijo = false
	var corre := (Input.is_action_pressed("correr") or Juego.correr_fijo) and e.length() > 0.3 and not agotado and carga == null
	# tres ritmos: caminar (o inclinar poco la palanca), trotar y correr
	var despacio := camina or e.length() < .55
	if corre:
		agachado = false
	aguante = clampf(aguante + (-dt / 9.0 if corre else dt / (3.5 if e.length() < .2 else (5.0 if despacio else 8.0))), 0.0, 1.0)
	if aguante <= 0.0:
		agotado = true
		Juego.correr_fijo = false
	elif aguante > 0.35:
		agotado = false
	var v := 6.6 if corre else (1.9 if agachado else (1.75 if despacio else 3.6))
	if e.length() > .2:
		dir = dir.normalized()
	if carga:
		v = 2.3
	ruido = 0.0 if e.length() < .2 or agachado else (6.0 if corre else (0.0 if despacio else 2.4))
	velocity = _colocarse(dt) if trabajo else velocity.move_toward(dir * v, dt * 34.0)
	move_and_slide()
	position.y = 0.0
	var r := velocity.length()
	if r > 0.3 and trabajo == null:
		figura.rotation.y = lerp_angle(figura.rotation.y, atan2(-velocity.x, -velocity.z), minf(dt * 11.0, 1.0))
		paso += r * dt
		if paso > (2.1 if corre else (.78 if despacio and not agachado else 1.4)):
			paso = 0.0
			Sonido.tocar("paso", -20.0 if agachado else (-6.0 if corre else (-17.0 if despacio else -12.0)), randf_range(0.85, 1.15))
	figura.position.y = move_toward(figura.position.y, nivel.altura(global_position), dt * .6)
	figura.agachado = move_toward(figura.agachado, 1.0 if agachado and trabajo == null else 0.0, dt * 5.0)
	figura.cargando = carga != null
	figura.animar(dt, r)


func _interactuar(dt: float) -> void:
	if trabajo:
		_trabajar(dt)
		return
	var mejor: Punto = null
	var dist := INF
	var rango := -99
	for q: Punto in get_tree().get_nodes_in_group("puntos"):
		var d := Vector2(q.global_position.x - global_position.x, q.global_position.z - global_position.z).length()
		if d < q.radio * (1.6 if coche else 1.0) and (q.prioridad > rango or (q.prioridad == rango and d < dist)) and q.disponible(self):
			mejor = q
			rango = q.prioridad
			dist = d
	objetivo_accion = mejor
	ilegal = false
	progreso = 0.0
	if mejor and soltado and Input.is_action_pressed("accion"):
		if mejor.duracion > 0.0:
			_empezar(mejor)
		elif Input.is_action_just_pressed("accion"):
			soltado = false
			Sonido.tocar("clic")
			mejor.usar()


func _empezar(q: Punto) -> void:
	trabajo = q
	objetivo_accion = q
	_colocado = q.gesto == "" or coche != null
	_t_coloca = 0.0
	_neutro = false
	if coche or q.gesto == "":
		return
	if q.gesto in Gesto.LARGOS and carga:
		# vuelve a empezar con el cuerpo al hombro
		if q.resto:
			q.resto["mundo"].queue_free()
			q.resto = {}
			nivel.cerrar_fosa()
		q.avance = 0.0
		q.radio = 3.2
	if q.haz:
		q.haz.visible = false


## Da los pasos que faltan hasta el sitio de trabajo y se encara con él. Devuelve la velocidad.
func _colocarse(dt: float) -> Vector3:
	if _colocado or trabajo.gesto == "":
		return Vector3.ZERO
	var s: Array = trabajo.sitio()
	var en: Vector3 = s[0]
	var cara: Vector3 = s[1]
	var aqui := Vector3(global_position.x, 0, global_position.z)
	en.y = 0.0
	var meta := aqui
	var frente := en - aqui
	if s.size() > 2:
		meta = en
		frente = -cara
	elif Gesto.DIST.has(trabajo.gesto):
		var d: float = Gesto.DIST[trabajo.gesto]
		if cara != Vector3.ZERO:
			meta = en + cara * d
			frente = -cara
		else:
			meta = en + (aqui - en).normalized() * d
	var falta := meta - aqui
	if _t_coloca == 0.0:
		_limite = maxf(.9, falta.length() / 3.0 + .5)
	_t_coloca += dt
	var rumbo := atan2(-frente.x, -frente.z) if frente.length() > .05 else figura.rotation.y
	figura.rotation.y = lerp_angle(figura.rotation.y, rumbo, minf(dt * 12.0, 1.0))
	if (falta.length() < .04 and absf(angle_difference(figura.rotation.y, rumbo)) < .06) or _t_coloca > _limite:
		_colocado = true
		if s.size() > 2 and falta.length() > .1 and nivel.libre(meta):      # algo cortaba el paso: el gesto solo cuadra en su sitio
			global_position = Vector3(meta.x, 0, meta.z)
			reset_physics_interpolation()
		figura.rotation.y = rumbo
		_abrir_gesto()
		return Vector3.ZERO
	return falta.normalized() * minf(3.0, falta.length() / dt)


func _abrir_gesto() -> void:
	var q := trabajo
	if gesto and is_instance_valid(gesto) and not gesto.saliendo:
		gesto.acabar(false)
	gesto = Gesto.crear(q.gesto, figura, nivel, q.duracion, q.resto)
	if q.gesto in Gesto.LARGOS:
		if carga:
			var n := quitar_carga()
			n.reparent(nivel)
			q.set_meta("cuerpo", n)
		gesto.cuerpo = q.get_meta("cuerpo", null)
	elif q.gesto in ["maletero", "sacar"]:
		gesto.coche = q.get_parent()
		gesto.cuerpo = carga if q.gesto == "maletero" else gesto.coche.cuerpo
	elif q.gesto == "cargar":
		gesto.cuerpo = q.get_parent()
	progreso = q.avance


func _trabajar(dt: float) -> void:
	var q := trabajo
	if not is_instance_valid(q) or q.is_queued_for_deletion():
		trabajo = null
		dejar_trabajo()
		return
	var e := entrada().length()
	_neutro = _neutro or e < .2
	var d := Vector2(q.global_position.x - global_position.x, q.global_position.z - global_position.z).length()
	var aparta := _neutro and e > .5 and coche == null and not (gesto and gesto.fijo)
	if aparta or d > maxf(q.radio * 1.7, 3.0) or not q.disponible(self):
		dejar_trabajo()
		return
	ilegal = q.ilegal
	if not _colocado:
		return
	progreso = minf(progreso + dt / q.duracion, 1.0)
	if gesto:
		gesto.avanzar(progreso)
	if progreso >= 1.0:
		trabajo = null
		progreso = 0.0
		ilegal = false
		soltado = false
		objetivo_accion = null
		var g := gesto
		gesto = null
		if g:
			g.acabar(true)
		q.usar()


func dejar_trabajo() -> void:
	var q := trabajo
	trabajo = null
	ilegal = false
	soltado = false
	if gesto:
		gesto.acabar(false)
		if is_instance_valid(q) and q.gesto in Gesto.LARGOS:
			q.avance = maxf(progreso, gesto.al_suelo() / q.duracion)
			q.resto = {"mundo": gesto.mundo, "piezas": gesto.piezas}
			q.radio = 1.6      # deja sitio para «Cargar el cuerpo»
			gesto = null
			nivel.cuerpo_soltado()
	gesto = null
	progreso = 0.0
	if is_instance_valid(q) and q.haz:
		q.haz.visible = true


func coche_cercano() -> Coche:
	var mejor: Coche = null
	var dist := 3.6
	for c: Coche in get_tree().get_nodes_in_group("coches"):
		var d := c.global_position.distance_to(global_position)
		if d < dist and not c.persigue and c.conductor == null and absf(c.rapidez) < 5.0 and c.visible:
			mejor = c
			dist = d
	return mejor


func _subir_cercano() -> void:
	var c := coche_cercano()
	if c == null:
		return
	if not nivel.puede_subir(c):
		return
	if c.con_gente():
		nivel.desalojar(c)
	coche = c
	agachado = false
	c.ocupar(self)
	forma.disabled = true
	figura.visible = false
	guinada = c.rotation.y
	brazo.add_excluded_object(c.get_rid())


func bajar() -> void:
	if coche == null or absf(coche.rapidez) > 6.0:
		return
	var c := coche
	for l: Vector3 in [Vector3(-1.7, 0, 0), Vector3(1.7, 0, 0), Vector3(0, 0, 3.2), Vector3(0, 0, -3.2)]:
		var p := c.global_transform * l
		if nivel.libre(p):
			c.soltar()
			coche = null
			global_position = Vector3(p.x, 0, p.z)
			velocity = Vector3.ZERO
			reset_physics_interpolation()
			forma.disabled = false
			figura.visible = true
			return
	UI.aviso("Aquí no puedes abrir la puerta.")


func coger(n: Npc) -> void:
	carga = n
	agachado = false
	n.reparent(figura, false)
	n.visible = true
	n.figura.inerte(1.0)
	n.transform = Gesto.AL_HOMBRO


func soltar_cuerpo() -> void:
	var n := quitar_carga()
	n.reparent(nivel, false)
	n.figura.inerte(0.0)
	n.global_transform = Transform3D(Basis(Vector3.UP, figura.global_rotation.y), global_position + Vector3(0, nivel.altura(global_position), 0)) * Gesto.tendido(Vector3(0, .17, -.55), PI / 2)
	nivel.cuerpo_soltado()


func quitar_carga() -> Npc:
	var n := carga
	carga = null
	return n

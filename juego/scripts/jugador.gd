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
	brazo.spring_length = lerpf(brazo.spring_length, 7.5 if coche else 4.3, minf(dt * 4.0, 1.0))


func _physics_process(dt: float) -> void:
	if Juego.bloqueado:
		figura.animar(dt, 0.0)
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
			_subir_cercano()
	if coche:
		global_position = coche.global_position
	else:
		_andar(dt)
	_interactuar(dt)


func _andar(dt: float) -> void:
	if Input.is_action_just_pressed("agachar"):
		if carga:
			soltar_cuerpo()
		else:
			agachado = not agachado
	var e := entrada()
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
	if progreso > 0.0:
		dir *= 0.0
	ruido = 0.0 if e.length() < .2 or agachado else (6.0 if corre else (0.0 if despacio else 2.4))
	velocity = velocity.move_toward(dir * v, dt * 34.0)
	move_and_slide()
	position.y = 0.0
	var r := velocity.length()
	if r > 0.3:
		figura.rotation.y = lerp_angle(figura.rotation.y, atan2(-velocity.x, -velocity.z), minf(dt * 11.0, 1.0))
		paso += r * dt
		if paso > (2.1 if corre else (.78 if despacio and not agachado else 1.4)):
			paso = 0.0
			Sonido.tocar("paso", -20.0 if agachado else (-6.0 if corre else (-17.0 if despacio else -12.0)), randf_range(0.85, 1.15))
	figura.position.y = move_toward(figura.position.y, nivel.altura(global_position), dt * .6)
	figura.agachado = move_toward(figura.agachado, 1.0 if agachado else 0.0, dt * 5.0)
	figura.cargando = carga != null
	figura.trabajando = progreso > 0.0
	figura.animar(dt, r)


func _interactuar(dt: float) -> void:
	var mejor: Punto = null
	var dist := INF
	var rango := -99
	for q: Punto in get_tree().get_nodes_in_group("puntos"):
		var d := Vector2(q.global_position.x - global_position.x, q.global_position.z - global_position.z).length()
		if d < q.radio * (1.6 if coche else 1.0) and (q.prioridad > rango or (q.prioridad == rango and d < dist)) and q.disponible(self):
			mejor = q
			rango = q.prioridad
			dist = d
	if mejor != objetivo_accion:
		progreso = 0.0
		objetivo_accion = mejor
	ilegal = false
	if mejor and soltado:
		if mejor.duracion <= 0.0:
			if Input.is_action_just_pressed("accion"):
				soltado = false
				Sonido.tocar("clic")
				mejor.usar()
		elif Input.is_action_pressed("accion"):
			ilegal = mejor.ilegal
			progreso += dt / mejor.duracion
			if progreso >= 1.0:
				progreso = 0.0
				soltado = false
				mejor.usar()
		else:
			progreso = 0.0
	else:
		progreso = 0.0


func coche_cercano() -> Coche:
	var mejor: Coche = null
	var dist := 3.6
	for c: Coche in get_tree().get_nodes_in_group("coches"):
		var d := c.global_position.distance_to(global_position)
		if d < dist and not c.persigue and c.conductor == null:
			mejor = c
			dist = d
	return mejor


func _subir_cercano() -> void:
	var c := coche_cercano()
	if c == null:
		return
	if not nivel.puede_subir(c):
		return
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
	n.position = Vector3(0, 1.0, -0.45)
	n.rotation = Vector3(0, PI / 2, 0)
	n.figura.position = Vector3(0, 0, 0.9)


func soltar_cuerpo() -> void:
	var n := quitar_carga()
	n.reparent(nivel, false)
	n.position = global_position
	n.rotation = Vector3.ZERO
	n.figura.position = Vector3(0, .16, 0)
	nivel.cuerpo_soltado()


func quitar_carga() -> Npc:
	var n := carga
	carga = null
	return n

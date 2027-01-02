# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Jugador extends CharacterBody3D
## Protagonista en tercera persona: a pie, agachado, cargando un cuerpo o al volante.

var nivel: Nivel
var figura := Figura.new()
var brazo := SpringArm3D.new()
var radio := RadioCoche.new()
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
var piso := NAN                ## Altura fija cuando está dentro de un edificio o en una azotea.
var nada := false              ## En el agua, sin hacer pie.
var _hondo := 0.0
var _brazada := 0.0
var salud := 1.0
var brio := 0.0                 ## Segundos que dura el café.
var cubierto := false
var _t_golpe := 0.0
var _t_herido := 9.0
var _combo := 0
var _pega_a: Npc
var _hacia := Vector3.ZERO
var _tambaleo := 0.0            ## Segundos manoteando en el borde antes de caer.
var cae := false                ## Se precipita desde una azotea.
var _far := 330.0
var salto := 0.0                ## Segundos que le quedan en el aire.
var _salto_t := 1.0
var _salto_de := Vector3.ZERO
var _salto_a := Vector3.INF     ## Dónde cae al otro lado de un obstáculo.
var _salto_alto := .5
var _topa := 0.0
var mira := false               ## Mirando por los prismáticos.
var linterna := false
var cuchillo := false
var _foco: SpotLight3D
var _en_mano := {}
var _t_filo := 0.0
var _caida_de := 0.0
var _yace := 0.0                ## Segundos en el suelo tras caer.
var _caida_a := Vector3.ZERO


static func crear(n: Nivel, ropa: String, pos: Vector3, giro := 0.0) -> Jugador:
	var j := Jugador.new()
	j.nivel = n
	j.position = pos
	j.guinada = giro
	j.collision_layer = 4
	j.collision_mask = 1 | 2 | 8 | 16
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
	j.brazo.collision_mask = 1 | 128
	j.brazo.spring_length = 4.3
	j.brazo.top_level = true
	j.brazo.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	j.brazo.add_child(j.camara)
	j.radio.jugador = j
	j.add_child(j.radio)
	j.camara.fov = 68
	j.camara.far = 330
	j.add_child(j.brazo)
	n.add_child(j)
	j.camara.make_current()
	return j


## Lo lleva a otro sitio de golpe: escaleras, ascensores, el borde del muelle.
func trasladar(p: Vector3, altura := NAN, giro := NAN) -> void:
	dejar_trabajo()
	piso = altura
	nada = false
	cae = false
	if figura.desplome:
		figura.levantar()
		figura.rotation = Vector3(0, figura.rotation.y, 0)
		figura.position = Vector3.ZERO
	velocity = Vector3.ZERO
	salto = 0.0
	figura.salto = 0.0
	global_position = Vector3(p.x, altura if not is_nan(altura) else p.y, p.z)
	global_position.y = altura if not is_nan(altura) else nivel.suelo(global_position)
	if global_position.y < -1.05 and is_nan(altura):
		nada = true
		global_position.y = -1.3
	if not is_nan(giro):
		guinada = giro
		figura.rotation.y = giro
	figura.position.y = 0.0
	reset_physics_interpolation()
	brazo.global_position = global_position + Vector3(0, 1.5, 0)


## Al suelo que toca: la calle, la cuesta del puente, la arena o el agua.
func _asentar(dt: float) -> void:
	if not is_nan(piso):
		position.y = piso
		return
	var s := nivel.suelo(global_position)
	if s > -1.05:
		if nada:
			nada = false
			Sonido.tocar("splash", -8.0)
		position.y = s
		return
	if not nada:
		nada = true
		agachado = false
		Sonido.tocar("splash", -2.0)
		if carga:
			soltar_cuerpo()
	position.y = lerpf(position.y, -1.3 + sin(Time.get_ticks_msec() * .0016) * .05, minf(dt * 5.0, 1.0))


## Prismáticos: la cámara pasa a los ojos y se acerca lo que hay en el centro.
func mirar_lejos(si: bool) -> void:
	mira = si
	figura.visible = not si
	camara.fov = 10.0 if si else 68.0
	if si:
		_far = camara.far
	camara.far = maxf(700.0, _far) if si else _far
	cabeceo = -.03 if si else -.28
	if not si:
		brazo.spring_length = 1.0
	UI.ver_prismaticos(si)
	Sonido.tocar("clic", -8.0)


func alumbrar(si: bool) -> void:
	linterna = si
	if _foco == null:
		_foco = SpotLight3D.new()
		_foco.spot_range = 30.0
		_foco.spot_angle = 27.0
		_foco.spot_attenuation = .7
		_foco.light_color = Color(1, .95, .82)
		_foco.light_energy = 26.0
		_foco.position = Vector3(-.24, 1.3, -.55)
		_foco.rotation.x = -.13
		figura.add_child(_foco)
	_foco.visible = si
	_llevar_en_mano("linterna", si)
	Sonido.tocar("clic")


func empunar(si: bool) -> void:
	cuchillo = si
	_t_filo = .5
	_llevar_en_mano("cuchillo", si)
	Sonido.tocar("clic", -4.0, .7)


func _llevar_en_mano(que: String, si: bool) -> void:
	if si and not _en_mano.has(que):
		_en_mano[que] = figura.sostener(Recursos.modelo(que, {"metal": Color(.82, .85, .88)} if que == "cuchillo" else {}), "L" if que == "linterna" else "R")
	if _en_mano.has(que):
		_en_mano[que].visible = si


## Guarda lo que lleve en las manos cuando estorba y hace que el filo asuste a quien lo vea.
func _utiles(dt: float) -> void:
	if mira and (coche or cae or nada or carga or Juego.bloqueado):
		mirar_lejos(false)
	if (linterna or cuchillo) and (coche or nada or cae):
		if linterna:
			alumbrar(false)
		if cuchillo:
			empunar(false)
	var libres := trabajo == null and carga == null
	figura.alza_l = linterna and libres
	figura.alza_r = cuchillo and libres
	for q: String in _en_mano:
		_en_mano[q].visible = libres and (linterna if q == "linterna" else cuchillo)
	if cuchillo and libres and not Juego.bloqueado and is_nan(piso):
		_t_filo -= dt
		if _t_filo <= 0.0:
			_t_filo = 2.5
			nivel.suceso("raro", global_position, 8.0 * nivel.vision_clima(), true)


## Por un cortado no se sube ni se baja andando: resbala de lado.
func _frenar_cuesta() -> void:
	if global_position.x > -256.0 or not is_nan(piso) or velocity.length() < .05:
		return
	# a la carrera no da tiempo a frenar: se va abajo
	var v := Vector3(velocity.x, 0, velocity.z)
	if v.length() > 5.0 and nivel.suelo(global_position) - nivel.suelo(global_position + v.normalized() * 2.4) > 5.0:
		precipitarse(v.normalized())
		return
	velocity = nivel.ladera(global_position, velocity, .55, 1.15)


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
		var fino := .2 if mira else 1.0
		guinada -= Juego.girar.x * Juego.sensibilidad * fino
		cabeceo = clampf(cabeceo - Juego.girar.y * Juego.sensibilidad * fino, -1.25, 0.6 if mira else 0.35)
	Juego.girar = Vector2.ZERO
	var foco: Vector3 = (coche if coche else self).get_global_transform_interpolated().origin
	foco.y += 1.9 if coche else (1.05 if agachado else 1.55)
	if coche is Aeronave:
		foco.y += coche.camara_lejos * .08
	if coche and absf(coche.rapidez) > 3.0:
		var detras := coche.rotation.y + (PI if coche.rapidez < -3.0 else 0.0)
		guinada = lerp_angle(guinada, detras, dt * 1.6)
	# la cámara no se mete bajo el agua: desde abajo el mar no se ve y parece que se flota en el aire
	var en_agua := nada or coche is Barco or (is_nan(piso) and coche == null and nivel is Ciudad and (Costa.zona(global_position) != "" or Costa.en_pantalan(global_position)))
	if en_agua or coche is Aeronave:
		if nada:
			foco.y = maxf(foco.y, Costa.MAR + .8)
		cabeceo = minf(cabeceo, asin(clampf((foco.y - Costa.MAR - .4) / maxf(brazo.spring_length, 1.0), 0.0, .34)))
	_salpicar(dt)
	brazo.global_position = brazo.global_position.lerp(foco, minf(dt * 18.0, 1.0)) if brazo.global_position.distance_to(foco) < 12.0 else foco
	brazo.rotation = Vector3(cabeceo, guinada, 0)
	_utiles(dt)
	if mira:
		brazo.global_position = get_global_transform_interpolated().origin + Vector3(0, 1.05 if agachado else 1.66, 0)
		brazo.spring_length = 0.0
		return
	_repasar_trabajo()
	# la cámara se acerca y se ladea para que se vea lo que hacen las manos
	var cerca := gesto != null and trabajo != null and trabajo.duracion >= 2.0
	if cerca and _mirado <= 0.0 and not Juego.bloqueado:
		var base := figura.global_rotation.y
		guinada = lerp_angle(guinada, base + (.95 if angle_difference(base, guinada) > 0.0 else -.95), minf(dt * 1.5, 1.0))
		cabeceo = lerpf(cabeceo, -.34, minf(dt * 1.5, 1.0))
	brazo.spring_length = lerpf(brazo.spring_length, coche.camara_lejos if coche else (3.3 if cerca else 4.3), minf(dt * (2.0 if cerca else 4.0), 1.0))


var _ondas: MeshInstance3D
var _fuerza := 0.0


## Ondas y espuma donde el cuerpo corta el agua.
func _salpicar(dt: float) -> void:
	_fuerza = move_toward(_fuerza, (1.0 if velocity.length() > .5 else .45) if nada else 0.0, dt * 1.5)
	if _ondas == null:
		if not nada:
			return
		_ondas = MeshInstance3D.new()
		var q := PlaneMesh.new()
		q.size = Vector2(4.4, 5.6)
		var m := ShaderMaterial.new()
		m.shader = preload("res://sombreadores/ondas_nado.gdshader")
		m.render_priority = 1
		q.material = m
		_ondas.mesh = q
		_ondas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ondas.top_level = true
		add_child(_ondas)
	_ondas.visible = _fuerza > .01 and not mira
	if _ondas.visible:
		var g := figura.global_rotation.y
		var p := get_global_transform_interpolated().origin
		_ondas.global_transform = Transform3D(Basis(Vector3.UP, g), Vector3(p.x, Costa.MAR + .015, p.z))
		_ondas.set_instance_shader_parameter("fuerza", _fuerza)
		_ondas.set_instance_shader_parameter("marcha", clampf(velocity.length() / 2.0, 0.0, 1.0))


## El punto puede desaparecer a mitad de trabajo (un testigo que cuelga, un nivel que se cierra).
func _repasar_trabajo() -> void:
	if not is_instance_valid(trabajo):
		trabajo = null
		if gesto:
			dejar_trabajo()


func _physics_process(dt: float) -> void:
	if cae:
		_caer(dt)
		return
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
	if Input.is_action_just_pressed("usar") and nivel is Ciudad:
		Objetos.usar(Juego.a_mano, self)
	if coche:
		global_position = coche.global_position
		coche.sentar(figura)
		if figura.visible:
			figura.animar(dt, 0.0)
	else:
		_andar(dt)
	_interactuar(dt)


## Se va por encima del pretil hacia [param dir]. El callejón mide 4 m: no llega a la fachada de enfrente.
func precipitarse(dir: Vector3, lejos := 2.5) -> void:
	if cae or coche:
		return
	dejar_trabajo()
	cae = true
	objetivo_accion = null
	piso = NAN
	agachado = false
	_caida_de = global_position.y
	_caida_a = global_position + dir * lejos
	_hacia = dir
	figura.rotation.y = atan2(-dir.x, -dir.z)
	_tambaleo = .55 if figura.vertigo > .3 else .12      # quien venía corriendo no llega a tambalearse
	figura.vertigo = 1.0
	Juego.correr_fijo = false
	Sonido.tocar("latido", 2.0)


## Se le van los pies: primero manotea contra el pretil, luego pasa la cintura y detrás van las piernas.
func _volcarse() -> void:
	var dir := _hacia
	var lejos := Vector2(_caida_a.x - global_position.x, _caida_a.z - global_position.z).length()
	velocity = dir * 3.2 + Vector3.UP * 3.4
	figura.animar(0.0, 0.0)
	var d := figura.desplomar(self, nivel, dir * 2.9 + Vector3.UP * 3.4, 1.0)
	if d:
		d.volcar(dir, 2.2)
		figura.cerrados = false
		d.fijo_y = NAN
		d.aletea = true
		d.lejos = lejos
		d.al_dar = _estamparse


## Ha dado contra el suelo (o contra el agua): se ve cómo queda antes de fundir a negro.
func _estamparse() -> void:
	Sonido.tocar("splash" if nivel.suelo(global_position) < -.9 else "choque", -4.0, .7)
	UI.sacudir()
	if nivel.suelo(global_position) >= -.9:
		Sonido.tocar("golpe", 0.0, .6)
		Desplome.polvo(nivel, global_position)


func _caer(dt: float) -> void:
	if _tambaleo > 0.0:
		_tambaleo -= dt
		figura.vertigo = 1.0
		figura.animar(dt, 0.0)
		cabeceo = lerpf(cabeceo, -.55, minf(dt * 3.0, 1.0))
		if _tambaleo <= 0.0:
			_volcarse()
		return
	var d := figura.desplome
	if d:
		cabeceo = lerpf(cabeceo, -1.0 if d.toco < 0.0 else -.5, minf(dt * 2.5, 1.0))
		_yace = _yace + dt if d.toco >= 0.0 or d.fin or d.t > 8.0 else 0.0      # también si se queda encima de algo
		if _yace > 1.7:
			_yace = 0.0
			cae = false
			nivel.estrellado(_caida_de - nivel.suelo(global_position))
		return
	velocity.y = maxf(velocity.y - 9.8 * dt, -45.0)
	var q := Vector3(global_position.x, 0, global_position.z).move_toward(Vector3(_caida_a.x, 0, _caida_a.z), 3.2 * dt)
	global_position = Vector3(q.x, global_position.y + velocity.y * dt, q.z)
	cabeceo = lerpf(cabeceo, -1.1, minf(dt * 2.5, 1.0))
	figura.vertigo = minf(figura.vertigo + dt * 1.6, 2.0)
	figura.animar(dt, 0.0)
	if velocity.y < 0.0 and global_position.y <= nivel.suelo(global_position):
		global_position.y = nivel.suelo(global_position)
		velocity = Vector3.ZERO
		cae = false
		figura.vertigo = 0.0
		Sonido.tocar("choque", -4.0, .7)
		nivel.estrellado(_caida_de - global_position.y)


func _andar(dt: float) -> void:
	if mira and (entrada().length() > .3 or trabajo or Input.is_action_just_pressed("golpear") or Input.is_action_just_pressed("accion")):
		mirar_lejos(false)
	_pelear(dt)
	if Input.is_action_just_pressed("agachar") and not cubierto:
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
	brio = maxf(brio - dt, 0.0)
	aguante = clampf(aguante + (0.0 if corre and brio > 0.0 else -dt / 9.0 if corre else dt / (3.5 if e.length() < .2 else (5.0 if despacio else 8.0))), 0.0, 1.0)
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
	if cubierto or _t_golpe > .1:
		v *= .45
	if nada:
		v = 3.0 if corre else 1.7
	elif position.y < -.45:      # con el agua por las rodillas o la cintura
		v *= lerpf(.8, .4, clampf((-position.y - .45) / .6, 0.0, 1.0))
	ruido = 0.0 if e.length() < .2 or agachado else (6.0 if corre else (0.0 if despacio else 2.4))
	if Input.is_action_just_pressed("subir") and not UI.subir_gastado() and salto <= 0.0:
		var hacia := dir if e.length() > .2 else -figura.global_basis.z
		var abajo := al_vacio(hacia)
		if abajo != Vector3.ZERO:
			nivel.dentro.tirarse(abajo)
			return
		saltar(hacia, false)
	if salto > 0.0:
		_en_el_aire(dt, dir * v)
		return
	velocity = _colocarse(dt) if trabajo else velocity.move_toward(dir * v, dt * 34.0)
	_frenar_cuesta()
	move_and_slide()
	_asentar(dt)
	var r := velocity.length()
	# al trote o corriendo, lo que no pasa de la cintura se salta solo
	_topa = _topa + dt if e.length() > .55 and not camina and not agachado and get_real_velocity().length() < v * .45 and (nivel.get("dentro") == null or nivel.get("dentro").al_raso()) else 0.0
	if _topa > .1:
		_topa = 0.0
		saltar(dir, true)
	if r > 0.3 and trabajo == null:
		figura.rotation.y = lerp_angle(figura.rotation.y, atan2(-velocity.x, -velocity.z), minf(dt * 11.0, 1.0))
		paso += r * dt
		if paso > (2.1 if corre else (.78 if despacio and not agachado else 1.4)):
			paso = 0.0
			Sonido.tocar("brazada" if nada else ("chapoteo" if position.y < -.1 and is_nan(piso) else "paso"), -20.0 if agachado else (-6.0 if corre else (-17.0 if despacio else -12.0)), randf_range(0.85, 1.15))
	figura.position.y = move_toward(figura.position.y, nivel.altura(global_position) if is_nan(piso) and not nada else 0.0, dt * .6)
	_hondo = move_toward(_hondo, 1.0 if nada else 0.0, dt * 2.5)
	figura.nado = _hondo
	figura.agachado = move_toward(figura.agachado, 1.0 if agachado and trabajo == null else 0.0, dt * 5.0)
	figura.cargando = carga != null
	figura.animar(dt, r)


## Lado del pretil que se saltaría mirando hacia [param dir], o cero.
func al_vacio(dir := Vector3.ZERO) -> Vector3:
	var i := nivel.get("dentro") as Interior
	if i == null or cae or coche or trabajo or carga or not i.is_inside_tree():
		return Vector3.ZERO
	return i.vacio(dir if dir != Vector3.ZERO else -figura.global_basis.z)


## Salta hacia [param dir]. Si hay algo bajo delante, pasa al otro lado; si [param solo_si_hay], sin obstáculo no hace nada.
func saltar(dir: Vector3, solo_si_hay: bool) -> bool:
	if carga or trabajo or nada or cae or cubierto or position.y < -.45 and is_nan(piso):
		return false
	dir.y = 0.0
	dir = dir.normalized()
	var mundo := get_world_3d().direct_space_state
	var o := global_position
	var capas := 1 | 2 | 8 | 16
	var q := PhysicsRayQueryParameters3D.create(o + Vector3.UP * .28, o + Vector3.UP * .28 + dir * 1.25, capas, [get_rid()])
	var da := mundo.intersect_ray(q)
	_salto_a = Vector3.INF
	_salto_alto = .55
	_salto_t = .55
	if not da.is_empty():
		var lejos: float = o.distance_to(Vector3(da.position.x, o.y, da.position.z))
		var forma_q := PhysicsShapeQueryParameters3D.new()
		forma_q.shape = forma.shape
		forma_q.collision_mask = capas
		forma_q.exclude = [get_rid()]
		for k in range(4, 15):
			var p := o + dir * (lejos + k * .2)
			p.y = o.y if not is_nan(piso) else nivel.suelo(p)
			if absf(p.y - o.y) > .6:
				break
			# nada a la altura del pecho en todo el recorrido
			if not mundo.intersect_ray(PhysicsRayQueryParameters3D.create(o + Vector3.UP * 1.1, Vector3(p.x, o.y + 1.1, p.z), capas, [get_rid()])).is_empty():
				break
			forma_q.transform = Transform3D(Basis(), p + forma.position + Vector3.UP * .06)
			if mundo.intersect_shape(forma_q, 1).is_empty():
				_salto_a = p
				break
		if _salto_a != Vector3.INF:
			_salto_alto = .95
			_salto_t = clampf(o.distance_to(_salto_a) / 4.2, .5, .8)
	if _salto_a == Vector3.INF and solo_si_hay:
		return false
	salto = _salto_t
	_salto_de = o
	agachado = false
	aguante = maxf(aguante - .06, 0.0)
	figura.rotation.y = atan2(-dir.x, -dir.z)
	Sonido.tocar("paso", -4.0, 1.25)
	return true


func _en_el_aire(dt: float, quiere: Vector3) -> void:
	salto = maxf(salto - dt, 0.0)
	var w := 1.0 - salto / _salto_t
	if _salto_a != Vector3.INF:
		var p := _salto_de.lerp(_salto_a, w)
		global_position = Vector3(p.x, global_position.y, p.z)
		velocity = (_salto_a - _salto_de) / _salto_t
	else:
		velocity = velocity.move_toward(quiere, dt * 6.0)
		_frenar_cuesta()
		if cae:
			salto = 0.0
			figura.salto = 0.0
			return
		move_and_slide()
	_asentar(dt)
	var alto := sin(PI * w)
	figura.position.y = (nivel.altura(global_position) if is_nan(piso) else 0.0) + alto * _salto_alto
	figura.salto = alto
	figura.cargando = false
	figura.animar(dt, 2.5)
	if salto <= 0.0:
		figura.salto = 0.0
		Sonido.tocar("paso", -2.0, .8)


## Rival con ganas de pelea al alcance de la vista.
func rival() -> Npc:
	var r: Npc = null
	for n: Npc in get_tree().get_nodes_in_group("pelean"):
		if n.global_position.distance_to(global_position) < 7.0 and (r == null or n.global_position.distance_to(global_position) < r.global_position.distance_to(global_position)):
			r = n
	return r


func _pelear(dt: float) -> void:
	_t_golpe = maxf(_t_golpe - dt, 0.0)
	_t_herido += dt
	if _t_herido > 7.0 and salud < 1.0:
		salud = minf(1.0, salud + dt / 40.0)
	var r := rival()
	cubierto = r != null and Input.is_action_pressed("agachar") and carga == null and not nada and trabajo == null
	if r:
		agachado = false
	figura.guardia = move_toward(figura.guardia, (1.0 if cubierto else .7) if r or _t_golpe > 0.0 else 0.0, dt * 5.0)
	if carga or nada or trabajo:
		return
	if r and _t_golpe <= 0.0 and velocity.length() < 2.5:
		figura.rotation.y = lerp_angle(figura.rotation.y, atan2(global_position.x - r.global_position.x, global_position.z - r.global_position.z), minf(dt * 8.0, 1.0))
	if Input.is_action_just_pressed("golpear") and _t_golpe <= .08 and not cubierto and aguante > .05:
		_golpear()


func _golpear() -> void:
	var mejor: Npc = null
	var dist := 1.9
	var adelante := -figura.global_basis.z
	for n: Npc in get_tree().get_nodes_in_group("npcs"):
		var dif := n.global_position - global_position
		if dif.length() < dist and not n.muerto and n.ko <= 0.0 and n.visible and (dif.length() < .6 or adelante.angle_to(Vector3(dif.x, 0, dif.z)) < 1.3):
			mejor = n
			dist = dif.length()
	_combo = (_combo + 1) % 3 if _t_golpe > 0.0 or _t_herido < 2.0 or mejor else 0
	_t_golpe = .44
	aguante = maxf(aguante - .045, 0.0)
	figura.pegar("R" if _combo % 2 else "L", _combo == 2)
	_pega_a = mejor
	if mejor:
		figura.rotation.y = atan2(global_position.x - mejor.global_position.x, global_position.z - mejor.global_position.z)
	get_tree().create_timer(.15, false, true).timeout.connect(_impactar.bind(mejor, _combo == 2))


func _impactar(n: Npc, fuerte: bool) -> void:
	if not is_instance_valid(n) or n.muerto or coche or n.global_position.distance_to(global_position) > 2.1:
		Sonido.tocar("paso", -14.0, 1.7)
		return
	n.encajar((.34 if fuerte else .2) * (2.0 if cuchillo else 1.0), self)


## Le dan un golpe.
func encajar(d: float, de: Vector3) -> void:
	if salud <= 0.0 or coche:
		return
	_t_herido = 0.0
	dejar_trabajo()
	if cubierto:
		d *= .15
		aguante = maxf(aguante - .12, 0.0)
		Sonido.tocar("bloqueo", -6.0, randf_range(.9, 1.1))
	else:
		Sonido.tocar("punetazo", -2.0, randf_range(.85, 1.0))
		figura.impacto = 1.0
		velocity = (global_position - de).slide(Vector3.UP).normalized() * 3.0
		UI.sacudir()
	salud = maxf(salud - d, 0.0)
	if salud <= 0.0:
		figura.animar(0.0, 0.0)
		figura.desplomar(self, nivel, (global_position - de).slide(Vector3.UP).normalized() * 3.0, .92)
		nivel.noqueado()


func _interactuar(dt: float) -> void:
	if trabajo:
		_trabajar(dt)
		return
	if Engine.get_physics_frames() % 2 == 0 and not Input.is_action_pressed("accion") and objetivo_accion == null:
		return
	var mejor: Punto = null
	var dist := INF
	var rango := -99
	var aqui := Vector2(global_position.x, global_position.z)
	for q: Punto in get_tree().get_nodes_in_group("puntos"):
		var g := q.global_position
		var d := Vector2(g.x, g.z).distance_to(aqui)
		if d < q.radio * (1.6 if coche else 1.0) and absf(g.y - global_position.y) < 3.6 and (q.prioridad > rango or (q.prioridad == rango and d < dist)) and q.disponible(self):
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
			global_position = Vector3(meta.x, global_position.y, meta.z)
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
	var dist := 1.0
	for c: Coche in get_tree().get_nodes_in_group("coches"):
		var d := c.global_position.distance_to(global_position) / c.alcance
		if d < dist and absf(c.global_position.y - global_position.y) < 2.6 and not c.persigue and c.conductor == null and absf(c.rapidez) < 5.0 and c.visible:
			mejor = c
			dist = d
	return mejor


func _subir_cercano() -> void:
	var c := coche_cercano()
	if c == null:
		return
	if not nivel.puede_subir(c):
		return
	if mira:
		mirar_lejos(false)
	if c.con_gente():
		nivel.desalojar(c)
	if c is Aeronave and nivel is Ciudad and nivel.dentro:
		Interior.despegar(nivel)
	coche = c
	agachado = false
	salto = 0.0
	figura.salto = 0.0
	forma.disabled = true
	figura.visible = false
	c.ocupar(self)      # después: cada vehículo decide si se ve a quien lo lleva
	guinada = c.rotation.y
	brazo.add_excluded_object(c.get_rid())


func bajar() -> void:
	if coche == null or coche.cae or absf(coche.rapidez) > 6.0 and not (coche is Aeronave and coche.encallado):
		return
	var c := coche
	if c is Aeronave:
		if not c.en_tierra and not c.encallado:
			UI.aviso("Aterriza antes de bajar.")
			return
		if not c.tejado.is_empty():
			c.bajar_en_azotea()
			return
	var p := c.salida()
	if p == Vector3.INF:
		if not (c is Aeronave and c.dano >= 1.0):
			UI.aviso("Aquí no puedes abrir la puerta.")
			return
		# averiado en una ladera: no puede despegar, así que baja a pie hasta el primer sitio por el que se anda
		var q := nivel.celda_libre(c.global_position, 60)
		p = Vector3(q.x + .5, 0, q.y + .5) * Nivel.CELDA
		p.y = nivel.suelo(p)
		UI.aviso("Dejas el aparato y bajas como puedes.")
	c.soltar()
	coche = null
	velocity = Vector3.ZERO
	forma.disabled = false
	figura.visible = true
	trasladar(p)


## Deja el vehículo sin buscar por dónde salir: lo siguiente es recolocarlo.
func abandonar() -> void:
	if coche == null:
		return
	coche.soltar()
	coche = null
	velocity = Vector3.ZERO
	forma.disabled = false
	figura.visible = true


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

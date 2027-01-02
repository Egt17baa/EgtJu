# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Transicion
## Los cambios de turno, contados con la cámara: la ciudad se apaga al acabar el día y se enciende al empezar la noche.
## Se saltan con cualquier pulsación y no existen en las pruebas.

static var activas := true


static func _plano(c: Ciudad, seg: float, via: Curve3D, de: Basis, a: Basis, cada: Callable) -> void:
	var cam := Camera3D.new()
	c.add_child(cam)
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.fov = c.jugador.camara.fov
	cam.far = maxf(c.jugador.camara.far, 420.0)
	cam.global_transform = Transform3D(de, via.sample_baked(0.0))
	cam.make_current()
	UI.hud.visible = false
	Juego.bloqueado = true
	var t := 0.0
	# la pulsación que cerró el diálogo no cuenta: primero hay que soltarla
	var suelta := false
	while t < seg and is_instance_valid(c) and c.is_inside_tree():
		await c.get_tree().process_frame
		if not is_instance_valid(cam) or not cam.is_inside_tree():
			return
		t += c.get_process_delta_time()
		var pulsa := Input.is_action_pressed("accion") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_action_pressed("subir")
		suelta = suelta or not pulsa
		if suelta and pulsa and t > .35:
			break
		var x := smoothstep(0.0, 1.0, minf(t / seg, 1.0))
		cam.global_transform = Transform3D(Quaternion(de).slerp(Quaternion(a), x), via.sample_baked(x * via.get_baked_length(), true))
		cada.call(x)
	cada.call(1.0)
	cam.queue_free()


## El eje de la calle más cercana: por ahí la cámara sube sin atravesar fachadas, cornisas ni depósitos.
static func calle(p: Vector3) -> Array:
	var n := Vector2i(roundi(p.x / Ciudad.PASO + 4.5), roundi(p.z / Ciudad.PASO + 4.5))
	var o := Ciudad.cruce(n)
	if not Ciudad.hay_cruce(n):      # campo, playa, aeropuerto: no hay nada que esquivar
		return [p, Vector3.ZERO]
	return [Vector3(o.x, 0, p.z), Vector3.BACK] if absf(p.x - o.x) < absf(p.z - o.z) else [Vector3(p.x, 0, o.z), Vector3.RIGHT]


## Del hombro del jugador al cielo: primero al centro de la calle y luego en vertical.
static func _via(c: Ciudad, alto: float) -> Curve3D:
	var de := c.jugador.camara.global_position
	var eje: Vector3 = calle(c.jugador.global_position)[0]
	var v := Curve3D.new()
	v.add_point(de, Vector3.ZERO, (Vector3(eje.x, de.y, eje.z) - de) * .6)
	v.add_point(Vector3(eje.x, maxf(de.y, 0.0) + alto, eje.z), Vector3.DOWN * alto * .55, Vector3.ZERO)
	return v


static func _del_reves(v: Curve3D) -> Curve3D:
	var w := Curve3D.new()
	for k in range(v.point_count - 1, -1, -1):
		w.add_point(v.get_point_position(k), v.get_point_out(k), v.get_point_in(k))
	return w


## Mirando calle adelante, hacia donde más se parezca a lo que ya se veía.
static func _mirada(c: Ciudad, baja: float) -> Basis:
	var d := Vector3.FORWARD.rotated(Vector3.UP, c.jugador.guinada)
	var eje: Vector3 = calle(c.jugador.global_position)[1]
	if eje != Vector3.ZERO:
		d = eje * (1.0 if eje.dot(d) >= 0.0 else -1.0)
	return Basis.looking_at(d) * Basis(Vector3.RIGHT, -baja)


static func _vale(c: Ciudad) -> bool:
	return activas and not UI.automatico and c.jugador != null and c.dentro == null and c.jugador.coche == null


## La cámara sube desde el jugador mientras cae la tarde. Acaba en la imagen que luego se funde a negro.
static func anochecer(c: Ciudad) -> void:
	if not _vale(c):
		return
	var h := Juego.hora
	var cl := c.clima
	var antes := [c.entorno.background_energy_multiplier, cl.luz_ambiente, cl.luz_sol]
	Sonido.tocar("persiana", -8.0)
	c.jugador.figura.visible = true
	await _plano(c, 4.6, _via(c, 34.0), c.jugador.camara.global_basis.orthonormalized(), _mirada(c, .2), func(x: float) -> void:
		Juego.hora = lerpf(h, maxf(h, 19.95), x)
		cl.hora = Juego.hora
		# la noche cae con la energía del cielo, no con su color: así no hay que recalcular los reflejos
		c.entorno.background_energy_multiplier = lerpf(antes[0], antes[0] * .17, x)
		cl.luz_ambiente = lerpf(antes[1], antes[1] * .38, x)
		cl.luz_sol = lerpf(antes[2], 0.0, x))


## Del cielo a la espalda del jugador.
static func bajar(c: Ciudad) -> void:
	if not _vale(c):
		return
	await c.get_tree().process_frame
	await _plano(c, 3.2, _del_reves(_via(c, 30.0)), _mirada(c, .42), c.jugador.camara.global_basis.orthonormalized(), func(_x: float) -> void: pass)
	if is_instance_valid(c) and c.is_inside_tree():
		c.jugador.camara.make_current()
		UI.hud.visible = true
		Juego.bloqueado = false

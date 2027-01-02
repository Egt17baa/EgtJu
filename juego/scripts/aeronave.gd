# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Aeronave extends Coche
## Avioneta, helicóptero o avión de pasajeros. Palanca: acelerar, frenar y girar. Dos botones: subir y bajar.
## El aparato solo cabecea y se ladea a la vista; las colisiones van siempre niveladas.

## Punta, aceleración, despegue (0: vertical), subida, giro, asiento del piloto, cámara, alcance para subirse, colisiones [centro, tamaño].
const TIPOS := {
	"avioneta": [56.0, 9.0, 21.0, 9.0, .72, Vector3(-.26, .93, -.42), 13.0, 5.0, [[Vector3(0, 1.3, .4), Vector3(1.4, 1.9, 7.8)], [Vector3(0, 2.3, -.3), Vector3(10.6, .4, 1.5)]]],
	"helicoptero": [42.0, 9.0, 0.0, 9.0, 1.25, Vector3(-.3, .72, -.75), 14.0, 4.6, [[Vector3(0, 1.45, -.2), Vector3(2.1, 2.8, 4.8)], [Vector3(0, 1.9, 4.0), Vector3(.5, 1.0, 4.0)], [Vector3(0, 2.95, 0), Vector3(7.0, .25, 7.0)]]],
	"avion": [88.0, 7.0, 42.0, 11.0, .36, Vector3(-.5, 2.4, -16.1), 46.0, 20.5, [[Vector3(0, 3.5, 0), Vector3(3.8, 3.9, 36.0)], [Vector3(0, 2.9, 0), Vector3(31.0, .8, 7.0)]]],
}
const ASIENTO := {"avioneta": Vector3(-.26, .89, -.2), "helicoptero": Vector3(-.36, .78, -.62)}
const NOMBRES := {"avioneta": "la avioneta", "helicoptero": "el helicóptero", "avion": "el avión"}

const REMATES := 256            ## Capa de choque de lo que sobresale de las azoteas.
const CON_DEPOSITO := ["edificio_a", "edificio_b", "edificio_f"]
const HUECO := Vector3(.7, 0, 3.8)      ## Hueco de cada azotea donde cabe el helicóptero sin tocar nada.

var tipo := "avioneta"
var en_tierra := true
var tejado := {}                ## Edificio sobre cuya azotea se ha posado.
var vy := 0.0
var vueltas := 0.0              ## Régimen del motor, de 0 a 1.
var giran: Array[Node3D] = []
var disco: MeshInstance3D
var destellos: Array[OmniLight3D] = []
var marca: MeshInstance3D
var _ladeo := 0.0
var _cabeceo := 0.0
var _deriva := Vector3.ZERO
var _pita := 0.0
var _roto := false


static func aparcar(n: Nivel, t: String, pos: Vector3, giro: float, pintura: Color, poli := false) -> Aeronave:
	var a := Aeronave.new()
	var d: Array = TIPOS[t]
	a.nivel = n
	a.tipo = t
	a.policial = poli
	a.maxima = d[0]
	a.alcance = d[7]
	a.camara_lejos = d[6]
	a.position = pos
	a.rotation.y = giro
	a.collision_layer = 2
	a.collision_mask = 1 | 2 | REMATES
	a.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	a.modelo = Recursos.modelo(t, {"pintura": pintura})
	a.add_child(a.modelo)
	if t != "avion":
		for m: MeshInstance3D in a.modelo.find_children("*", "MeshInstance3D", true, false):
			for k in m.mesh.get_surface_count():
				if m.mesh.surface_get_material(k).resource_name == "cristal":
					m.set_surface_override_material(k, Recursos.luna())
	for r: String in ["Helice", "Rotor", "RotorCola"]:
		var x := a.modelo.find_child(r, true, false)
		if x:
			a.giran.append(x)
	for c: Array in d[8]:
		var f := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = c[1]
		f.shape = s
		f.position = c[0]
		a.add_child(f)
	a.motor.stream = Sonido.pista({"avioneta": "helice", "helicoptero": "rotor", "avion": "reactor"}[t], true)
	a.motor.unit_size = 22.0 if t == "avion" else 12.0
	a.motor.max_distance = 420.0 if t == "avion" else 240.0
	a.motor.volume_db = -7
	a.add_child(a.motor)
	a.claxon.stream = Sonido.pista("claxon")
	a.add_child(a.claxon)
	if poli:
		var l := Label3D.new()
		l.text = "POLICÍA"
		l.font_size = 64
		l.pixel_size = .0052
		l.outline_size = 0
		for lado: float in [-1.0, 1.0]:
			var q := l.duplicate() as Label3D
			q.position = Vector3(lado * .46, 1.74, 1.7)
			q.rotation.y = lado * PI / 2
			a.modelo.add_child(q)
		l.free()
	a.add_to_group("coches")
	a.add_to_group("aeronaves")
	n.add_child(a)
	a.add_collision_exception_with(n.borde)
	return a


func reparar() -> void:
	dano = 0.0
	_roto = false
	if humo:
		humo.queue_free()
		humo = null


func abollar(_en: Vector3, fuerza: float) -> void:
	dano = minf(dano + fuerza * .035, 1.0)
	if dano > .45 and humo == null:
		_echar_humo()


func recibir_golpe(en: Vector3, _hacia: Vector3, dv: float) -> void:
	abollar(en, dv * .3)


func con_gente() -> bool:
	return false


func altura_libre() -> float:
	return global_position.y - _superficie(global_position)


## Lo que hay debajo: tierra, puente o agua.
func _superficie(p: Vector3) -> float:
	var s := nivel.suelo(p)
	return Costa.MAR if s < -.6 else s


func _sobre_agua() -> bool:
	return nivel.suelo(global_position) < -.6


func salida() -> Vector3:
	var lado := {"avioneta": 1.9, "helicoptero": 2.3, "avion": 4.6}[tipo] as float
	for s: float in [-1.0, 1.0, -1.7, 1.7]:
		var p := global_transform * Vector3(s * lado, 0, -12.5 if tipo == "avion" else -.3)
		p.y = nivel.suelo(p)
		if p.y > -.9 and nivel.libre(p):
			return p
	return Vector3.INF


func sentar(f: Figura) -> void:
	if tipo == "avion":
		return
	f.global_transform = modelo.global_transform * Transform3D(Basis(), ASIENTO[tipo])
	f.asiento = .36
	f.timon = Vector3(0, .62, -.42)


func ocupar(j: Jugador) -> void:
	conductor = j
	j.figura.visible = tipo != "avion"
	collision_mask = 1 | 2 | 8 | 32 | REMATES
	rapidez = 0.0
	vy = 0.0
	_deriva = Vector3.ZERO
	j.piso = NAN
	j.camara.far = 1700.0 if Clima.calidad() > 1 else 1100.0
	motor.play()
	if destellos.is_empty():
		for c: Array in [[Color(1, .1, .05), -1.0], [Color(.1, 1, .3), 1.0]]:
			var l := OmniLight3D.new()
			l.light_color = c[0]
			l.omni_range = 7.0
			l.light_energy = 0.0
			l.position = Vector3(c[1] * {"avioneta": 5.4, "helicoptero": .9, "avion": 16.5}[tipo], 2.2, .3)
			add_child(l)
			destellos.append(l)
	if nivel.noche and faros == null:
		faros = SpotLight3D.new()
		faros.position = Vector3(0, 1.0, TIPOS[tipo][5].z - 2.2)
		faros.rotation.x = -.3
		faros.spot_range = 130
		faros.spot_angle = 26
		faros.light_energy = 40.0
		add_child(faros)
	if faros:
		faros.visible = true
	if tipo == "helicoptero":
		UI.aviso("Espera a que el rotor coja vueltas y mantén SUBIR." if UI.es_tactil else "Espera a que el rotor coja vueltas y mantén Espacio. C para bajar.")
	else:
		UI.aviso("Acelera por la pista y, al llegar a %d km/h, mantén %s." % [int(TIPOS[tipo][2] * 3.6), "SUBIR" if UI.es_tactil else "Espacio (C para bajar)"])


func soltar() -> void:
	if conductor:
		conductor.camara.far = 330.0
		_levantar(conductor.figura)
	conductor = null
	if marca:
		marca.visible = false
	collision_mask = 1 | 2 | 8 | 32 | REMATES
	rapidez = 0.0
	velocity = Vector3.ZERO
	if faros:
		faros.visible = false


func _physics_process(dt: float) -> void:
	t += dt
	var lleva := 1.0 if conductor and not _roto else 0.0
	vueltas = move_toward(vueltas, lleva, dt / (3.0 if tipo == "helicoptero" else 1.6))
	if vueltas <= 0.0:
		if motor.playing:
			motor.stop()
	else:
		motor.pitch_scale = .35 + vueltas * (.55 + .35 * clampf(absf(rapidez) / maxima, 0.0, 1.0) + .1 * clampf(vy / 9.0, -1.0, 1.0))
	_girar(dt)
	for k in destellos.size():
		destellos[k].light_energy = 3.0 * vueltas if fmod(t + k * .5, 1.0) < .12 else 0.0
	if Juego.bloqueado or nivel.jugador == null:
		return
	if conductor:
		_volar(dt)
		_marcar_suelo()
	_actitud(dt)


## Aro en el suelo o el tejado que queda justo debajo: enseña dónde se posaría.
func _marcar_suelo() -> void:
	if tipo != "helicoptero":
		return
	var s := _superficie(global_position)
	if not en_tierra:
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, .2, 0), Vector3(global_position.x, s - .5, global_position.z), 1 | REMATES, [get_rid(), nivel.borde.get_rid()])
		var r := get_world_3d().direct_space_state.intersect_ray(q)
		if r:
			s = maxf(s, r.position.y)
	var alto := global_position.y - s
	if marca == null:
		if en_tierra:
			return
		marca = MeshInstance3D.new()
		var a := TorusMesh.new()
		a.inner_radius = 2.75
		a.outer_radius = 3.1
		a.rings = 36
		a.ring_segments = 4
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(1, .8, .25, .8)
		a.material = m
		marca.mesh = a
		marca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marca.top_level = true
		add_child(marca)
	marca.visible = not en_tierra and alto < 90.0
	marca.global_transform = Transform3D(Basis().scaled(Vector3(1, .15, 1)), Vector3(global_position.x, s + .12, global_position.z))


func _girar(dt: float) -> void:
	if giran.is_empty() or vueltas <= 0.0:
		return
	var v := vueltas * vueltas * (36.0 if tipo == "helicoptero" else 48.0)
	if tipo == "helicoptero":
		giran[0].rotate_object_local(Vector3.UP, v * dt)
		if giran.size() > 1:
			giran[1].rotate_object_local(Vector3.RIGHT, v * 1.7 * dt)
	else:
		giran[0].rotate_object_local(Vector3.FORWARD, v * dt)
	if disco == null and not (UI.automatico and DisplayServer.get_name() == "headless"):
		disco = MeshInstance3D.new()
		var c := CylinderMesh.new()
		var r := 5.05 if tipo == "helicoptero" else .93
		c.top_radius = r
		c.bottom_radius = r
		c.height = .01
		c.radial_segments = 40
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(.05, .05, .055, .0)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = .6
		c.material = m
		disco.mesh = c
		disco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		disco.position = Vector3(0, 2.98, 0) if tipo == "helicoptero" else Vector3(0, 1.28, -3.68)
		disco.rotation.x = 0.0 if tipo == "helicoptero" else PI / 2
		modelo.add_child(disco)
	if disco:
		var f := smoothstep(.45, .95, vueltas)
		(disco.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color.a = f * .2


func _volar(dt: float) -> void:
	var d: Array = TIPOS[tipo]
	var e := conductor.entrada()
	var gas := -e.y
	var giro := -e.x
	var sube := (0.0 if UI.subir_gastado() else Input.get_action_strength("subir")) - Input.get_action_strength("descender")
	var punta := maxima * (1.0 - .35 * dano)
	if not _hueco.is_empty():
		_colocarse(dt, sube)
		return
	if tipo == "helicoptero" and not en_tierra and vy < -.1 and absf(rapidez) < 9.0 and (sube < -.2 or _roto or dano >= 1.0):
		var d2 := _azotea_debajo()
		if not d2.is_empty() and _reservar(d2):
			return
	if tipo == "helicoptero":
		_helicoptero(dt, gas, giro, sube, d, punta)
	else:
		_ala_fija(dt, gas, giro, sube, d, punta)
	_limites(dt)
	var antes := velocity
	move_and_slide()
	_tocar(antes)
	_mirar_encallado(dt)
	if conductor:
		_posarse(antes)


var encallado := false         ## Averiada y trabada contra algo sin llegar al suelo: se puede salir de ella.
var _quieta := 0.0
var _donde := Vector3.INF


func _mirar_encallado(dt: float) -> void:
	if en_tierra or dano < 1.0 or global_position.distance_to(_donde) > 1.0:
		_donde = global_position
		_quieta = 0.0
		encallado = false
		return
	_quieta += dt
	if _quieta > 3.0 and not encallado:
		encallado = true
		UI.aviso("Te has quedado trabado. Ya puedes bajar.", true)


func _helicoptero(dt: float, gas: float, giro: float, sube: float, d: Array, punta: float) -> void:
	var potencia := smoothstep(.85, 1.0, vueltas)
	var frente := -global_basis.z
	if en_tierra:
		rapidez = move_toward(rapidez, 0.0, 14.0 * dt)
		vy = 0.0
		if sube > .2 and potencia > .5:
			en_tierra = false
			vy = 1.0
		_ladeo = 0.0
	else:
		var meta: float = sube * d[3] * (1.0 if sube > 0.0 else .8)
		if dano >= 1.0 or _roto:
			meta = -4.5                          # autorrotación: baja, pero se deja posar
		elif sube < 0.0:
			meta = maxf(meta, -maxf(1.3, altura_libre() * .9))      # la maniobra final sale suave sola
		vy = move_toward(vy, meta, 11.0 * dt)
		rapidez = move_toward(rapidez, gas * (punta if gas > 0.0 else 11.0), (d[1] if absf(gas) > .05 else 7.0) * dt)
		rotate_y(giro * d[4] * lerpf(1.0, .7, absf(rapidez) / maxima) * dt)
		_ladeo = lerpf(_ladeo, giro * (.08 + .3 * absf(rapidez) / maxima), minf(dt * 2.5, 1.0))
	_deriva = _deriva.lerp(frente * rapidez, 1.0 - exp(-dt * 2.0))
	velocity = Vector3(_deriva.x, vy, _deriva.z)


func _ala_fija(dt: float, gas: float, giro: float, sube: float, d: Array, punta: float) -> void:
	var despega: float = d[2]
	var parado := dano >= 1.0 or _roto
	if en_tierra:
		vy = 0.0
		if parado:
			gas = minf(gas, 0.0)
		var firme := 1.0 if Aeropuerto.en_pista(global_position) or Aeropuerto.dentro(global_position) else .8
		if gas * rapidez < 0.0:
			rapidez = move_toward(rapidez, 0.0, 15.0 * dt)
		else:
			rapidez = move_toward(rapidez, gas * (punta * firme if gas > 0.0 else 4.0), (d[1] * vueltas if gas != 0.0 else 2.5) * dt)
		rotate_y(giro * clampf(absf(rapidez) / 5.0, 0.0, 1.0) * lerpf(.9, .16, clampf(absf(rapidez) / despega, 0.0, 1.0)) * (.6 if tipo == "avion" else 1.0) * signf(rapidez) * dt)
		_ladeo = lerpf(_ladeo, 0.0, minf(dt * 4.0, 1.0))
		if rapidez > despega and sube > .1:
			en_tierra = false
			vy = 1.5
	else:
		var minima := despega * .82
		if absf(gas) > .05 and not parado:
			rapidez = move_toward(rapidez, punta if gas > 0.0 else minima * .9, absf(gas) * (d[1] if gas > 0.0 else 7.0) * dt)
		elif parado:
			rapidez = move_toward(rapidez, minima * .9, 4.0 * dt)
		var alto := altura_libre()
		var meta: float = sube * d[3]
		if sube > 0.0 and alto > Aeropuerto.TECHO_VUELO - 30.0:
			meta = 0.0
		if rapidez < minima:                          # sin velocidad no hay sustentación
			meta = minf(meta, -(minima - rapidez) * 2.2 - 1.0)
			_pita -= dt
			if _pita <= 0.0:
				_pita = 1.2
				UI.aviso("¡Vas muy lento, pierdes altura! Acelera.", true)
		elif parado:
			meta = minf(meta, -3.5)
		if meta < 0.0:
			meta = maxf(meta, -maxf(1.4, alto * .55))   # recoge al acercarse al suelo
		vy = move_toward(vy, meta, 9.0 * dt)
		_ladeo = lerpf(_ladeo, giro * .78, minf(dt * 2.2, 1.0))
		rotate_y(_ladeo / .78 * d[4] * lerpf(1.25, .8, rapidez / maxima) * dt)
	velocity = -global_basis.z * rapidez + Vector3(0, vy, 0)


## Al borde del espacio aéreo el aparato vira solo hacia dentro.
func _limites(dt: float) -> void:
	var p := Vector2(global_position.x, global_position.z)
	if global_position.y > Aeropuerto.TECHO_VUELO and vy > 0.0:
		velocity.y = 0.0
		vy = 0.0
	if en_tierra or Aeropuerto.CIELO.has_point(p):
		return
	var centro := Aeropuerto.CIELO.get_center() - p
	rotate_y(clampf(angle_difference(rotation.y, atan2(-centro.x, -centro.y)), -1.0, 1.0) * 1.1 * dt)
	_pita -= dt
	if _pita <= 0.0:
		_pita = 5.0
		UI.aviso("Fin del espacio aéreo: vuelves hacia la ciudad.")


func _tocar(antes: Vector3) -> void:
	tejado = {} if not en_tierra else tejado
	for i in get_slide_collision_count():
		var k := get_slide_collision(i)
		var n := k.get_normal()
		if n.y > .7:
			if antes.y <= 0.0 and not en_tierra:
				if tipo == "helicoptero" and -antes.y < 7.5 and absf(rapidez) < 9.0:
					vy = 0.0
					_deriva = Vector3.ZERO
					rapidez = 0.0
					if global_position.y - _superficie(global_position) > 1.5:
						var d := _azotea_debajo()
						if not d.is_empty() and _reservar(d):
							return
						vy = 2.0
						if Time.get_ticks_msec() > _rechazo:
							_rechazo = Time.get_ticks_msec() + 2500
							UI.aviso("En este tejado no puedes posarte.", true)
						continue
					en_tierra = true
					Sonido.tocar("rueda_pista", -12.0, .6)
				else:
					_golpe(k.get_position(), maxf(-antes.y, absf(rapidez) * .5))
			continue
		var v := antes.dot(-n)
		if v > 3.0:
			_golpe(k.get_position(), v)
			if not conductor:
				return
			rapidez *= -.15 if tipo == "helicoptero" else .1
			_deriva = n * minf(v * .35, 6.0)
			if not en_tierra and tipo != "helicoptero":
				vy = minf(vy, -2.0)
			return


func _golpe(en: Vector3, v: float) -> void:
	if t - _ultimo < .35:
		return
	_ultimo = t
	var tope := 15.0 if tipo == "helicoptero" else 18.0
	if v > tope:
		_estrellarse()
		return
	abollar(en, v)
	Sonido.tocar("choque" if v > 7.0 else "choque_leve", -2.0, .8)
	UI.sacudir()
	if dano >= 1.0 and not _roto:
		_roto = true
		UI.aviso("¡Motor parado! Busca dónde posarte.", true)


var _ultimo := -9.0


## Contacto con el terreno, que no es un cuerpo físico sino una altura.
func _posarse(antes: Vector3) -> void:
	var s := _superficie(global_position)
	if en_tierra:
		if not tejado.is_empty():
			return
		if _sobre_agua():
			_al_agua()
			return
		# en rodaje sigue el terreno; si la cuesta sube de golpe, es un muro
		if s > position.y + 1.2:
			_golpe(global_position, maxf(absf(rapidez), 4.0))
			rapidez = 0.0
		elif s < position.y - 1.5 and tipo == "helicoptero":
			en_tierra = false
			return
		position.y = s
		return
	if global_position.y > s + .02 or (antes.y > 0.0 and global_position.y > s - .1):
		return
	var delante := _superficie(global_position - global_basis.z * 3.0)
	var cuesta := clampf((delante - s) / 3.0, 0.0, 1.5)
	position.y = s
	if _sobre_agua():
		_al_agua()
		return
	var impacto := -antes.y * .9 + absf(rapidez) * cuesta
	if impacto > 6.5:
		_golpe(global_position, impacto * 1.5)
		if not conductor:
			return
	en_tierra = true
	vy = 0.0
	tejado = {}
	if tipo != "helicoptero":
		Sonido.tocar("rueda_pista", -4.0)
	else:
		rapidez *= .3
		_deriva *= .3


func _al_agua() -> void:
	var j := conductor
	if absf(rapidez) > 34.0:
		_estrellarse()
		return
	Sonido.tocar("splash", 2.0)
	UI.aviso("Al agua. El aparato se hunde: nada hasta la orilla.", true)
	var p := global_position
	var q := Vector3(p.x, -2.0, p.z) + global_basis.x * 3.0
	# los aparatos cruzan el límite invisible del mapa, pero a nado no se puede volver a entrar
	if q.z < -256.0 or q.z > 502.0 or q.x > 998.0 or q.x < -698.0 or (q.x < -255.0 and absf(q.z) > 256.0):
		var e: Vector3 = Costa.ESCALAS[0][0]
		for x: Array in Costa.ESCALAS:
			if (x[0] as Vector3).distance_squared_to(q) < e.distance_squared_to(q):
				e = x[0]
		q = Vector3(e.x, 0, e.z)
		UI.aviso("Al agua. Una barca te recoge y te deja en el muelle.", true)
	j.abandonar()
	j.trasladar(q)
	_hundir()


func _hundir() -> void:
	en_tierra = true
	vueltas = 0.0
	remove_from_group("coches")
	remove_from_group("aeronaves")
	motor.stop()
	collision_layer = 0
	set_physics_process(false)
	var w := create_tween().set_parallel()
	w.tween_property(self, "position:y", -9.0, 9.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	w.tween_property(modelo, "rotation:x", -.5, 6.0)
	w.chain().tween_callback(queue_free)


var _rechazo := 0
var _hueco := {}                ## Maniobra de posarse en una azotea: edificio, sitio, giro, altura de paso y fase.


static func en_helipuerto(d: Dictionary) -> bool:
	return d.tipo == "edificio_e"


## Azotea que queda justo debajo, a tiro de posarse.
func _azotea_debajo() -> Dictionary:
	var c := nivel as Ciudad
	if c == null:
		return {}
	for d in c.puertas:
		if absf(d.q.x - global_position.x) < 8.5 and absf(d.q.z - global_position.z) < 8.5:
			var h := global_position.y - Interior.cubierta(d)
			if h > -.5 and h < 3.6 + (Interior.REMATE * d.alto if en_helipuerto(d) else (6.6 if d.tipo in CON_DEPOSITO else 0.0)):
				return d
	return {}


## Las azoteas están llenas de trastos: el último tramo lo hace el aparato solo, hasta el único hueco en que cabe.
func _reservar(d: Dictionary) -> bool:
	var base := Transform3D(Basis(Vector3.UP, d.giro), Vector3(d.q.x, Interior.cubierta(d), d.q.z))
	var arriba := en_helipuerto(d)
	var a: Vector3 = base * (Vector3(0, Interior.REMATE * d.alto, 0) if arriba else HUECO)
	for o: Node3D in get_tree().get_nodes_in_group("aeronaves"):
		if o != self and o.global_position.distance_to(a) < 9.0:
			if Time.get_ticks_msec() > _rechazo:
				_rechazo = Time.get_ticks_msec() + 2500
				UI.aviso("En esta azotea ya hay otro aparato: no cabes.", true)
			return false
	var l: Vector3 = base.affine_inverse() * global_position
	var paso := a.y + (7.6 if d.tipo in CON_DEPOSITO and l.z < 1.5 else 3.4)
	_hueco = {"d": d, "a": a, "giro": float(d.giro) + (0.0 if arriba else PI), "paso": maxf(paso, minf(global_position.y, a.y + 8.0)), "fase": 0}
	rapidez = 0.0
	_deriva = Vector3.ZERO
	velocity = Vector3.ZERO
	UI.aviso("Te colocas en el helipuerto." if arriba else "Buscas el hueco libre de la azotea.")
	return true


func _colocarse(dt: float, sube: float) -> void:
	var a: Vector3 = _hueco.a
	var p := global_position
	_ladeo = lerpf(_ladeo, 0.0, minf(dt * 4.0, 1.0))
	match int(_hueco.fase):
		0:
			p.y = move_toward(p.y, _hueco.paso, 7.0 * dt)
			if is_equal_approx(p.y, _hueco.paso):
				_hueco.fase = 1
		1:
			if sube > .2:      # se arrepiente: a esta altura no hay nada con lo que chocar
				_hueco = {}
				vy = 1.0
				return
			p = p.move_toward(Vector3(a.x, p.y, a.z), 7.0 * dt)
			rotation.y = rotate_toward(rotation.y, _hueco.giro, 2.6 * dt)
			if p.is_equal_approx(Vector3(a.x, p.y, a.z)) and absf(angle_difference(rotation.y, _hueco.giro)) < .01:
				_hueco.fase = 2
		2:
			p.y = move_toward(p.y, a.y + .03, clampf((p.y - a.y) * 1.6, .7, 4.0) * dt)
			if p.y <= a.y + .031:
				tejado = _hueco.d
				_hueco = {}
				en_tierra = true
				vy = 0.0
				Sonido.tocar("rueda_pista", -12.0, .6)
				UI.aviso("Te has posado en lo alto. Puedes bajarte.")
	vy = 0.0
	global_position = p


## Se acabó el vuelo: fogonazo, humo negro y el jugador al hospital (o a comisaría).
func _estrellarse() -> void:
	if _roto and conductor == null:
		return
	_roto = true
	_hueco = {}
	var j := conductor
	var metros := altura_libre()
	en_tierra = true
	rapidez = 0.0
	velocity = Vector3.ZERO
	vueltas = 0.0
	dano = 1.0
	Sonido.tocar("estallido", 3.0)
	_bola_de_fuego()
	modelo.visible = false
	collision_layer = 0
	motor.stop()
	remove_from_group("coches")
	remove_from_group("aeronaves")
	set_physics_process(false)
	if j:
		j.abandonar()
		j.velocity = Vector3.ZERO
		j.figura.visible = false
		j.trasladar(Vector3(global_position.x, 0, global_position.z), maxf(global_position.y, 0.0))
		Juego.bloqueado = true
		UI.sacudir()
		await get_tree().create_timer(1.3).timeout
		if is_instance_valid(nivel) and nivel.is_inside_tree() and is_instance_valid(j):
			j.figura.visible = true
			nivel.accidentado(self, metros)
	await get_tree().create_timer(6.0).timeout
	queue_free()


func _actitud(dt: float) -> void:
	var c := 0.0
	if en_tierra:
		if tejado.is_empty() and not _sobre_agua():
			var f := -global_basis.z * 2.0
			c = clampf(atan2(nivel.suelo(global_position + f) - nivel.suelo(global_position - f), 4.0), -.3, .3)
	elif tipo == "helicoptero":
		c = -.26 * clampf(rapidez / maxima, -.5, 1.0)
	else:
		c = clampf(atan2(vy, maxf(rapidez, 12.0)) * 1.15 + .05 * smoothstep(40.0, 18.0, rapidez), -.4, .45)
	_cabeceo = lerpf(_cabeceo, c, minf(dt * 3.0, 1.0))
	if conductor == null:
		_ladeo = lerpf(_ladeo, 0.0, minf(dt * 3.0, 1.0))
	modelo.rotation = Vector3(_cabeceo, 0, _ladeo)
	if vueltas > .3 and not en_tierra:
		modelo.position.y = sin(t * 1.7) * .05


## Dejar el aparato en lo alto de un edificio: se pisa la azotea de verdad, con su ascensor.
func bajar_en_azotea() -> void:
	var j := conductor
	if nivel.perseguido() or nivel.alerta_maxima() > .6:
		UI.aviso("Te están viendo. Despístalos antes de bajar.", true)
		return
	var d := tejado
	var arriba := en_helipuerto(d)
	var al_lado := Vector3(d.q.x, 0, d.q.z) + Vector3(2.0 if arriba else -.85, 0, 0.0 if arriba else 3.6).rotated(Vector3.UP, d.giro)
	j.abandonar()
	j.trasladar(Vector3(global_position.x, 0, global_position.z), global_position.y)
	await Interior.entrar(nivel as Ciudad, d, "helipuerto" if arriba else "azotea", d.portal + (d.portal - d.q).normalized() * .9, al_lado)

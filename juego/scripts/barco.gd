# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Barco extends Coche
## Lancha, velero o yate. Comparte con los coches subir, bajar y cargar un cuerpo; en lo demás manda el agua.

## Largo, ancho, velocidad punta, aceleración, giro, puesto de mando (pies), timón (desde los pies), desde dónde se alcanza.
const TIPOS := {
	"lancha": [6.4, 2.3, 20.0, 6.5, 1.15, Vector3(-.0, .14, .62), Vector3(0, .84, -.38), 4.0],
	"velero": [9.2, 2.9, 11.0, 2.2, .62, Vector3(0, .32, 3.75), Vector3(0, .88, -.5), 4.6],
	"yate": [17.0, 4.8, 14.0, 2.4, .42, Vector3(0, 1.0, 5.6), Vector3.ZERO, 7.5],
}
const NOMBRES := {"lancha": "la lancha", "velero": "el velero", "yate": "el yate"}
const VIENTO := Vector3(.906, 0, .423)      ## Hacia dónde sopla.

var tipo := "lancha"
var largo := 6.4
var ancho := 2.3
var estela: CPUParticles3D
var mayor: Node3D
var foque: Node3D
var _deriva := Vector3.ZERO
var _escora := 0.0
var _vela := 1.0
var tirar: Punto


static func botar(n: Nivel, t: String, pos: Vector3, giro: float, pintura := Color(.8, .8, .78), poli := false) -> Barco:
	var b := Barco.new()
	var d: Array = TIPOS[t]
	b.nivel = n
	b.tipo = t
	b.largo = d[0]
	b.ancho = d[1]
	b.maxima = d[2]
	b.policial = poli
	b.alcance = d[7]
	b.camara_lejos = {"lancha": 9.5, "velero": 13.5, "yate": 20.0}[t]
	b.position = Vector3(pos.x, Costa.MAR, pos.z)
	b.rotation.y = giro
	b.collision_layer = 2
	b.collision_mask = 1 | 2 | 16 | 64
	b.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	b.modelo = Recursos.modelo(t, {"pintura": Color(.06, .1, .22) if poli else pintura})
	b.add_child(b.modelo)
	b.mayor = b.modelo.find_child("Mayor", true, false)
	b.foque = b.modelo.find_child("Foque", true, false)
	var f := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(b.ancho * .94, 2.6, b.largo * .95)
	f.shape = s
	f.position.y = .1
	b.add_child(f)
	b.motor.stream = Sonido.pista("motor_barco", true)
	b.motor.unit_size = 7.0
	b.motor.max_distance = 80.0
	b.motor.volume_db = -8
	b.add_child(b.motor)
	b.claxon.stream = Sonido.pista("claxon")
	b.add_child(b.claxon)
	b.maletero = Punto.crear("Subir el cuerpo a bordo", b.alcance + .4, 2.2, Color.TRANSPARENT)
	b.maletero.ilegal = true
	b.add_child(b.maletero)
	b.maletero.condicion = func() -> bool: return n.jugador.carga != null and b.cuerpo == null and absf(b.rapidez) < 1.5 and not b.has_meta("cerrado") and b.ruta.is_empty()
	b.maletero.usado.connect(func() -> void:
		n.meter_en_maletero(b)
		UI.aviso("Está a bordo, bajo una lona. Mar adentro nadie pregunta."))
	b.tirar = Punto.crear("Echarlo al fondo", 9.0, 3.0, Color.TRANSPARENT)
	b.tirar.en_coche = true
	b.tirar.ilegal = true
	b.tirar.prioridad = 2
	b.add_child(b.tirar)
	b.tirar.condicion = func() -> bool: return b.cuerpo != null and b.conductor != null and absf(b.rapidez) < 2.0 and b.mar_adentro()
	b.tirar.usado.connect(func() -> void: n.cuerpo_al_mar(b))
	b.add_to_group("coches")
	b.add_to_group("barcos")
	n.add_child(b)
	return b


## Alguien a bordo que lleva el timón. No se baja ni se entera de nada.
func tripular() -> void:
	var f := Figura.new()
	modelo.add_child(f)
	f.vestir("civil", randi() % 40)
	f.transform = Transform3D(Basis(), TIPOS[tipo][5])
	f.timon = TIPOS[tipo][6]
	f.animar(.1, 0.0)


## Lejos de cualquier muelle o playa.
func mar_adentro() -> bool:
	var p := global_position
	if p.x < Costa.PUENTE_B:
		return minf(p.x - Costa.PUENTE_A, Costa.PUENTE_B - p.x) > 55.0 and absf(p.z - Costa.PUENTE_Z) > 40.0
	return p.x > 860.0 or absf(p.z) > Costa.FONDO + 50.0


func reparar() -> void:
	pass


func abollar(_en: Vector3, fuerza: float) -> void:
	dano = minf(dano + fuerza * .01, .8)


func recibir_golpe(en: Vector3, hacia: Vector3, dv: float) -> void:
	hacia.y = 0.0
	_deriva += hacia.normalized() * dv * (.5 if tipo == "lancha" else .15)
	abollar(en, dv)


func sentar(f: Figura) -> void:
	var d: Array = TIPOS[tipo]
	f.global_transform = modelo.global_transform * Transform3D(Basis(), d[5])
	f.timon = d[6]


func salida() -> Vector3:
	var mejor := Vector3.INF
	var dist := alcance + 2.6
	for r: float in [ancho * .5 + .9, ancho * .5 + 2.0, largo * .5 + 1.0]:
		for k in 16:
			var p := global_position + Vector3(r, 0, 0).rotated(Vector3.UP, k * TAU / 16.0)
			p.y = .5
			var d := p.distance_to(global_position)
			if d < dist and nivel.suelo(p) > -.9 and nivel.libre(p):
				mejor = p
				dist = d
	if mejor != Vector3.INF:
		return mejor
	for l: float in [-1.0, 1.0]:      # no hay tierra a mano: al agua
		var p := global_transform * Vector3(l * (ancho * .5 + .8), 0, largo * .2)
		if nivel.suelo(Vector3(p.x, -2, p.z)) < -1.0:
			return Vector3(p.x, -2.0, p.z)
	return Vector3.INF


func ocupar(j: Jugador) -> void:
	conductor = j
	ruta.clear()
	rapidez = 0.0
	j.figura.visible = true
	if tipo != "velero":
		motor.play()
	if nivel.noche and faros == null:
		faros = SpotLight3D.new()
		faros.position = Vector3(0, 1.6, -largo * .4)
		faros.rotation.x = -.14
		faros.spot_range = 45
		faros.spot_angle = 30
		faros.light_energy = 12.0
		add_child(faros)
	if tipo == "velero":
		UI.aviso("De cara al viento no avanza: ábrete a un lado. El viento va hacia la playa.")


func soltar() -> void:
	if conductor:
		conductor.figura.timon = Vector3.ZERO
		conductor.figura.transform = Transform3D(Basis(Vector3.UP, conductor.figura.global_rotation.y), Vector3.ZERO)
	conductor = null
	motor.stop()


## Cuánto empuja el viento según el rumbo: nada de proa, lo máximo de través.
func empuje_vela() -> float:
	var rumbo_al_viento := (-global_basis.z).dot(-VIENTO)      # 1: proa al viento
	return smoothstep(.86, .45, rumbo_al_viento) * (1.0 - .28 * smoothstep(.55, 1.0, -rumbo_al_viento))


func _physics_process(dt: float) -> void:
	t += dt
	for k in luces.size():
		luces[k].light_energy = 5.0 if (int(t * 5.0) + k) % 2 == 0 else 0.0
	if nivel.jugador == null:
		return
	var d: Array = TIPOS[tipo]
	var lejos := global_position.distance_squared_to(nivel.jugador.global_position) > 40000.0
	var aire: float = nivel.clima.a.viento if nivel.clima else .2
	if not Juego.bloqueado:
		var gas := 0.0
		var giro := 0.0
		if conductor:
			var e := conductor.entrada()
			gas = -e.y
			giro = -e.x
		elif not ruta.is_empty():
			var p := ruta[i_ruta]
			if Vector2(p.x - global_position.x, p.z - global_position.z).length() < 12.0:
				i_ruta = (i_ruta + 1) % ruta.size()
			giro = clampf(_hacia(p), -1.0, 1.0)
			gas = crucero / maxima
		if conductor or not ruta.is_empty() or absf(rapidez) > .05 or _deriva.length() > .05:
			var punta: float = maxima * (1.0 - .4 * dano)
			if tipo == "velero" and gas > 0.0 and ruta.is_empty():
				punta = maxf(2.6, punta * empuje_vela() * (.62 + .38 * clampf(aire, 0.0, 1.0)))
			var meta := gas * (punta if gas > 0.0 else 3.5)
			rapidez = move_toward(rapidez, meta, (d[3] if absf(gas) > .05 else 2.4) * dt)
			var mando := clampf(absf(rapidez) / 4.0, .12 if gas != 0.0 else 0.0, 1.0)
			rotate_y(giro * d[4] * mando * signf(rapidez if rapidez else 1.0) * dt)
			var proa := -global_basis.z
			_deriva = _deriva.lerp(proa * rapidez, 1.0 - exp(-dt * (2.2 if tipo == "lancha" else 1.6)))
			velocity = Vector3(_deriva.x, 0, _deriva.z)
			var antes := velocity
			move_and_slide()
			position.y = Costa.MAR
			if get_slide_collision_count() > 0:
				_tocar(antes)
			_escora = lerpf(_escora, giro * mando * (.3 if tipo == "lancha" else .1), dt * 2.5)
			if conductor:
				motor.pitch_scale = .6 + absf(rapidez) / maxima * 1.3
	if lejos:
		return
	# cabeceo del oleaje
	var ola := (.5 + aire) * (1.0 if tipo == "lancha" else (.7 if tipo == "velero" else .35))
	var f := t * 1.1 + global_position.x * .08 + global_position.z * .05
	modelo.position.y = sin(f) * .07 * ola + clampf(absf(rapidez) / 20.0, 0.0, 1.0) * (.16 if tipo == "lancha" else 0.0)
	var planeo := clampf(rapidez / maxima, 0.0, 1.0)
	modelo.rotation = Vector3(sin(f * .8 + 1.0) * .022 * ola + planeo * (.075 if tipo == "lancha" else .015), 0, sin(f * .67) * .035 * ola + _escora)
	if mayor:
		_cazar(dt, aire)
	_espuma()


func _tocar(antes: Vector3) -> void:
	for i in get_slide_collision_count():
		var k := get_slide_collision(i)
		var n := k.get_normal()
		n.y = 0.0
		if n.length() < .3:
			continue
		n = n.normalized()
		var v := antes.dot(-n)
		if v < .3:
			continue
		var o := k.get_collider() as Coche
		if o is Barco and conductor and not o.conductor and not o.has_meta("cerrado"):
			o._deriva -= n * get_physics_process_delta_time() * 9.0 * ancho / o.ancho      # lo aparta a empujones
		if v > 2.5 and t - _ultimo_toque > .5:
			_ultimo_toque = t
			if conductor:
				Sonido.tocar("choque_leve", -4.0, .8)
			abollar(k.get_position(), v)
			if o:
				o.recibir_golpe(k.get_position(), -n, v * .5)
		if o is Barco and conductor and not o.conductor and v < 6.0:
			rapidez *= .992
		else:
			rapidez *= 1.0 - .7 * absf(n.dot(global_basis.z))
		_deriva = _deriva.slide(n)
		return


var _ultimo_toque := -9.0


## Las velas se abren hacia donde sopla y gualdrapean si se las pone de cara.
func _cazar(dt: float, aire: float) -> void:
	var v := global_transform.basis.inverse() * VIENTO
	var banda := -1.0 if v.x < 0.0 else 1.0
	var abierta := clampf(acos(clampf(v.z, -1.0, 1.0)) / PI, 0.0, 1.0)      # 0: viento de proa, 1: de popa
	_vela = lerpf(_vela, banda * lerpf(.08, 1.25, abierta), minf(dt * 1.8, 1.0))
	var flamea := (1.0 - empuje_vela()) * sin(t * 9.0) * .06
	mayor.rotation.y = _vela + flamea
	if foque:
		foque.rotation.y = _vela * .6 + flamea
	_escora = lerpf(_escora, -banda * empuje_vela() * .2 * clampf(aire + .3, 0.0, 1.0) * (1.0 if conductor else .25), dt)


func _espuma() -> void:
	if UI.automatico and DisplayServer.get_name() == "headless":
		return
	if estela == null:
		if absf(rapidez) < 1.0:
			return
		estela = CPUParticles3D.new()
		var q := PlaneMesh.new()
		q.size = Vector2(1.6, 1.6)
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = Recursos.mancha()
		m.roughness = .9
		q.material = m
		estela.mesh = q
		estela.amount = 70
		estela.lifetime = 4.5
		estela.local_coords = false
		estela.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		estela.emission_box_extents = Vector3(ancho * .35, .01, .3)
		estela.gravity = Vector3.ZERO
		estela.direction = Vector3.RIGHT
		estela.spread = 180.0
		estela.flatness = 1.0
		estela.initial_velocity_min = .1
		estela.initial_velocity_max = .7
		estela.angle_max = 0.0
		estela.scale_amount_min = .7
		estela.scale_amount_max = 1.9
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(.9, .95, .97, .55), Color(.85, .92, .95, .3), Color(.8, .9, .93, 0)])
		g.offsets = PackedFloat32Array([0, .3, 1])
		estela.color_ramp = g
		estela.position = Vector3(0, .04, largo * .48)
		add_child(estela)
	estela.emitting = absf(rapidez) > 1.2

# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Figura extends Node3D
## Persona con esqueleto y captura de movimiento (Microsoft Rocketbox, licencia MIT).

const ROPAS := {
	"heroe": ["heroe"], "policia": ["poli1", "poli2", "poli3"], "asesino": ["asesino"], "preso": ["preso"], "guardia": ["guardia"], "granjero": ["granjero"], "detenido": ["detenido"], "acusado": ["acusado"],
	"traje": ["traje1", "traje2", "traje3", "traje4", "civil4"], "medica": ["medica"], "amparo": ["amparo"], "leo": ["leo"], "remedios": ["remedios"], "nico": ["nico"],
	"civil": ["civil1", "civil8", "civil3", "civil10", "civil5", "civil9", "civil2", "civil11", "civil4", "civil12", "civil6", "civil13", "civil7"],
	# quien pasa por la calle. Las escenas con papel usan «civil»: su semilla decide si es hombre o mujer, y no debe cambiar
	"calle": ["civil1", "civil8", "civil3", "civil10", "civil5", "civil9", "civil2", "civil11", "civil4", "civil12", "civil6", "civil13", "civil7", "civil25", "civil14", "civil26", "civil15", "civil27", "civil16", "civil28", "civil17", "civil29", "civil18", "civil30", "civil19", "civil31", "civil20", "civil32", "civil21", "civil22", "civil23", "civil24"],
}
## El protagonista con otra ropa: la cabeza es siempre la suya y el cuerpo reutiliza estas texturas.
const CUERPO := {"detenido": "heroe", "acusado": "traje1"}
const MUJERES := ["poli3", "traje4", "medica", "civil8", "civil9", "civil10", "civil11", "civil12", "civil13", "amparo", "remedios", "civil25", "civil26", "civil27", "civil28", "civil29", "civil30", "civil31", "civil32"]
const CADERA := 0.895            ## Altura de cadera con la que se grabaron las animaciones.
const PIERNA := 0.84
const X := Vector3.RIGHT

static var _lib: AnimationLibrary
static var _escenas := {}
static var _mats := {}

var modelo: Node3D
var sombra: MeshInstance3D
var esq: Skeleton3D
var anim: AnimationPlayer
var h := {}                      ## Hueso -> índice.
var mujer := false
var t := 0.0
var nado := 0.0                ## 1: tendido en el agua, a crol.
var timon := Vector3.ZERO        ## Centro de la rueda que sujeta, si lleva un barco.
var agachado := 0.0
var cargando := false              ## Lleva un cuerpo al hombro.
var gesto: Gesto                   ## Trabajo manual en curso: manda sobre brazos, espalda y piernas.
var alza_l := false            ## Alumbra con la linterna.
var alza_r := false            ## Empuña algo.
var _alza_l := 0.0
var _alza_r := 0.0
var telefono := false
var paraguas := false:
	set(v):
		if v != paraguas:
			paraguas = v
			_abrir_paraguas()
var mirada := 0.0                ## Giro de la cabeza hacia algo (radianes, positivo a su izquierda).
var _mirada := 0.0
var _tela: Node3D
var _movil: Node3D
var _brazo := 0.0
var _pendiente := 0.0
var _postura := false
var _brazos := 0.0
var asiento := 0.0               ## Altura de la cadera sobre el piso del vehículo, si va sentado.
var salto := 0.0                 ## Encoge las piernas para pasar por encima de algo.
var guardia := 0.0               ## Puños en alto; 1 = cubierto del todo.
var impacto := 0.0               ## Acaba de recibir un golpe: se va apagando.
var semilla_baile := 0
static var pulsos := 0.0         ## Por dónde va la música que se baila.
var baile := 0.0                ## Cuánto baila (0 a 1).
var vertigo := 0.0               ## Pierde el equilibrio (hasta 1) o cae al vacío (más de 1).
var cara: MeshInstance3D         ## La cabeza, con sus gestos.
var animo := ""                  ## «sonrisa», «pena», «enfado» o nada.
var cerrados := false            ## Ojos cerrados: inconsciente o muerto.
var _gesto := {}                 ## Cuánto hay puesto de cada gesto.
var _guino := 2.0                ## Segundos hasta el próximo parpadeo.
var _punch := 1.0                ## Recorrido del puñetazo, de 0 a 1.
var _punch_l := "R"
var _punch_f := false


func vestir(ropa: String, semilla := 0) -> Figura:
	if modelo:
		modelo.free()
	var ops: Array = ROPAS.get(ropa, ROPAS["civil"])
	var quien: String = ops[semilla % ops.size()]
	mujer = quien in MUJERES
	if not _escenas.has(quien):      # se guarda: leerlo del disco a mitad de partida es un tirón
		_escenas[quien] = load("res://personas/%s.glb" % quien)
	modelo = (_escenas[quien] as PackedScene).instantiate()
	add_child(modelo)
	esq = modelo.find_children("*", "Skeleton3D", true, false)[0]
	for m: MeshInstance3D in modelo.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			m.set_surface_override_material(i, _material(quien, m.mesh.surface_get_material(i).resource_name))
	cara = modelo.find_child("Cara", true, false)
	_gesto.clear()
	_guino = 1.0 + fposmod(semilla * .73, 3.0)
	for i in esq.get_bone_count():
		h[esq.get_bone_name(i).trim_prefix("Bip01 ")] = i
	esq.motion_scale = esq.get_bone_global_rest(h["Pelvis"]).origin.y / CADERA
	anim = AnimationPlayer.new()
	modelo.add_child(anim)
	anim.add_animation_library("", _animaciones())
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	anim.playback_default_blend_time = 0.22
	semilla_baile = semilla
	t = semilla * 1.37
	_postura = semilla % 2 == 1
	anim.play(_quieto())
	anim.seek(fposmod(t, 6.0), true)
	if semilla:
		var r := RandomNumberGenerator.new()
		r.seed = semilla * 7919 + 3
		modelo.scale = Vector3.ONE * r.randf_range(.96, 1.03)
	if sombra == null:
		sombra = Recursos.sombra(.8, .8, .5)
		add_child(sombra)
	return self


## Otra cara con el mismo cuerpo: las cabezas comparten el reparto de la textura.
func cambiar_cara(de: String) -> void:
	for m: MeshInstance3D in modelo.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			if m.mesh.surface_get_material(i).resource_name in ["head", "cara"]:
				var x := _material(de, "head")
				if x:
					m.set_surface_override_material(i, x)


func _quieto() -> String:
	return "quieta" if mujer else ("quieto2" if _postura else "quieto")


static func _animaciones() -> AnimationLibrary:
	if _lib == null:
		var e := (load("res://personas/animaciones.glb") as PackedScene).instantiate()
		_lib = (e.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer).get_animation_library("")
		for a in _lib.get_animation_list():
			_lib.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		e.free()
	return _lib


static func _material(quien: String, parte: String) -> StandardMaterial3D:
	var k := quien + "_" + parte
	if not _mats.has(k):
		var m := StandardMaterial3D.new()
		var ruta: String = "res://personas/" + ("heroe_head" if parte == "cara" else (k if parte == "cuello" else CUERPO.get(quien, quien) + "_" + parte))
		var pelo := parte in ["opacity", "glasses"]
		if not ResourceLoader.exists(ruta + "_c.jpg") and not ResourceLoader.exists(ruta + "_c.png"):
			return null
		m.albedo_texture = load(ruta + ("_c.png" if pelo and ResourceLoader.exists(ruta + "_c.png") else "_c.jpg"))
		if ResourceLoader.exists(ruta + "_n.jpg"):
			m.normal_enabled = true
			m.normal_texture = load(ruta + "_n.jpg")
		m.roughness = .55 if parte in ["head", "cara", "cuello"] else .8
		m.metallic_specular = .4
		if pelo:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = .45
			m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE      # sin esto, mechones enteros salen negros
			m.alpha_antialiasing_edge = .3
			m.metallic_specular = .2
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[k] = m
	return _mats[k]


## Parpadea, mueve la boca con la voz que suena y pone la cara que toca. Solo de cerca: a más de doce metros no se aprecia.
func _gesticular(dt: float) -> void:
	_guino -= dt
	if _guino < -.16:
		_guino = randf_range(1.6, 5.2)
	var hablo := Sonido.orador == self
	var meta := {
		"parpadeo": 1.0 if cerrados else (sin(clampf(-_guino / .16, 0.0, 1.0) * PI) if _guino < 0.0 else 0.0),
		"abre": Sonido.boca.x if hablo else 0.0, "redonda": Sonido.boca.y if hablo else 0.0,
		"sonrisa": .65 if animo == "sonrisa" else 0.0, "pena": .8 if animo == "pena" else 0.0, "enfado": .75 if animo == "enfado" else 0.0,
	}
	for k: String in meta:
		var v: float = meta[k]
		if k != "parpadeo":
			v = lerpf(_gesto.get(k, 0.0), v, minf(dt * (22.0 if k in ["abre", "redonda"] else 4.0), 1.0))
		if absf(v - _gesto.get(k, 0.0)) > .004 or v == 0.0 and _gesto.get(k, 0.0) != 0.0:
			_gesto[k] = v
			cara.set("blend_shapes/" + k, v)


## Gira un hueso alrededor de un eje del cuerpo, no del suyo propio.
func _girar(hueso: String, eje: Vector3, ang: float) -> void:
	var i: int = h[hueso]
	var padre := esq.get_bone_global_pose(esq.get_bone_parent(i)).basis.get_rotation_quaternion()
	esq.set_bone_pose_rotation(i, padre.inverse() * Quaternion(eje, ang) * padre * esq.get_bone_pose_rotation(i))


func pegar(lado: String, fuerte := false) -> void:
	_punch = 0.0
	_punch_l = lado
	_punch_f = fuerte


## Cuelga un objeto de la mano, con el mango en la palma.
func sostener(cosa: Node3D, lado: String) -> Node3D:
	var g := BoneAttachment3D.new()
	g.bone_name = esq.get_bone_name(h[lado + " Hand"])
	esq.add_child(g)
	g.add_child(cosa)
	cosa.position = Vector3(.09, .03, 0)
	cosa.rotation = Vector3(PI / 2 if lado == "R" else -PI / 2, 0, 0)      # el pulgar mira a +Z en la derecha y a -Z en la izquierda
	return g


## Guardia, puñetazos y retroceso al encajarlos. Se suma a lo que hagan las piernas.
func _boxear(dt: float) -> void:
	_punch = minf(_punch + dt / (.5 if _punch_f else .4), 1.0)
	impacto = move_toward(impacto, 0.0, dt * 2.6)
	var g := maxf(guardia, 1.0 if _punch < 1.0 else 0.0)
	if g > .01:
		var antes := postura()
		_girar("Spine", X, -.12)
		_girar("Spine1", Vector3.UP, -.22)
		var ext := sin(minf(_punch / .8, 1.0) * PI) if _punch < .8 else 0.0
		if ext > 0.0:
			_girar("Spine1", Vector3.UP, (.55 if _punch_l == "R" else -.35) * ext * (1.3 if _punch_f else 1.0))
		var alta := 1.0 if guardia > .9 else 0.0
		for l: String in ["L", "R"]:
			var s := -1.0 if l == "L" else 1.0
			var reposo := Vector3(s * (.13 - .05 * alta), 1.38 + .1 * alta, -.34 + (.06 if l == "R" else 0.0))
			var meta := reposo
			if l == _punch_l and ext > 0.0:
				var arco := Vector3(s * .28 * sin(ext * PI) if _punch_f else 0.0, 0, 0)
				meta = reposo.lerp(Vector3(s * -.02, 1.5, -.74), ext) + arco
			mano(l, meta, Vector3.ZERO, Vector3(-s, -.25, 0).lerp(Vector3.DOWN, ext if l == _punch_l else 0.0), 1.0, Vector3(s * .6, -1, .15))
		mezclar(antes, g)
	if impacto > .01:
		_girar("Spine1", X, .28 * impacto)
		_girar("Neck", X, .35 * impacto)
		_girar("Neck", Vector3.UP, .35 * impacto * (1.0 if _punch_f else -1.0))


var desplome: Desplome           ## Cayendo o ya caído por su propio peso.
var _de_pie := 1.0               ## Se está incorporando: 0 tendido, 1 en pie.
var _tumbada := []
var _tumbada_en := Transform3D()


## Cae por su propio peso si alguien lo está viendo; si no, queda tendido sin más.
func desplomar(quien: Node3D, niv: Nivel, empuje: Vector3, arriba := .7) -> Desplome:
	soltar_desplome()
	if not Desplome.cabe(quien):
		tumbar()
		return null
	_cerrar_ojos()
	if modelo:
		modelo.rotation = Vector3.ZERO
		modelo.position = Vector3.ZERO
	vertigo = 0.0
	return Desplome.poner(self, quien, niv, empuje, arriba)


func soltar_desplome() -> void:
	if desplome:
		desplome.queue_free()
		desplome.fin = true
		desplome = null


## Se incorpora poco a poco desde como haya quedado.
func incorporar() -> void:
	if desplome == null:
		levantar()
		return
	desplome.acabar()
	var hijo := get_parent() as Node3D
	var g := global_transform
	var va := g.basis.y * (1.0 if desplome.de_bruces() else -1.0)      # boca arriba se incorpora hacia los pies
	var giro := atan2(-va.x, -va.z)
	_tumbada = postura()
	soltar_desplome()
	levantar()
	rotation.y = giro - hijo.global_rotation.y
	_tumbada_en = transform.affine_inverse() * (hijo.global_transform.affine_inverse() * g)
	_de_pie = 0.0


## Vuelve a ponerse en pie tras [method tumbar].
func levantar() -> void:
	soltar_desplome()
	_de_pie = 1.0
	cerrados = false
	sombra.visible = true
	rotation.x = 0.0
	position.y = 0.0


func _cerrar_ojos() -> void:
	cerrados = true
	if cara:      # ya no se vuelve a animar: se cierran aquí
		_gesto["parpadeo"] = 1.0
		cara.set("blend_shapes/parpadeo", 1.0)


func tumbar() -> void:
	_cerrar_ojos()
	sombra.visible = false
	anim.stop()      # desde la zancada que llevase, una mano o un pie quedaban bajo el suelo
	anim.play("quieto", 0.0)
	anim.seek(0.0, true)
	rotation.x = -PI / 2
	position.y = 0.14
	_girar("L UpperArm", Vector3.BACK, .7)
	_girar("R UpperArm", Vector3.BACK, -.35)
	_girar("R Calf", X, -.3)      # boca abajo: la rodilla en el suelo y el pie un poco en alto


## Cuerpo sin vida: [param w] va de 0 (tendido) a 1 (doblado sobre un hombro); hasta 2, encogido con las rodillas al pecho.
func inerte(w: float) -> void:
	soltar_desplome()
	var e := maxf(w - 1.0, 0.0)
	w = minf(w, 1.0)
	sombra.visible = false
	rotation = Vector3.ZERO
	position = Vector3.ZERO
	anim.stop()
	anim.play("quieto", 0.0)
	anim.seek(0.0, true)
	_girar("Spine1", X, -.62 * w)
	_girar("Spine2", X, -.55 * w)
	_girar("Neck", X, -.35 * w)
	_girar("L UpperArm", Vector3.BACK, .7 * (1.0 - w))
	_girar("R UpperArm", Vector3.BACK, -.35 * (1.0 - w))
	for l: String in ["L", "R"]:
		_girar(l + " UpperArm", X, 1.75 * w)
		_girar(l + " Forearm", X, .25 * w)
	_girar("L Thigh", X, 1.15 * w + .5 * e)
	_girar("R Thigh", X, 1.2 * w + .45 * e)
	_girar("L Calf", X, -.30 * w - 1.7 * e)
	_girar("R Calf", X, -.3 + .05 * w - 1.6 * e)


func _global(hueso: String) -> Transform3D:
	return esq.get_bone_global_pose(h[hueso])


## Aplica un giro expresado en el espacio de la figura.
func _llevar(i: int, q: Quaternion) -> void:
	var padre := esq.get_bone_global_pose(esq.get_bone_parent(i)).basis.get_rotation_quaternion()
	esq.set_bone_pose_rotation(i, (padre.inverse() * q * padre * esq.get_bone_pose_rotation(i)).normalized())


func _entre(a: Vector3, b: Vector3) -> Quaternion:
	a = a.normalized()
	b = b.normalized()
	var e := a.cross(b)
	if e.length_squared() < 1e-9:
		return Quaternion.IDENTITY
	return Quaternion(e.normalized(), a.angle_to(b))


## Cinemática inversa de dos huesos: lleva el extremo a [param meta] doblando hacia [param polo].
func extremidad(a: String, b: String, c: String, meta: Vector3, polo: Vector3) -> void:
	var s := _global(a).origin
	var e := _global(b).origin
	var w := _global(c).origin
	var l1 := s.distance_to(e)
	var l2 := e.distance_to(w)
	var d := clampf(s.distance_to(meta), .08, (l1 + l2) * .998)
	var u := (meta - s).normalized()
	var p := (polo - u * polo.dot(u)).normalized()
	var co := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var codo := s + u * l1 * co + p * l1 * sqrt(1.0 - co * co)
	_llevar(h[a], _entre(e - s, codo - s))
	e = _global(b).origin
	_llevar(h[b], _entre(_global(c).origin - e, s + u * d - e))


## Lleva la palma a [param pos]. Si agarra una barra, [param eje] es hacia dónde apunta el pulgar; si empuja, [param palma] es hacia dónde mira la mano.
func mano(l: String, pos: Vector3, eje: Vector3, palma: Vector3, puno: float, codo: Vector3) -> void:
	var s := _global(l + " UpperArm").origin
	var ant := pos - (s + codo.normalized() * .28)      # dirección aproximada del antebrazo
	var base: Basis
	if eje != Vector3.ZERO:
		var z := eje.normalized() * (1.0 if l == "R" else -1.0)
		var x := (ant - z * ant.dot(z)).normalized()
		base = Basis(x, z.cross(x), z)
	else:
		var y := (palma if palma != Vector3.ZERO else Vector3.DOWN).normalized()
		var x := (ant - y * ant.dot(y)).normalized()
		base = Basis(x, y, x.cross(y))
	extremidad(l + " UpperArm", l + " Forearm", l + " Hand", pos - base * Vector3(.088, .038, 0), codo)
	var i: int = h[l + " Hand"]
	var q := base.get_rotation_quaternion()
	_llevar(i, q * _global(l + " Hand").basis.get_rotation_quaternion().inverse())
	if h.has(l + " Finger2"):
		_llevar(h[l + " Finger2"], Quaternion(base.z, puno * 1.05))
		_llevar(h[l + " Finger21"], Quaternion(base.z, puno * 1.15))


func pie(l: String, pos: Vector3, punta: float, giro := 0.0) -> void:
	extremidad(l + " Thigh", l + " Calf", l + " Foot", pos, Vector3(-.12 if l == "L" else .12, .25, -1.0))
	var i: int = h[l + " Foot"]
	var q := Quaternion(Vector3.UP, giro) * Quaternion(X, punta) * esq.get_bone_global_rest(i).basis.get_rotation_quaternion()
	_llevar(i, q * _global(l + " Foot").basis.get_rotation_quaternion().inverse())


## Copia y mezcla de la postura, para entrar y salir de un gesto sin saltos.
func postura() -> Array:
	var r := [esq.get_bone_pose_position(h["Pelvis"])]
	for i in esq.get_bone_count():
		r.append(esq.get_bone_pose_rotation(i))
	return r


func mezclar(antes: Array, w: float) -> void:
	esq.set_bone_pose_position(h["Pelvis"], antes[0].lerp(esq.get_bone_pose_position(h["Pelvis"]), w))
	for i in esq.get_bone_count():
		esq.set_bone_pose_rotation(i, (antes[i + 1] as Quaternion).slerp(esq.get_bone_pose_rotation(i), w))


func animar(dt: float, vel: float) -> void:
	if modelo == null or desplome:
		return
	# los lejanos se animan a menos fotogramas
	_pendiente += dt
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam and dt > 0.0:
		var d := cam.global_position.distance_squared_to(global_position)
		if cara and d < 144.0:
			_gesticular(_pendiente)
		if d > 900.0 and _pendiente < (.06 if d > 3600.0 else .03):
			return
		if d > 225.0 and _pendiente < 1.0 and cam.is_position_behind(global_position):      # nadie lo ve
			return
	dt = _pendiente
	_pendiente = 0.0
	t += dt
	var clip := _quieto()
	var ritmo := 1.0
	if vel > 4.4:
		clip = "correr_rapido"
		ritmo = vel / 5.84
	elif vel > 2.3:
		clip = "correr"
		ritmo = vel / 3.07
	elif vel > 0.1:
		clip = "andar_mujer" if mujer else "andar"
		ritmo = vel / (1.29 if mujer else 1.4)
	if anim.current_animation != clip:
		anim.play(clip)
	anim.speed_scale = ritmo
	anim.advance(dt)
	if agachado > 0.01:
		# muslo y pantorrilla compensados: el pie queda plano y algo por delante de la cadera
		var a := agachado * 1.02
		var b := agachado * .5
		var c: int = h["Pelvis"]
		esq.set_bone_pose_position(c, esq.get_bone_pose_position(c) - Vector3(0, PIERNA * .5 * (2.0 - cos(a) - cos(b)), 0))
		for l: String in ["L", "R"]:
			_girar(l + " Thigh", X, a)
			_girar(l + " Calf", X, -a - b)
			_girar(l + " Foot", X, b)
		_girar("Spine", X, -agachado * .45)
		_girar("Neck", X, agachado * .35)
	if asiento > 0.0:
		var c: int = h["Pelvis"]
		esq.set_bone_pose_position(c, esq.get_bone_pose_position(c) - Vector3(0, CADERA - asiento, 0))
		_girar("Spine", X, .12)
		_girar("Neck", X, -.1)
		for l: String in ["L", "R"]:
			pie(l, Vector3(-.13 if l == "L" else .13, .10, -.60), .35)
	if salto > .01:
		for l: String in ["L", "R"]:
			_girar(l + " Thigh", X, salto * (1.15 if l == "L" else .55))
			_girar(l + " Calf", X, -salto * (1.1 if l == "L" else 1.5))
			_girar(l + " UpperArm", X, salto * (1.1 if l == "R" else .5))
			_girar(l + " Forearm", X, salto * .7)
		_girar("Spine", X, -salto * .25)
	_mirada = move_toward(_mirada, clampf(mirada, -1.15, 1.15), dt * 3.0)
	if absf(_mirada) > .02:
		_girar("Neck", Vector3.UP, _mirada * .4)
		_girar("Head", Vector3.UP, _mirada * .6)
	for l: String in ["L", "R"]:       # los dedos no van en las animaciones: vuelven a su sitio
		if h.has(l + " Finger2"):
			esq.reset_bone_pose(h[l + " Finger2"])
			esq.reset_bone_pose(h[l + " Finger21"])
	_brazos = move_toward(_brazos, 1.0 if cargando else 0.0, dt * 5.0)
	if _brazos > 0.01 and gesto == null:
		var antes := postura()
		_girar("Spine1", X, -.10)
		_girar("Spine1", Vector3.BACK, .07)
		mano("R", Vector3(.16, 1.14, -.33), Vector3.ZERO, Vector3(.1, 0, 1), .25, Vector3(.7, -1, -.1))
		mezclar(antes, _brazos)
	_alza_l = move_toward(_alza_l, 1.0 if alza_l and not cargando else 0.0, dt * 5.0)
	_alza_r = move_toward(_alza_r, 1.0 if alza_r and not cargando and _punch >= 1.0 else 0.0, dt * 6.0)
	if gesto == null and _alza_l > .01:
		var antes := postura()
		mano("L", Vector3(-.24, 1.24, -.40), Vector3(.05, -.12, -1), Vector3.ZERO, 1.0, Vector3(-.6, -1, .25))
		mezclar(antes, _alza_l)
	if gesto == null and _alza_r > .01:
		var antes := postura()
		mano("R", Vector3(.30, .98, -.26), Vector3(-.15, .35, -1), Vector3.ZERO, 1.0, Vector3(.6, -.6, .6))
		mezclar(antes, _alza_r)
	_brazo = move_toward(_brazo, 1.0 if telefono or paraguas else 0.0, dt * 4.0)
	if _brazo > 0.01:
		_girar("R UpperArm", X, _brazo * (.55 if paraguas else .75))
		_girar("R Forearm", X, _brazo * (1.35 if paraguas else 1.95))
	if telefono and _movil == null:
		var g := BoneAttachment3D.new()
		g.bone_name = esq.get_bone_name(h["R Hand"])
		esq.add_child(g)
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(.15, .012, .07)
		b.material = Recursos.color(Color(.02, .02, .025), .15)
		m.mesh = b
		m.position = Vector3(.1, .03, 0)
		g.add_child(m)
		_movil = g
	if _movil:
		_movil.visible = telefono
	if modelo:
		modelo.rotation.x = -nado * (1.32 if vel > .5 else .5)
		modelo.position = Vector3(0, nado * (.97 if vel > .5 else .1), nado * (.75 if vel > .5 else .1))
	if timon != Vector3.ZERO and gesto == null:
		mano("L", timon + Vector3(-.17, .02, 0), Vector3.ZERO, Vector3(.2, 0, -1), .7, Vector3(-.6, -1, .2))
		mano("R", timon + Vector3(.17, .02, 0), Vector3.ZERO, Vector3(-.2, 0, -1), .7, Vector3(.6, -1, .2))
	if nado > .01:
		_nadar(vel)
	elif gesto == null and not cargando:
		_boxear(dt)
	if baile > .01 and vel < .1 and gesto == null:
		_bailar()
	if vertigo > .01:
		_bracear()
	if gesto:
		gesto.posar()
	if _de_pie < 1.0:
		_de_pie = minf(_de_pie + dt / 1.15, 1.0)
		var w := smoothstep(0.0, 1.0, _de_pie)
		var encoge := sin(w * PI)
		for l: String in ["L", "R"]:      # recoge las piernas antes de estirarse
			_girar(l + " Thigh", X, encoge * 1.1)
			_girar(l + " Calf", X, -encoge * 1.5)
		mezclar(_tumbada, w)
		var b := Transform3D(Basis(_tumbada_en.basis.get_rotation_quaternion().slerp(Quaternion.IDENTITY, w)), Vector3.ZERO)
		var cadera := Vector3(0, .93, 0)
		b.origin = (_tumbada_en * cadera).lerp(cadera - Vector3(0, encoge * .3, 0), w) - b.basis * cadera
		modelo.transform = Transform3D(b.basis.scaled(modelo.scale), b.origin)


## Peso de un pie a otro al compás, rodillas blandas y brazos sueltos. Cada cual con su estilo.
func _bailar() -> void:
	var f := (pulsos + (semilla_baile % 2)) * PI
	var estilo := semilla_baile % 3
	var s := sin(f)
	var c: int = h["Pelvis"]
	esq.set_bone_pose_position(c, esq.get_bone_pose_position(c) + Vector3(.055 * s, -.045 - .028 * cos(f * 2.0), 0) * baile)
	_girar("Spine", Vector3.BACK, -.10 * s * baile)
	_girar("Spine1", Vector3.UP, .20 * sin(f * (.5 if estilo == 1 else 1.0)) * baile)
	_girar("Head", X, .07 * cos(f * 2.0) * baile)
	for l: String in ["L", "R"]:
		var lado := 1.0 if l == "L" else -1.0
		var g := f + (0.0 if l == "L" else PI)
		var arriba := 1.75 if estilo == 2 else (.55 if estilo == 0 else .35)
		_girar(l + " UpperArm", X, (arriba + .28 * sin(g)) * baile)
		_girar(l + " UpperArm", Vector3.BACK, lado * (.22 + .10 * cos(g)) * baile)
		_girar(l + " Forearm", X, (1.25 + .35 * sin(g + .9) if estilo != 2 else .7 + .3 * sin(g)) * baile)
		pie(l, Vector3(-.15 if l == "L" else .15, .10 + maxf(0.0, sin(g)) * .05 * baile, -.02), 0.0)


## Brazos en molino y el cuerpo que se vence; en el aire, también patalea.
func _bracear() -> void:
	var w := minf(vertigo, 1.0)
	var aire := clampf(vertigo - 1.0, 0.0, 1.0)
	modelo.rotation.x = -.22 * w - 1.0 * aire + sin(t * 7.0) * .05 * w
	for k in 2:
		var l: String = ["L", "R"][k]
		var lado := 1.0 if k == 0 else -1.0
		_girar(l + " UpperArm", Vector3.BACK, lado * w * (1.45 + .35 * sin(t * 11.0 + k * 1.7)))
		_girar(l + " UpperArm", X, w * .7 * cos(t * 11.0 + k * 1.7))
		_girar(l + " Forearm", X, w * .5)
		_girar(l + " Thigh", X, aire * (.45 + .5 * sin(t * 9.0 + k * PI)))
		_girar(l + " Calf", X, -aire * (.7 + .4 * sin(t * 9.0 + k * PI + 1.0)))


## Crol si avanza; si no, se mantiene a flote moviendo brazos y piernas.
func _nadar(vel: float) -> void:
	for l: String in ["L", "R"]:
		var s := 1.0 if l == "L" else -1.0
		var f := t * (4.2 if vel > 2.3 else 2.8) + (0.0 if l == "L" else PI)
		esq.reset_bone_pose(h[l + " Thigh"])
		esq.reset_bone_pose(h[l + " Calf"])
		if vel > .5:
			_girar(l + " UpperArm", X, (fposmod(f, TAU)) * nado)
			_girar(l + " Thigh", X, sin(f * 2.4) * .28 * nado)
			_girar(l + " Calf", X, -(.25 + .2 * sin(f * 2.4 + 1.0)) * nado)
			_girar(l + " Foot", X, -.9 * nado)
		else:
			_girar(l + " UpperArm", Vector3.BACK, s * (.75 + .3 * sin(t * 2.2)) * nado)
			_girar(l + " UpperArm", X, .6 * nado)
			_girar(l + " Thigh", X, (.35 + .3 * sin(f)) * nado)
			_girar(l + " Calf", X, -(.7 + .3 * sin(f)) * nado)
	if vel > .5:
		_girar("Head", X, .75 * nado)


## Paraguas de ocho varillas, abierto sobre la cabeza y algo inclinado.
func _abrir_paraguas() -> void:
	if _tela:
		_tela.visible = paraguas
		return
	if not paraguas:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 8:
		var a := k * TAU / 8.0
		var b := (k + 1) * TAU / 8.0
		for i in 3:
			var p := []
			for q: Vector2 in [Vector2(a, i), Vector2(b, i), Vector2(b, i + 1), Vector2(a, i + 1)]:
				var r := sin(q.y / 3.0 * 1.25) * .62
				p.append(Vector3(cos(q.x) * r, cos(q.y / 3.0 * 1.25) * .34 - .34, sin(q.x) * r))
			var orden := [0, 1, 2, 0, 2, 3] if i > 0 else [0, 2, 3]
			for j: int in orden:
				st.add_vertex(p[j])
	st.generate_normals()
	var col: Color = [Color(.03, .03, .035), Color(.05, .08, .2), Color(.28, .03, .04), Color(.04, .04, .045), Color(.07, .16, .1)][int(t * 7.0) % 5]
	var m := Recursos.color(col, .45).duplicate() as StandardMaterial3D
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	_tela = Node3D.new()
	var tela := MeshInstance3D.new()
	tela.mesh = st.commit()
	tela.position.y = 2.18
	_tela.add_child(tela)
	var palo := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = .008
	c.bottom_radius = .012
	c.height = 1.0
	c.radial_segments = 6
	c.material = Recursos.color(Color(.1, .1, .1), .4)
	palo.mesh = c
	palo.position.y = 1.68
	_tela.add_child(palo)
	_tela.position = Vector3(.2, 0, -.26)
	_tela.rotation.z = -.05
	add_child(_tela)

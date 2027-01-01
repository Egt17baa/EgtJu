# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Gesto extends Node3D
## Un trabajo manual animado: herramienta en las manos, pies clavados en el suelo y efecto en el mundo.
## Cuelga de la figura de quien trabaja, que mira a -Z; todas las medidas van en metros de ese espacio.

## Gestos que dejan el mundo a medias si se interrumpen: se retoman donde estaban.
const LARGOS := ["enterrar", "hormigon", "lastre"]
const PIE_L := Vector3(-.13, .102, -.06)
const PIE_R := Vector3(.13, .102, .05)

## A qué distancia de lo que se trabaja se coloca quien trabaja; los que no están, no se mueven del sitio.
const DIST := {"palanca": .62, "ganzua": .52, "cables": .56, "cizallas": .93, "llave": .95, "recoger": .66, "grabadora": .56, "examinar": .80, "reanimar": .62,
	"aporrear": .55, "amenaza": .78, "coger": .66, "tarjeta": .52, "plantar": .72, "cosechar": .72, "cargar": .60, "maletero": .62, "sacar": .62, "cono": .62, "llamar": .62}

var tipo := ""
var figura: Figura
var nivel: Nivel
var cuerpo: Npc                 ## Quien está tendido o al hombro, si el gesto va de eso.
var coche: Coche
var dur := 1.0
var s := 0.0                    ## Segundos de gesto.
var antes := 0.0
var fijo := false      ## En este instante no se puede interrumpir.
var mezcla := 0.0
var saliendo := false
var util := {}                  ## Nombre -> Node3D de la herramienta.
var mundo: Node3D               ## Lo que queda en el sitio: fosa, montón, cuerda...
var piezas := {}
# canales de la postura
var cad := Vector3.ZERO
var inclina := 0.0
var giro := 0.0
var nuca := 0.0
var pies := [PIE_L, PIE_R]
var puntas := [0.0, 0.0]
var manos := {}                 ## "R"/"L" -> [posición, eje del pulgar, palma, puño, codo]
static var _hoja: Shader


static func crear(t: String, f: Figura, n: Nivel, d: float, resto := {}) -> Gesto:
	if f.gesto:
		f.gesto.queue_free()
	var g := Gesto.new()
	g.tipo = t
	g.figura = f
	g.nivel = n
	g.dur = d
	f.add_child(g)
	f.gesto = g
	if resto.is_empty():
		g.mundo = Node3D.new()
		n.add_child(g.mundo)
		g.anclar()
	else:
		g.mundo = resto["mundo"]
		g.piezas = resto["piezas"]
	return g


## El mundo del gesto se queda donde empezó, aunque la figura se recoloque.
func anclar() -> void:
	mundo.global_transform = Transform3D(Basis(Vector3.UP, figura.global_rotation.y), Vector3(figura.global_position.x, nivel.altura(figura.global_position), figura.global_position.z))


## Segundo en que el cuerpo ya está en el suelo: antes de eso no se puede dejar a medias.
func al_suelo() -> float:
	return 1.7 if tipo in ["enterrar", "hormigon"] else 1.5


func avanzar(p: float) -> void:
	antes = s
	fijo = false
	s = p * dur
	saliendo = false
	cad = Vector3.ZERO
	inclina = 0.0
	giro = 0.0
	nuca = 0.0
	pies = [PIE_L, PIE_R]
	puntas = [0.0, 0.0]
	manos = {}
	call("_" + tipo)


## Se llama al final de cada fotograma de la figura.
func posar() -> void:
	mezcla = move_toward(mezcla, 0.0 if saliendo else 1.0, get_physics_process_delta_time() * (3.2 if saliendo else 4.5))
	if mezcla <= 0.0 and saliendo:
		figura.gesto = null
		queue_free()
		return
	var previa := figura.postura()
	var pel: int = figura.h["Pelvis"]
	figura.esq.set_bone_pose_position(pel, Vector3(0, Figura.CADERA, 0) + cad)
	for k: Array in [["Spine", .15], ["Spine1", .45], ["Spine2", .40]]:
		figura._girar(k[0], Vector3.UP, giro * k[1])
		figura._girar(k[0], Figura.X, -inclina * k[1])
	figura._girar("Neck", Figura.X, -nuca * .45)
	figura._girar("Head", Figura.X, -nuca * .55)
	figura.pie("L", pies[0], puntas[0], .12)
	figura.pie("R", pies[1], puntas[1], -.16)
	for l: String in manos:
		var m: Array = manos[l]
		if m.size() > 5:      # mano que corre por el mango hasta donde alcanza el brazo
			var hombro := figura._global(l + " UpperArm").origin
			var w := 1.0
			while w > 0.0 and hombro.distance_to((m[5] as Vector3).lerp(m[0], w)) > .53:
				w -= .1
			m[0] = (m[5] as Vector3).lerp(m[0], maxf(w, 0.0))
		figura.mano(l, m[0], m[1], m[2], m[3], m[4])
	figura.mezclar(previa, smoothstep(0.0, 1.0, mezcla))
	for k: String in util:
		if util[k] and saliendo:
			util[k].scale = util[k].scale.normalized() * sqrt(3.0) * maxf(mezcla, .01)


## Guarda la herramienta. Lo que haya quedado en el mundo se queda.
func acabar(hecho: bool) -> void:
	saliendo = true
	if not hecho and tipo not in LARGOS and is_instance_valid(mundo):
		mundo.queue_free()
	if not hecho and tipo in LARGOS and is_instance_valid(cuerpo) and s < al_suelo():
		_cuerpo_en(tendido(Vector3(0, .17, -.72), PI / 2) if tipo == "lastre" else tendido(Vector3(.86, .17, -1.05), 0.0), 0.0)
	if is_instance_valid(cuerpo) and not hecho and tipo in ["cargar", "maletero", "sacar"]:
		_reponer_cuerpo()
	if coche and is_instance_valid(coche):
		coche.abrir_maletero(0.0)


func _reponer_cuerpo() -> void:
	match tipo:
		"cargar":
			_cuerpo_en(_tendido, 0.0)
		"maletero":
			if cuerpo.get_parent() == figura:
				_cuerpo_en(AL_HOMBRO, 1.0)
		"sacar":
			cuerpo.visible = false


# --- Herramientas de animación ---
## Valor en [param x] de una pista de claves [tiempo, valor], con entrada y salida suaves.
static func k(x: float, claves: Array) -> Variant:
	if x <= claves[0][0]:
		return claves[0][1]
	for i in range(1, claves.size()):
		if x < claves[i][0]:
			return lerp(claves[i - 1][1], claves[i][1], smoothstep(claves[i - 1][0], claves[i][0], x))
	return claves[-1][1]


func _en(x: float) -> bool:
	return antes < x and s >= x


func _son(nombre: String, x: float, db := -6.0, tono := 1.0) -> void:
	if _en(x):
		Sonido.tocar(nombre, db, tono * randf_range(.94, 1.06))


func _agarra(l: String, pos: Vector3, eje: Vector3, codo := Vector3.ZERO) -> void:
	manos[l] = [pos, eje, Vector3.ZERO, 1.0, codo if codo != Vector3.ZERO else Vector3(.55 if l == "R" else -.55, -1, .35)]


func _palma(l: String, pos: Vector3, palma: Vector3, puno := .15, codo := Vector3.ZERO) -> void:
	manos[l] = [pos, Vector3.ZERO, palma, puno, codo if codo != Vector3.ZERO else Vector3(.55 if l == "R" else -.55, -1, .35)]


## Las dos rodillas en tierra, para trabajar a ras de suelo.
func _hincar(w := 1.0) -> void:
	cad += Vector3(0, -.47, .10) * w
	pies = [PIE_L.lerp(Vector3(-.15, .13, .46), w), PIE_R.lerp(Vector3(.15, .13, .46), w)]
	puntas = [-.95 * w, -.95 * w]


func _rodilla(w := 1.0) -> void:
	cad += Vector3(0, -.43, .02) * w
	pies = [PIE_L.lerp(Vector3(-.14, .102, -.34), w), PIE_R.lerp(Vector3(.13, .14, .40), w)]
	puntas = [0.0, -.95 * w]


## Coloca la herramienta con el mango en [param mango] y la punta hacia [param punta]; su cara plana mira a [param cara].
func _util(nombre: String, mango: Vector3, punta: Vector3, cara := Vector3.UP) -> Transform3D:
	if not util.has(nombre):
		util[nombre] = Recursos.modelo(nombre)
		add_child(util[nombre])
	var y := (punta - mango).normalized()
	var x := y.cross(cara)
	x = x.normalized() if x.length() > .01 else Vector3.RIGHT
	var tr := Transform3D(Basis(x, y, x.cross(y)), mango)
	util[nombre].visible = true
	util[nombre].transform = tr
	return tr


func _guardar(nombre: String) -> void:
	if util.has(nombre):
		util[nombre].visible = false


func _pieza(nombre: String, hacer: Callable, padre: Node3D = null) -> Node3D:
	if not piezas.has(nombre) or not is_instance_valid(piezas[nombre]):
		piezas[nombre] = hacer.call()
		(padre if padre else mundo).add_child(piezas[nombre])
	return piezas[nombre]


func _particulas(pos: Vector3, dir: Vector3, que: String, n := 14) -> void:
	if UI.automatico and DisplayServer.get_name() == "headless":
		return
	var c := CPUParticles3D.new()
	var m := BoxMesh.new()
	c.one_shot = true
	c.explosiveness = .92
	c.amount = n
	c.direction = dir
	match que:
		"tierra", "cemento":
			m.size = Vector3(.035, .025, .03)
			m.material = Recursos.color(Color(.10, .075, .05) if que == "tierra" else Color(.33, .33, .32), .95)
			c.spread = 14.0
			c.initial_velocity_min = dir.length() * .8
			c.initial_velocity_max = dir.length() * 1.15
			c.scale_amount_min = .4
			c.scale_amount_max = 1.8
			c.lifetime = .75
		"chispas":
			m.size = Vector3(.006, .006, .05)
			m.material = Recursos.brillo(Color(1, .72, .35), 9.0)
			c.particle_flag_align_y = false
			c.spread = 55.0
			c.initial_velocity_min = .8
			c.initial_velocity_max = 2.2
			c.lifetime = .28
		"agua":
			m.size = Vector3(.03, .06, .03)
			m.material = Recursos.color(Color(.55, .6, .62, 1), .1)
			c.spread = 32.0
			c.initial_velocity_min = 2.0
			c.initial_velocity_max = 4.2
			c.scale_amount_min = .4
			c.lifetime = .9
		"ceniza":
			m.size = Vector3(.012, .002, .012)
			m.material = Recursos.color(Color(.04, .04, .04), 1.0)
			c.spread = 60.0
			c.gravity = Vector3(.2, -.7, 0)
			c.initial_velocity_min = .1
			c.initial_velocity_max = .5
			c.lifetime = 1.6
	c.mesh = m
	c.angle_max = 180.0
	c.emitting = true
	mundo.add_child(c)
	c.position = pos
	c.finished.connect(c.queue_free)


func _destello(pos: Vector3, color: Color, fuerza: float) -> void:
	var l: OmniLight3D = _pieza("destello", func() -> OmniLight3D: return OmniLight3D.new())
	l.omni_range = 4.0
	l.light_color = color
	l.light_energy = fuerza
	l.position = pos


# --- El cuerpo ---
## Sobre el hombro derecho: las piernas cuelgan por delante y el tronco por la espalda.
static var AL_HOMBRO := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, .12, .993), Vector3(0, .993, -.12)), Vector3(.17, 1.43, -1.02))
var _tendido := Transform3D()
var _doblado := -1.0


## Pone el cuerpo en una postura, en el espacio de la figura.
func _cuerpo_en(tr: Transform3D, doblado: float) -> void:
	if cuerpo == null or not is_instance_valid(cuerpo):
		return
	if absf(doblado - _doblado) > .004:
		_doblado = doblado
		cuerpo.figura.inerte(doblado)
	cuerpo.visible = true
	cuerpo.global_transform = figura.global_transform * tr


## De una colocación del cuerpo a otra, girando alrededor de la cadera.
static func _entre(a: Transform3D, b: Transform3D, w: float, arco := 0.0) -> Transform3D:
	var q := Basis(a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), w))
	var cadera := Vector3(0, .93, 0)
	return Transform3D(q, (a * cadera).lerp(b * cadera, w) + Vector3.UP * arco * sin(w * PI) - q * cadera)


## Tendido con la cabeza hacia [param cabeza] (radianes desde -Z) y las caderas en [param c].
static func tendido(c: Vector3, cabeza: float) -> Transform3D:
	var b := Basis(Vector3.UP, cabeza) * Basis(Vector3.RIGHT, -PI / 2)
	return Transform3D(b, c - b.y * .9)


## Arrodillarse junto al cuerpo, pasar los brazos por debajo y echárselo al hombro.
func _cargar() -> void:
	var x := s / dur
	if antes <= 0.0 or _tendido == Transform3D():
		_tendido = figura.global_transform.affine_inverse() * cuerpo.global_transform * cuerpo.figura.transform
	_rodilla(k(x, [[0.0, 0.0], [.22, 1.0], [.5, 1.0], [.85, 0.0]]))
	inclina = k(x, [[0.0, 0.0], [.22, 1.12], [.42, 1.12], [.7, .25], [1.0, .08]])
	cad.y -= k(x, [[0.0, 0.0], [.22, .05], [.42, .05], [.6, 0.0]])
	nuca = k(x, [[0.0, 0.0], [.2, -.2], [.6, 0.0]])
	giro = k(x, [[.5, 0.0], [.7, -.3], [1.0, 0.0]])
	var w: float = k(x, [[.34, 0.0], [.92, 1.0]])
	var tr := _entre(_tendido, AL_HOMBRO, w, .12)
	_cuerpo_en(tr, k(x, [[.34, 0.0], [.62, 1.0]]))
	var cin := tr * Vector3(0, .93, 0)
	var alcance: float = k(x, [[0.0, 0.0], [.24, 1.0]])
	var suelta: float = k(x, [[.78, 0.0], [1.0, 1.0]])
	_palma("R", Vector3(.28, .9, -.1).lerp(cin + Vector3(.16, -.10, .05), alcance).lerp(Vector3(.16, 1.14, -.33), suelta), Vector3(-.1, 1, .2).lerp(Vector3(.1, 0, 1), suelta), .3)
	_palma("L", Vector3(-.28, .9, -.1).lerp(cin + Vector3(-.18, -.10, .06), alcance).lerp(Vector3(-.28, .85, -.05), suelta), Vector3(.1, 1, .2), .3)
	_son("bolsa", dur * .34, -12.0)
	_son("paso", dur * .8, -10.0, .7)


## Abrir el maletero, dejar caer el cuerpo dentro y cerrar. [param r]: la película al revés, para sacarlo.
func _maletero(r := false) -> void:
	var x := 1.0 - s / dur if r else s / dur
	var c := coche
	coche.abrir_maletero(k(x, [[.04, 0.0], [.26, 1.0], [.78, 1.0], [.93, 0.0]]))
	var inv := figura.global_transform.affine_inverse() * c.global_transform
	var hueco := inv * Transform3D(Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)), Vector3(-.93, .60, 1.62))
	var w: float = k(x, [[.28, 0.0], [.68, 1.0]])
	var tr := _entre(AL_HOMBRO, hueco, w, .18)
	if x > .93:
		cuerpo.visible = false
	else:
		_cuerpo_en(tr, k(x, [[.4, 1.0], [.7, 2.0]]))
	inclina = k(x, [[0.0, .05], [.2, .25], [.35, 0.0], [.66, .8], [.76, .3], [.92, .45], [1.0, .05]])
	nuca = k(x, [[0.0, 0.0], [.6, .3], [1.0, .1]])
	cad = Vector3(0, k(x, [[.3, 0.0], [.66, -.13], [.8, 0.0]]), k(x, [[.3, 0.0], [.66, -.06], [.8, 0.0]]))
	var tapa: Vector3 = inv * coche.borde_maletero()
	var cin := tr * Vector3(0, .93, 0)
	var con_l: float = k(x, [[.0, .0], [.06, 1.0], [.25, 1.0], [.38, .0], [.72, 0.0], [.79, 1.0], [.95, 1.0], [1.0, 0.0]])
	_palma("L", (cin + Vector3(-.1, .1, .15) if x > .3 and x < .74 else Vector3(-.28, .9, -.1)).lerp(tapa + Vector3(-.16, -.02, .03), con_l), Vector3(0, 1, -.3) if x < .5 else Vector3(0, -1, -.2), .2)
	var con_r: float = k(x, [[.68, 0.0], [.79, 1.0], [.95, 1.0], [1.0, .0]])
	_palma("R", Vector3(.16, 1.14, -.33).lerp(cin + Vector3(.12, .1, .15), k(x, [[.26, 0.0], [.4, 1.0]])).lerp(tapa + Vector3(.16, .0, .03), con_r), Vector3(.1, 0, 1) if x < .34 else Vector3(0, -1, -.2), .25)
	_son("maletero", dur * (.07 if r else .92), -4.0)
	_son("ganzua", dur * (.93 if r else .05), -12.0, .8)
	_son("bolsa", dur * .6, -8.0, .8)


func _sacar() -> void:
	_maletero(true)


# --- Enterrar ---
const FOSA := Vector3(0, 0, -1.28)
const MONTON := Vector3(-1.02, 0, -1.0)

## Un palazo de [param d] segundos que empieza en [param t0]: clava, hace palanca, levanta y lanza.
func _palazo(t0: float, d: float, clava: Vector3, lanza: Vector3, que := "tierra") -> void:
	var x := (s - t0) / d
	var lado := signf(lanza.x - clava.x)
	var mango: Vector3 = k(x, [[0.0, Vector3(.16, 1.16, -.16)], [.22, clava + Vector3(.10, 1.02, .42)], [.36, clava + Vector3(.10, .86, .50)], [.52, clava + Vector3(.14, .62, .80)],
			[.70, clava + Vector3(.20, .92, .86)], [.86, Vector3(.10 + lado * .10, 1.02, -.10)], [1.0, Vector3(.16, 1.16, -.16)]])
	var punta: Vector3 = k(x, [[0.0, clava + Vector3(0, .42, .05)], [.22, clava + Vector3(0, .02, 0)], [.36, clava + Vector3(0, -.16, 0)], [.52, clava + Vector3(0, -.02, -.10)],
			[.70, clava + Vector3(0, .55, -.05)], [.86, lanza + Vector3(-lado * .15, .62, 0)], [1.0, clava + Vector3(0, .42, .05)]])
	var cara: Vector3 = k(x, [[.5, Vector3(0, 1, .4)], [.72, Vector3(0, 1, .2)], [.87, Vector3(lado * .9, .25, 0)], [1.0, Vector3(0, 1, .4)]])
	var tr := _util("pala", mango, punta, cara)
	_agarra("R", mango, tr.basis.x * (1.0 if tr.basis.x.x < 0.0 else -1.0))
	_agarra("L", tr * Vector3(0, .56, 0), tr.basis.y)
	manos["L"].append(tr * Vector3(0, .24, 0))
	inclina = k(x, [[0.0, .42], [.22, .60], [.36, .78], [.52, .88], [.70, .62], [.86, .42], [1.0, .42]])
	giro = k(x, [[.0, -.25], [.36, -.25 - signf(clava.x) * minf(absf(clava.x), .4)], [.6, -.2], [.86, -lado * .62], [1.0, -.25]])
	nuca = .25
	cad = Vector3(k(x, [[.4, 0.0], [.86, lado * .05], [1.0, 0.0]]), k(x, [[0.0, -.05], [.36, -.15], [.52, -.22], [.75, -.08], [1.0, -.05]]), k(x, [[0.0, .0], [.36, -.06], [.52, .07], [1.0, .0]]))
	pies = [Vector3(-.16, .102, -.16), Vector3(.17, .102, .20)]
	var carga: Node3D = _pieza("palada_" + que, func() -> Node3D: return _monton_malla(que, 3), util["pala"])
	carga.visible = x > .5 and x < .87
	carga.position = Vector3(0, .98, .03)
	carga.scale = Vector3(.10, .12, .07)
	carga.rotation.x = PI / 2
	_son("pala", t0 + d * .24, -7.0)
	_son("tierra", t0 + d * .86, -7.0)
	if _en(t0 + d * .86):
		_particulas(lanza + Vector3(-lado * .2, .6, 0), Vector3(lado * 1.1, .5, 0), que, 20)


static func _monton_malla(que: String, semilla := 1) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = semilla
	var filas := 6
	var n := 20
	var p: Array[Vector3] = []
	for i in filas + 1:
		var f := float(i) / filas
		for j in n:
			var a := j * TAU / n
			var rr := f * (1.0 + r.randf_range(-.10, .10) * f)
			p.append(Vector3(cos(a) * rr, pow(maxf(0.0, 1.0 - f * f), .8) * (1.0 + r.randf_range(-.14, .14)) - (.04 if i == filas else 0.0), sin(a) * rr))
	for i in filas:
		for j in n:
			var a := i * n + j
			var b := i * n + (j + 1) % n
			for q: int in [a, a + n, b, b, a + n, b + n]:
				st.set_smooth_group(0)
				st.add_vertex(p[q])
	st.index()
	st.generate_normals()
	st.set_material(_masa(que))
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	return m


static var _masas := {}


static func _masa(que: String) -> Material:
	if not _masas.has(que):
		_masas[que] = _hacer_masa(que)
	return _masas[que]


static func _hacer_masa(que: String) -> Material:
	return Recursos.suelo("tierra", Color(.115, .095, .07), {"charcos": 0.0, "brillo_mojado": .35}) if que == "tierra" else Recursos.suelo("hormigon", Color(.30, .30, .29), {"charcos": 0.0, "brillo_mojado": .6})


## Cuenco con labio: el interior de la fosa y la tierra removida del borde.
static func _cuenco() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var perfil := [[1.30, -.02], [1.16, .05], [1.02, .03], [.97, -.12], [.93, -.5], [.86, -.92], [.5, -1.0], [0.0, -1.02]]
	var n := 36
	var r := RandomNumberGenerator.new()
	r.seed = 7
	var p: Array[Vector3] = []
	for i in perfil.size():
		for j in n:
			var a := j * TAU / n
			var d := Vector2(cos(a), sin(a))
			var rr: float = perfil[i][0] / pow(pow(absf(d.x), 4.0) + pow(absf(d.y), 4.0), .25)
			rr *= 1.0 + r.randf_range(-.035, .035) * (1.0 if i != 2 and i != 3 else .3)
			p.append(Vector3(d.x * rr, perfil[i][1] + r.randf_range(-.02, .02), d.y * rr))
	for i in perfil.size() - 1:
		for j in n:
			var a := i * n + j
			var b := i * n + (j + 1) % n
			for q: int in [a, b, a + n, b, b + n, a + n]:
				st.add_vertex(p[q])
	st.index()
	st.generate_normals()
	st.set_material(_masa("tierra"))
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	return m


func _enterrar() -> void:
	_sepultura(false)


func _hormigon() -> void:
	_sepultura(true)


## Dejar el cuerpo, cavar, hacerlo rodar dentro, taparlo y aplanar. En la obra, la fosa ya es un encofrado y se tapa con hormigón.
func _sepultura(obra: bool) -> void:
	var que := "cemento" if obra else "tierra"
	var t_cava := 1.7
	var cavadas := 0 if obra else 4
	var dc := 1.55
	var t_rueda := t_cava + cavadas * dc
	var t_tapa := t_rueda + (1.2 if obra else 2.1)
	var tapadas := 4 if obra else 3
	var dt := 1.45
	var t_fin := t_tapa + tapadas * dt
	var lado := Vector3(.86, .17, -1.05)
	var fondo := FOSA + Vector3(0, .16 if obra else -.42, .05)
	# el cuerpo: del hombro al suelo, y del suelo a la fosa
	var echado := tendido(lado, 0.0)
	if s < t_cava:
		var w: float = k(s, [[.1, 0.0], [1.25, 1.0]])
		_cuerpo_en(_entre(AL_HOMBRO, echado, w, .10), k(s, [[.35, 1.0], [1.2, 0.0]]))
		_rodilla(k(s, [[0.0, 0.0], [.9, .85], [1.2, .85], [1.7, 0.0]]))
		inclina = k(s, [[0.0, .05], [1.0, 1.0], [1.25, .95], [1.7, .4]])
		giro = k(s, [[0.0, 0.0], [1.0, -.7], [1.3, -.6], [1.7, 0.0]])
		var c: Vector3 = _entre(AL_HOMBRO, echado, w, .10) * Vector3(0, .95, 0)
		_palma("R", Vector3(.16, 1.14, -.33).lerp(c + Vector3(-.05, -.02, .25), minf(w * 2.0, 1.0)).lerp(Vector3(.2, 1.0, -.2), k(s, [[1.25, 0.0], [1.6, 1.0]])), Vector3(.2, .6, .6), .3)
		_palma("L", Vector3(-.25, .95, -.1).lerp(c + Vector3(-.22, .05, .05), minf(w * 1.6, 1.0)).lerp(Vector3(-.1, .9, -.25), k(s, [[1.25, 0.0], [1.6, 1.0]])), Vector3(.5, .6, 0), .3)
		_son("bolsa", 1.1, -8.0, .7)
	elif s >= t_rueda:
		var w: float = k(s, [[t_rueda + .5, 0.0], [t_rueda + (1.1 if obra else 1.5), 1.0]])
		fijo = w > 0.0 and w < 1.0      # rodando no se queda a medias
		var en := tendido(fondo, 0.0)
		var tr := _entre(echado, en, w, .06 if not obra else .28)
		tr = tr.translated(Vector3.ZERO) * Transform3D(Basis(Vector3.UP, w * TAU), Vector3.ZERO)   # rueda sobre su eje largo
		_cuerpo_en(tr, 0.0)
	else:
		_cuerpo_en(echado, 0.0)
	# la fosa
	var hondo: float = 0.0
	for i in cavadas:
		hondo += k(s, [[t_cava + (i + .36) * dc, 0.0], [t_cava + (i + .7) * dc, 1.0 / cavadas]])
	var lleno := 0.0
	for i in tapadas:
		lleno += k(s, [[t_tapa + (i + .86) * dt, 0.0], [t_tapa + (i + 1.05) * dt, 1.0 / tapadas]])
	if obra:
		_pieza("monton", func() -> Node3D: return _monton_malla("cemento", 5)).position = MONTON
		piezas["monton"].scale = Vector3(.58, .36 * (1.0 - lleno * .75), .52)
		var relleno := _pieza("relleno", func() -> Node3D: return _monton_malla("cemento", 9))
		relleno.visible = lleno > 0.0
		relleno.position = FOSA + Vector3(0, lerpf(-.02, .36, lleno), 0)
		relleno.scale = Vector3(.47, lerpf(.18, .05, lleno), 1.08)
	else:
		var hueco := _pieza("hueco", _cuenco)
		hueco.visible = hondo > 0.0
		var sx := .46 * lerpf(.45, 1.0, minf(hondo * 1.6, 1.0))
		var sz := 1.0 * lerpf(.35, 1.0, minf(hondo * 1.3, 1.0))
		hueco.position = FOSA + Vector3(0, .005, lerpf(.35, 0.0, minf(hondo * 1.3, 1.0)))
		hueco.scale = Vector3(sx, maxf(.02, hondo * .62), sz)
		if hondo > 0.0:
			nivel.abrir_fosa(hueco.global_position, mundo.global_rotation.y, Vector2(sx, sz))
		_pieza("monton", func() -> Node3D: return _monton_malla("tierra", 5)).position = MONTON
		piezas["monton"].visible = hondo > .05
		piezas["monton"].scale = Vector3(.62, .46, .70) * lerpf(.25, 1.0, hondo) * Vector3(1, 1.0 - lleno * .88, 1) * lerpf(1.0, .72, lleno)
		var relleno := _pieza("relleno", func() -> Node3D: return _monton_malla("tierra", 9))
		relleno.visible = lleno > 0.0
		relleno.position = FOSA + Vector3(0, lerpf(-.5, -.02, lleno), 0)
		relleno.scale = Vector3(.56, lerpf(.35, .13, lleno) * k(s, [[t_fin, 1.0], [dur, .65]]), 1.18)
	# quien cava
	if s >= t_cava and s < t_rueda:
		var i := mini(int((s - t_cava) / dc), cavadas - 1)
		_palazo(t_cava + i * dc, dc, Vector3([.10, -.12, .06, 0.0][i], -.06 - hondo * .30, [-.80, -.92, -.84, -.96][i]), MONTON + Vector3(.1, .12, [.1, -.15, .2, -.05][i]), que)
	elif s >= t_rueda and s < t_tapa:
		var x := s - t_rueda
		var e := t_tapa - t_rueda
		# deja la pala clavada en el montón y empuja el cuerpo con las dos manos
		_util("pala", MONTON + Vector3(.12, 1.22, .18), MONTON + Vector3(0, .1, .05), Vector3(1, 0, 0))
		_rodilla(k(x, [[0.0, 0.0], [.45, .9], [e - .5, .9], [e, 0.0]]))
		cad += Vector3(k(x, [[.1, 0.0], [.5, .16], [e - .5, .1], [e, 0.0]]), 0, 0)
		inclina = k(x, [[0.0, .4], [.5, 1.0], [e - .6, 1.15], [e, .4]])
		giro = k(x, [[0.0, .2], [.5, -.75], [e - .6, -.1], [e, .3]])
		nuca = .2
		var w: float = k(x, [[.5, 0.0], [e - .7, 1.0]])
		var toca := Vector3(.66, .26, -.62).lerp(Vector3(.22, .10 if not obra else .42, -.72), w)
		var vuelve: float = k(x, [[e - .55, 0.0], [e, 1.0]])
		var coge: float = k(x, [[0.0, 0.0], [.4, 1.0]])
		_palma("R", Vector3(.2, 1.0, -.2).lerp(toca + Vector3(.14, .03, -.05), coge).lerp(Vector3(.16, 1.1, -.2), vuelve), Vector3(-.8, -.4, -.3), .2)
		_palma("L", Vector3(-.2, 1.0, -.2).lerp(toca + Vector3(-.04, 0, .12), coge).lerp(Vector3(-.3, 1.0, -.35), vuelve), Vector3(-.5, -.5, -.5), .2)
		_son("bolsa", t_rueda + .6, -6.0, .8)
		_son("golpe", t_rueda + e - .65, -14.0, .6)
	elif s >= t_tapa and s < t_fin:
		var i := mini(int((s - t_tapa) / dt), tapadas - 1)
		_palazo(t_tapa + i * dt, dt, MONTON + Vector3(.42, .06, [.18, .05, .25, .1][i]), FOSA + Vector3(-.05, .02, [.45, -.1, .2, .0][i]), que)
	elif s >= t_fin:
		# dos golpes de plano para asentar
		var x := (s - t_fin) / (dur - t_fin)
		var b := absf(sin(x * PI * 2.0))
		var mango := Vector3(.20, .92 + .14 * b, -.18)
		var tr := _util("pala", mango, Vector3(0, .14 + .32 * b, -1.12), Vector3(0, 1, 0))
		_agarra("R", mango, tr.basis.x * (1.0 if tr.basis.x.x < 0.0 else -1.0))
		_agarra("L", tr * Vector3(0, .56, 0), tr.basis.y)
		manos["L"].append(tr * Vector3(0, .24, 0))
		giro = -.25
		inclina = .62 - .12 * b
		nuca = .2
		cad = Vector3(0, -.10, 0)
		for q: float in [.5, .97]:
			_son("pala", t_fin + (dur - t_fin) * q, -9.0, .7)


# --- Hundir en el puerto ---
## Arrodillado en el borde del muelle: tres vueltas de cuerda, un bloque de lastre y al agua.
func _lastre() -> void:
	var borde := Vector3(0, .17, -.72)
	var echado := tendido(borde, PI / 2)
	var t_cae := dur - 2.1
	var bloque := _pieza("bloque", func() -> Node3D:
		var m := Recursos.modelo("cemento")
		m.scale = Vector3(.8, .9, .8)
		return m)
	var w_cae: float = k(s, [[t_cae, 0.0], [t_cae + .9, 1.0]])
	bloque.position = Vector3(.46, .0, -.62).lerp(Vector3(.42, -.9, -1.5), w_cae) + Vector3(0, .25 * sin(minf(w_cae, 1.0) * PI), 0)
	bloque.rotation = Vector3(-w_cae * 1.6, .3, 0)
	fijo = s > t_cae - .3
	var vueltas: float = clampf((s - 1.6) / (t_cae - 2.0), 0.0, 1.0) * 3.0
	for i in 3:
		var c := _pieza("cuerda%d" % i, func() -> Node3D:
			var m := MeshInstance3D.new()
			var t := TorusMesh.new()
			t.inner_radius = .155
			t.outer_radius = .185
			t.rings = 20
			t.ring_segments = 6
			t.material = Recursos.color(Color(.34, .27, .17), .95)
			m.mesh = t
			return m)
		c.visible = vueltas > i + .15 and w_cae < .8
		c.position = Vector3([-.28, 0.02, .34][i], .165, -.72).lerp(Vector3([-.28, 0.02, .34][i], -.6, -1.55), w_cae) + Vector3(0, .2 * sin(w_cae * PI), 0)
		c.rotation.z = PI / 2
		c.scale = Vector3(1, 1, 1.25)
	if s < 1.5:
		var w: float = k(s, [[.1, 0.0], [1.15, 1.0]])
		var tr := _entre(AL_HOMBRO, echado, w, .15)
		_cuerpo_en(tr, k(s, [[.3, 1.0], [1.1, 0.0]]))
		_rodilla(k(s, [[.2, 0.0], [1.0, 1.0]]))
		inclina = k(s, [[0.0, .05], [1.0, .7], [1.5, .55]])
		var c := tr * Vector3(0, .95, 0)
		_palma("R", Vector3(.16, 1.14, -.33).lerp(c + Vector3(.2, .05, .16), minf(w * 2.0, 1.0)), Vector3(0, .5, -.8), .3)
		_palma("L", Vector3(-.25, .95, -.1).lerp(c + Vector3(-.2, .05, .16), minf(w * 1.6, 1.0)), Vector3(0, .5, -.8), .3)
	elif s < t_cae - .3:
		_cuerpo_en(echado, 0.0)
		_rodilla()
		inclina = .62 + .05 * sin(s * 4.0)
		nuca = .25
		# las manos dan vueltas alrededor del tronco, una por delante de la otra
		var i := mini(int(vueltas), 2)
		var cx: float = [-.28, 0.02, .34][i]
		var a := vueltas * TAU
		var tira := maxf(0.0, sin(a)) * .06
		_agarra("R", Vector3(cx + .07, .30 + .10 * cos(a), -.66 + .17 * sin(a)), Vector3(-1, .2, 0))
		_agarra("L", Vector3(cx - .09, .30 - .06 * cos(a), -.60 - .10 * sin(a) + tira), Vector3(1, .3, 0))
		for q in 3:
			_son("bolsa", 1.7 + q * (t_cae - 2.0) / 3.0, -12.0, 1.3)
	else:
		var tr := _entre(echado, tendido(Vector3(0, -.9, -1.6), PI / 2), w_cae, .22)
		tr = tr * Transform3D(Basis(Vector3.UP, w_cae * PI), Vector3.ZERO)
		if w_cae < .98:
			_cuerpo_en(tr, 0.0)
		elif cuerpo:
			cuerpo.visible = false
		_rodilla(k(s, [[t_cae + .9, 1.0], [dur, 0.0]]))
		inclina = k(s, [[t_cae - .3, .55], [t_cae + .35, 1.0], [dur, .1]])
		nuca = k(s, [[t_cae, .2], [dur, .35]])
		var emp: float = k(s, [[t_cae - .2, 0.0], [t_cae + .4, 1.0], [dur - .5, 0.0]])
		_palma("R", Vector3(.24, .34, -.40).lerp(Vector3(.22, .32, -.86), emp), Vector3(0, -.15, -1), .1)
		_palma("L", Vector3(-.24, .34, -.40).lerp(Vector3(-.22, .32, -.86), emp), Vector3(0, -.15, -1), .1)
		_son("chapuzon", t_cae + .62, -2.0)
		if _en(t_cae + .68):
			_particulas(Vector3(0, .05, -1.5), Vector3(0, 3, -.3), "agua", 46)
			bloque.visible = false
	_son("bolsa", 1.0, -9.0, .7)


# --- Forzar, cortar, desmontar ---
## Palanca metida en la rendija: empujones con todo el cuerpo.
func _palanca() -> void:
	var n := maxi(2, int(dur / 1.25))
	var d := dur / n
	var x := fposmod(s, d) / d
	var tira: float = k(x, [[0.0, 0.0], [.28, .15], [.62, 1.0], [.8, .9], [1.0, 0.0]])
	var tiembla := sin(s * 47.0) * .006 * tira
	var fijo := Vector3(-.05, 1.08, -.66)
	var dir := Vector3(.10, .18, 1.0).lerp(Vector3(.95, .10, .62), tira).normalized()
	var mango := fijo + dir * .466 + Vector3(tiembla, tiembla, 0)
	var tr := _util("palanca", mango, fijo, Vector3(0, 0, 1))
	_agarra("R", mango, -tr.basis.y, Vector3(.9, -.4, .5))
	_agarra("L", tr * Vector3(0, .15, 0), -tr.basis.y, Vector3(-.5, -1, .1))
	giro = lerpf(.15, -.55, tira)
	inclina = lerpf(.28, .10, tira)
	cad = Vector3(lerpf(0.0, .10, tira), lerpf(-.06, -.12, tira), lerpf(-.02, .08, tira))
	pies = [Vector3(-.17, .102, -.24), Vector3(.20, .102, .26)]
	nuca = .15
	for i in n:
		_son("palanca", d * (i + .3), -6.0)
		if _en(d * (i + .62)):
			_particulas(fijo, Vector3(.3, .4, 1), "chispas", 8)


## Destornillador en una cerradura, con la oreja pegada.
func _ganzua() -> void:
	var fijo := Vector3(.04, 1.02, -.52)
	var vuelta := sin(s * 5.5) * .7 + sin(s * 2.1) * .4
	var hinca := .012 * sin(s * 11.0)
	var mango := fijo + Vector3(.05, -.02, .165 + hinca)
	var tr := _util("destornillador", mango, fijo + Vector3(0, 0, hinca), Vector3(sin(vuelta), cos(vuelta), 0))
	_agarra("R", mango + Vector3(0, 0, .01), -tr.basis.y.rotated(Vector3.RIGHT, .5))
	_palma("L", fijo + Vector3(-.13, .05, .03), Vector3(.25, 0, -1), .2)
	cad = Vector3(0, -.16, 0)
	inclina = .35
	giro = .18
	nuca = .2
	pies = [Vector3(-.15, .102, -.14), Vector3(.17, .102, .16)]
	for i in int(dur / .9):
		_son("ganzua", .2 + i * .9, -8.0)


## Cuadro eléctrico: la izquierda separa el cable y la derecha lo corta con los alicates.
func _cables() -> void:
	var n := maxi(2, int(dur / 1.1))
	var d := dur / n
	var i := mini(int(s / d), n - 1)
	var x := fposmod(s, d) / d
	var fijo := Vector3([-.05, .05, 0.0, .07][i % 4], [1.42, 1.32, 1.22, 1.36][i % 4], -.56)
	var cierra: float = k(x, [[0.0, 0.0], [.5, 0.0], [.62, 1.0], [.8, 1.0], [1.0, 0.0]])
	var lejos: float = k(x, [[0.0, .10], [.4, 0.0], [.7, 0.0], [1.0, .10]])
	var mango := fijo + Vector3(.05, -.04, .11 + lejos)
	var tr := _util("alicates", mango, fijo + Vector3(0, 0, lejos), Vector3(.2, 1, 0))
	_abrir_tijera("alicates", .075, lerpf(.24, .03, cierra))
	_agarra("R", mango, tr.basis.y)
	_agarra("L", fijo + Vector3(-.10, .05, .06 + .03 * cierra), Vector3(.3, .2, -1))
	inclina = .12
	nuca = .05
	cad = Vector3(0, -.03, 0)
	_destello(fijo + Vector3(0, 0, .12), Color(.6, .75, 1), 7.0 * maxf(0.0, 1.0 - absf(x - .66) * 14.0))
	_son("cizalla", d * (i + .6), -8.0, 1.3)
	if _en(d * (i + .64)):
		Sonido.tocar("cortocircuito", -14.0, 1.4)
		_particulas(fijo, Vector3(0, .2, 1), "chispas", 16)


func _abrir_tijera(nombre: String, eje: float, a: float) -> void:
	for l: String in ["A", "B"]:
		var p: Node3D = util[nombre].find_child(l, true, false)
		if p:
			var b := Basis(Vector3.BACK, -a if l == "A" else a)
			p.transform = Transform3D(b, Vector3(0, eje, 0) - b * Vector3(0, eje, 0))


## Cizallas grandes: abrir, morder el alambre, cerrar con fuerza y bajar al siguiente.
func _cizallas() -> void:
	var n := maxi(3, int(dur / 1.15))
	var d := dur / n
	var i := mini(int(s / d), n - 1)
	var x := fposmod(s, d) / d
	var alto := lerpf(1.45, .45, (i + k(x, [[.75, 0.0], [1.0, 1.0]])) / float(n))
	var w := clampf((1.15 - alto) / .6, 0.0, 1.0)
	_rodilla(w)
	var cierra: float = k(x, [[0.0, .25], [.3, 0.0], [.5, 0.0], [.66, 1.0], [.8, 1.0], [1.0, .25]])
	var lejos: float = k(x, [[0.0, .10], [.32, .10], [.48, 0.0], [.72, 0.0], [1.0, .10]])
	var fijo := Vector3(0, alto, -.93 + lejos)
	var mango := Vector3(0, lerpf(alto - .12, alto + .06, w), -.25 + lejos * .7)
	var tr := _util("cizallas", mango, fijo, Vector3(0, 1, .2))
	var a := lerpf(.30, .02, cierra) + sin(s * 41.0) * .008 * float(x > .5 and x < .66)
	_abrir_tijera("cizallas", .58, a)
	var r := .58
	_agarra("R", tr * Vector3(.065 * cos(a) + r * sin(a), r - r * cos(a) + .02, 0), tr.basis.y, Vector3(1, -.3, .3))
	_agarra("L", tr * Vector3(-.065 * cos(a) - r * sin(a), r - r * cos(a) + .02, 0), tr.basis.y, Vector3(-1, -.3, .3))
	inclina = lerpf(.16, .34, w) + .06 * cierra
	nuca = .12
	_son("cizalla", d * (i + .64), -3.0)
	if _en(d * (i + .66)):
		_particulas(fijo, Vector3(0, .1, 1), "chispas", 10)


## Con la llave inglesa debajo del coche.
func _llave() -> void:
	_rodilla()
	cad += Vector3(0, -.06, 0)
	inclina = .85
	nuca = -.1
	giro = .15
	var v := sin(s * 4.2)
	var fijo := Vector3(-.02, .42, -.92)
	var mango := fijo + Vector3(.18 + .10 * v, -.06 - .10 * v, .23)
	var tr := _util("llave", mango, fijo, Vector3(0, 1, .3))
	_agarra("R", mango, tr.basis.y)
	_palma("L", Vector3(-.30, .62, -.72), Vector3(0, -.3, -1), .2)
	var mancha := _pieza("mancha", func() -> Node3D: return _charco(Color(.012, .011, .01)))
	mancha.position = Vector3(0, .012, -1.0)
	mancha.scale = Vector3.ONE * maxf(.02, k(s, [[dur * .5, 0.0], [dur, .55]]))
	for i in int(dur / 1.5):
		_son("ganzua", .4 + i * 1.5, -8.0, .7)
	_son("palanca", dur * .5, -10.0, 1.4)


static func _charco(c: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var t := PlaneMesh.new()
	t.size = Vector2(2.4, 2.4)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = c
	mat.albedo_texture = Recursos.mancha()
	mat.roughness = .35
	t.material = mat
	m.mesh = t
	return m


# --- Borrar pistas ---
## Arranca la hoja de la carpeta, le prende fuego y suelta las cenizas.
func _quemar() -> void:
	var x := s / dur
	_guardar("portapapeles")
	var hoja := _pieza("hoja", func() -> Node3D:
		var m := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(.20, .28)
		if _hoja == null:
			_hoja = Shader.new()
			_hoja.code = "shader_type spatial; render_mode cull_disabled; uniform float q = 0.0; uniform sampler2D ruido : filter_linear_mipmap, repeat_enable; void fragment(){ float n = texture(ruido, UV * 0.9).r * 0.35 + (1.0 - UV.y) * 0.75 + abs(UV.x - 0.5) * 0.12; float d = n - q * 1.25; if (d < 0.0) discard; float l = step(0.5, fract(UV.y * 17.0)) * step(0.12, UV.x) * step(UV.x, 0.55 + 0.35 * fract(sin(floor(UV.y * 17.0) * 12.9) * 43.7)) * step(0.1, UV.y) * step(UV.y, 0.9); vec3 c = mix(vec3(0.82, 0.80, 0.74), vec3(0.12), l * 0.75); float b = 1.0 - smoothstep(0.0, 0.14, d); ALBEDO = mix(c, vec3(0.02, 0.012, 0.008), b * step(0.001, q)); EMISSION = vec3(1.0, 0.36, 0.05) * (1.0 - smoothstep(0.0, 0.03, d)) * 7.0 * step(0.001, q); ROUGHNESS = 0.9; }"
		var mat := ShaderMaterial.new()
		mat.shader = _hoja
		mat.set_shader_parameter("ruido", load("res://texturas/ruido.png"))
		q.material = mat
		m.mesh = q
		return m, self)
	var arde: float = k(x, [[.52, 0.0], [.93, 1.0]])
	(hoja as MeshInstance3D).mesh.material.set_shader_parameter("q", arde)
	# lee la carpeta, arranca la hoja, deja caer la carpeta
	var carpeta := Vector3(-.10, 1.12, -.36)
	var fuera: float = k(x, [[.20, 0.0], [.34, 1.0]])
	var pos_hoja := carpeta.lerp(Vector3(.0, 1.28, -.42), fuera)
	hoja.visible = arde < .99
	hoja.position = pos_hoja + Vector3(0, .012, 0) * (1.0 - fuera)
	hoja.rotation = Vector3(lerpf(-1.05, -.15, fuera) + sin(s * 7.0) * .03, .25 * fuera, 0)
	if x < .36:
		var cae: float = k(x, [[.30, 0.0], [.36, 1.0]])
		_util("portapapeles", carpeta + Vector3(-.1 * cae, -.9 * cae * cae, 0), carpeta + Vector3(0, .5, .87) + Vector3(-.1 * cae, -.9 * cae * cae, 0), Vector3(0, .87, -.5) * -1.0)
	_agarra("L", (carpeta + Vector3(-.11, -.03, .03)).lerp(pos_hoja + Vector3(-.07, .14, .0), k(x, [[.28, 0.0], [.36, 1.0]])), Vector3(.25, .4, -1))
	if x < .40:
		_agarra("R", Vector3(.25, 1.0, -.15).lerp(pos_hoja + Vector3(.08, .11, .02), k(x, [[.06, 0.0], [.17, 1.0]])).lerp(Vector3(.24, .92, -.05), k(x, [[.33, 0.0], [.40, 1.0]])), Vector3(-.3, .3, -1))
	else:
		var m: Vector3 = k(x, [[.40, Vector3(.24, .92, -.05)], [.47, pos_hoja + Vector3(.03, -.24, .03)], [.58, pos_hoja + Vector3(.03, -.24, .03)], [.68, Vector3(.24, .98, -.14)]])
		_util("mechero", m + Vector3(0, .02, 0), m + Vector3(0, 1, 0), Vector3(0, 0, 1)).basis
		util["mechero"].scale = Vector3.ONE * 1.25
		_agarra("R", m, Vector3(-.2, 1, 0))
		var llama := _pieza("llama", func() -> Node3D:
			var f := MeshInstance3D.new()
			var e := SphereMesh.new()
			e.radius = .009
			e.height = .05
			e.material = Recursos.brillo(Color(1, .55, .15), 8.0)
			f.mesh = e
			return f, self)
		llama.visible = x > .46 and x < .64
		llama.position = m + Vector3(0, .09, 0)
		llama.scale = Vector3(1, 1.0 + .25 * sin(s * 31.0), 1)
	var luz := 0.0 if x < .46 or x > .96 else (.5 if x < .54 else 2.6 * (1.0 - absf(arde - .5))) * (1.0 + .25 * sin(s * 23.0) + .15 * sin(s * 37.0))
	_destello(pos_hoja + Vector3(0, -.05, .1), Color(1, .5, .16), luz)
	inclina = .06
	nuca = .38
	_son("mechero", dur * .42, -4.0)
	_son("bolsa", dur * .20, -14.0, 1.8)
	if _en(dur * .62) or _en(dur * .78) or _en(dur * .92):
		_particulas(pos_hoja, Vector3(0, .5, 0), "ceniza", 16)


## Lo que se ve en el suelo antes de limpiarlo.
static func restos() -> Node3D:
	var n := Node3D.new()
	var m := _charco(Color(.05, .035, .03))
	m.scale = Vector3(.3, 1, .22)
	m.position.y = .006
	n.add_child(m)
	for j in 3:
		var t := Recursos.caja_suelta([Vector3(.10, .015, .07), Vector3(.05, .02, .13), Vector3(.08, .012, .09)][j], [Color(.25, .24, .22), Color(.05, .05, .06), Color(.3, .05, .04)][j], .9)
		t.position = Vector3(-.12 + .13 * j, .02, .1 - .12 * (j % 2))
		t.rotation.y = j * 1.3
		n.add_child(t)
	return n


## De rodillas: guantes y trapos a la bolsa, y fregar hasta que no queda marca.
func _recoger() -> void:
	_hincar(k(s, [[0.0, 0.0], [.6, 1.0], [dur - .6, 1.0], [dur, 0.0]]))
	var bolsa := _pieza("saco", func() -> Node3D: return Recursos.modelo("basura"))
	bolsa.position = Vector3(-.42, .0, -.55)
	bolsa.scale = Vector3(.8, .55 + .3 * s / dur, .8)
	var restos := [Vector3(.16, .02, -.66), Vector3(.02, .02, -.74), Vector3(.28, .02, -.58)]
	var t0 := .6
	var dr := (dur * .55 - t0) / 3.0
	var i := int((s - t0) / dr)
	inclina = k(s, [[0.0, 0.0], [.6, 1.45], [dur - .7, 1.5], [dur, .1]])
	cad.y -= k(s, [[0.0, 0.0], [.6, .05], [dur - .6, .05], [dur, 0.0]])
	nuca = -.35
	for j in 3:
		var p := _pieza("resto%d" % j, func() -> Node3D:
			var m := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = [Vector3(.10, .015, .07), Vector3(.05, .02, .13), Vector3(.08, .012, .09)][j]
			b.material = Recursos.color([Color(.25, .24, .22), Color(.05, .05, .06), Color(.3, .05, .04)][j], .9)
			m.mesh = b
			return m)
		p.visible = s < t0 + (j + .9) * dr
		p.position = restos[j]
		p.rotation.y = j * 1.3
	var boca := Vector3(-.34, .46, -.52)
	if s > t0 and i < 3:
		var x := (s - t0) / dr - i
		var pos: Vector3 = k(x, [[0.0, boca], [.38, restos[i] + Vector3(0, .03, 0)], [.5, restos[i] + Vector3(0, .03, 0)], [.9, boca], [1.0, boca]])
		if x > .45:
			piezas["resto%d" % i].position = pos + Vector3(0, -.05, 0)
		_palma("R", pos, Vector3(-.2, -1, 0), .6 if x > .42 and x < .9 else .1)
		_agarra("L", boca + Vector3(-.10, .02, .05), Vector3(.5, .2, -1))
	else:
		var c := Vector3(.12 + .12 * sin(s * 6.5), .035, -.66 + .08 * cos(s * 6.5))
		var trapo := _pieza("trapo", func() -> Node3D:
			var m := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(.16, .018, .12)
			b.material = Recursos.color(Color(.55, .55, .52), 1.0)
			m.mesh = b
			return m, self)
		trapo.visible = s > t0
		trapo.position = c + Vector3(0, -.015, 0)
		_palma("R", c if s > t0 else Vector3(.25, .8, -.2), Vector3(0, -1, -.1), .05)
		_palma("L", Vector3(-.20, .05, -.58) if s > t0 else Vector3(-.25, .8, -.2), Vector3(0, -1, 0), .05)
	var marca := _pieza("marca", func() -> Node3D: return _charco(Color(.05, .035, .03)))
	marca.position = Vector3(.12, .006, -.66)
	marca.scale = Vector3(.26, 1, .2) * k(s, [[dur * .55, 1.0], [dur - .5, .02]])
	for j in 3:
		_son("bolsa", t0 + (j + .85) * dr, -7.0)
	for j in int(dur * .4 / .8):
		_son("bolsa", dur * .58 + j * .8, -13.0, 1.5)


## Abre el grabador con el destornillador y se guarda el disco.
func _grabadora() -> void:
	var x := s / dur
	var fijo := Vector3(.02, 1.30, -.56)
	inclina = .12
	nuca = .05
	cad = Vector3(0, -.03, 0)
	var disco := _pieza("disco", func() -> Node3D:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(.10, .026, .147)
		b.material = Recursos.color(Color(.35, .36, .38), .35)
		m.mesh = b
		return m, self)
	if x < .6:
		var i := mini(int(x / .15), 3)
		var q := fposmod(x, .15) / .15
		var t: Vector3 = fijo + [Vector3(-.09, .08, 0), Vector3(.09, .08, 0), Vector3(.09, -.08, 0), Vector3(-.09, -.08, 0)][i]
		var lejos: float = k(q, [[0.0, .06], [.25, 0.0], [.8, 0.0], [1.0, .06]])
		var v := q * 9.0
		var mango := t + Vector3(.02, -.01, .165 + lejos)
		_util("destornillador", mango, t + Vector3(0, 0, lejos), Vector3(sin(v), cos(v), 0))
		_agarra("R", mango, Vector3(0, .5, -1))
		_palma("L", fijo + Vector3(-.19, .0, .05), Vector3(1, 0, -.3), .3)
		disco.visible = false
		for j in 4:
			_son("ganzua", dur * (.03 + .15 * j), -9.0, 1.2)
	else:
		_guardar("destornillador")
		disco.visible = x < .95
		var p: Vector3 = k(x, [[.6, fijo + Vector3(0, 0, .02)], [.68, fijo + Vector3(0, 0, .02)], [.82, Vector3(.12, 1.22, -.30)], [.95, Vector3(.10, 1.12, -.10)]])
		disco.position = p
		disco.rotation = Vector3(0, .3 * (x - .6), 0)
		_agarra("R", p + Vector3(.055, 0, .05), Vector3(-.2, .6, -1))
		_palma("L", (fijo + Vector3(-.19, .0, .05)).lerp(Vector3(-.10, 1.20, -.16), k(x, [[.7, 0.0], [.85, 1.0]])), Vector3(1, 0, -.3), .3)
		_son("cizalla", dur * .68, -12.0, 1.5)


# --- Oficio de policía ---
func _escribir() -> void:
	var c := Vector3(-.12, 1.13, -.33)
	_util("portapapeles", c, c + Vector3(.15, .55, -.82), Vector3(0, .83, .55))
	_agarra("L", c + Vector3(-.11, -.05, .05), Vector3(.35, .35, -.9))
	var l := Vector3(.05 * sin(s * 13.0) + .02, .012 * cos(s * 9.0) - .02 * fposmod(s, 1.2), 0)
	var punta := c + Vector3(.02, .05, .0) + l
	var boli := _pieza("boli", func() -> Node3D:
		var m := MeshInstance3D.new()
		var b := CylinderMesh.new()
		b.top_radius = .005
		b.bottom_radius = .004
		b.height = .14
		b.material = Recursos.color(Color(.04, .07, .3), .3)
		m.mesh = b
		return m, self)
	boli.position = punta + Vector3(.03, .055, .03)
	boli.rotation = Vector3(.45, 0, -.5)
	_agarra("R", punta + Vector3(.035, .045, .035), Vector3(-.5, .8, -.3))
	nuca = .42
	inclina = .04


## De rodillas con la linterna. [param pie_]: de pie, barriendo un rincón.
func _examinar() -> void:
	_rodilla()
	inclina = .62
	nuca = .05
	var mira := Vector3(.16 * sin(s * 1.9), 0.0, -.80 + .08 * cos(s * 1.3))
	_linterna(Vector3(.27, .88, -.42), mira)
	var coge: float = k(s / dur, [[.45, 0.0], [.65, 1.0], [.72, 1.0], [.95, .0]])
	_palma("L", Vector3(-.24, .58, -.42).lerp(Vector3(-.02, .05, -.74), coge), Vector3(.1, -1, 0), .5 * coge)


func _registrar() -> void:
	inclina = .22
	nuca = .15
	giro = sin(s * 2.0) * .35
	_linterna(Vector3(.25 - giro * .2, 1.28, -.30), Vector3(-sin(s * 2.0) * 1.1, .2 + .2 * cos(s * 1.4), -2.0))
	_palma("L", Vector3(-.28, .98, -.2), Vector3(0, -1, 0), .2)


func _linterna(mano: Vector3, mira: Vector3) -> void:
	var tr := _util("linterna", mano, mira, Vector3.UP)
	_agarra("R", mano, tr.basis.y)
	var foco: SpotLight3D = _pieza("foco", func() -> SpotLight3D:
		var l := SpotLight3D.new()
		l.spot_range = 9.0
		l.spot_angle = 24.0
		l.light_energy = 7.0
		l.light_color = Color(1, .95, .84)
		return l, self)
	foco.transform = Transform3D(Basis.looking_at(tr.basis.y, Vector3.UP if absf(tr.basis.y.y) < .95 else Vector3.RIGHT), mano + tr.basis.y * .15)


func _cono() -> void:
	var x := s / dur
	_rodilla(k(x, [[0.0, 0.0], [.55, .75], [.75, .75], [1.0, 0.0]]))
	inclina = k(x, [[0.0, .05], [.55, .75], [.75, .7], [1.0, .05]])
	nuca = .2
	var c := _pieza("cono", func() -> Node3D: return Recursos.cono(), self)
	var p: Vector3 = k(x, [[0.0, Vector3(0, .95, -.35)], [.58, Vector3(0, .0, -.62)]])
	c.position = p
	if x > .66 and not piezas.has("puesto"):
		piezas["puesto"] = true
		c.reparent(mundo)
	var su: float = k(x, [[.68, 0.0], [.9, 1.0]])
	_palma("R", (Vector3(.10, .0, -.62 if x > .58 else p.z) + Vector3(0, p.y + .30, 0)).lerp(Vector3(.28, .9, -.08), su), Vector3(-1, 0, 0), .4)
	_palma("L", (Vector3(-.10, .0, -.62 if x > .58 else p.z) + Vector3(0, p.y + .30, 0)).lerp(Vector3(-.28, .9, -.08), su), Vector3(1, 0, 0), .4)
	_son("paso", dur * .6, -4.0, .7)


## Compresiones: las dos manos en el pecho, brazos rectos, a unos 110 por minuto.
func _reanimar() -> void:
	_hincar()
	var b := absf(sin(s * PI * 1.83))
	cad += Vector3(0, -.02 - .03 * b, -.06)
	inclina = .88 + .07 * b
	nuca = -.05
	var c := Vector3(0, .30 - .05 * b, -.62)
	_palma("R", c + Vector3(.01, .02, 0), Vector3(-.15, -1, 0), .1, Vector3(1, -.1, .2))
	_palma("L", c, Vector3(.15, -1, 0), .1, Vector3(-1, -.1, .2))


func _aporrear() -> void:
	var g := maxf(0.0, sin(s * 13.0)) if fposmod(s, 1.1) < .75 else 0.0
	_agarra("R", Vector3(.14, 1.48, -.40 - .13 * g), Vector3(0, 1, .1), Vector3(.8, -1, 0))
	_palma("L", Vector3(-.26, 1.0, -.15), Vector3(0, -1, 0), .2)
	inclina = .08
	pies = [Vector3(-.15, .102, -.16), Vector3(.16, .102, .12)]
	if int(s * 13.0 / TAU) != int(antes * 13.0 / TAU) and fposmod(s, 1.1) < .75:
		Sonido.tocar("golpe", -10.0, 1.4)


## Brazos en alto para que la gente se aparte.
func _avisar() -> void:
	var b := sin(s * 9.0)
	_palma("R", Vector3(.42 + .12 * b, 1.68, -.28), Vector3(0, .1, -1), 0.0, Vector3(1, -.4, 0))
	_palma("L", Vector3(-.42 + .12 * b, 1.62, -.30), Vector3(0, .1, -1), 0.0, Vector3(-1, -.4, 0))
	giro = b * .12


## Un dedo en los labios y la otra mano por delante: cuelga.
func _amenaza() -> void:
	_palma("R", Vector3(.10, 1.38 - .10 * absf(sin(s * 5.0)), -.55), Vector3(-.2, -1, -.2), .5)
	_palma("L", Vector3(-.16, 1.25, -.45), Vector3(.2, .1, -1), .0)
	inclina = .22
	pies = [Vector3(-.16, .102, -.24), Vector3(.17, .102, .14)]


## Auricular al oído.
func _llamar() -> void:
	var x := s / dur
	var p: Vector3 = k(x, [[0.0, Vector3(.28, .95, -.1)], [.2, Vector3(.10, 1.35, -.52)], [.3, Vector3(.10, 1.35, -.52)], [.48, Vector3(.13, 1.60, -.05)]])
	var aur := _pieza("auricular", func() -> Node3D: return Recursos.caja_suelta(Vector3(.045, .20, .05), Color(.03, .03, .035), .4), self)
	aur.visible = x > .25
	aur.position = p + Vector3(-.01, 0, 0)
	aur.rotation = Vector3(.25, 0, .12)
	_agarra("R", p + Vector3(.03, 0, 0), Vector3(0, 1, .1))
	nuca = .1
	_son("clic", dur * .25, -2.0, .8)


## Alcanzar algo, cogerlo y guardárselo.
func _coger() -> void:
	var x := s / dur
	var p: Vector3 = k(x, [[0.0, Vector3(.28, .95, -.1)], [.35, Vector3(.10, 1.0, -.66)], [.5, Vector3(.10, 1.0, -.66)], [.85, Vector3(.12, 1.10, -.12)], [1.0, Vector3(.28, .9, -.05)]])
	_agarra("R", p, Vector3(-.3, .5, -1))
	manos["R"][3] = 1.0 if x > .4 and x < .9 else .2
	var q: Vector3 = k(x, [[.1, Vector3(-.28, .95, -.1)], [.45, Vector3(-.12, .98, -.62)], [.62, Vector3(-.12, .98, -.62)], [.9, Vector3(-.10, 1.08, -.14)], [1.0, Vector3(-.28, .9, -.05)]])
	_agarra("L", q, Vector3(.3, .5, -1))
	manos["L"][3] = 1.0 if x > .55 and x < .92 else .2
	inclina = k(x, [[0.0, .05], [.4, .42], [.6, .42], [1.0, .05]])
	nuca = .15
	_son("bolsa", dur * .55, -8.0, 1.2)


func _tarjeta() -> void:
	var x := s / dur
	var t := _pieza("tarjeta", func() -> Node3D:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(.086, .054, .002)
		b.material = Recursos.color(Color(.75, .77, .8), .3)
		m.mesh = b
		return m, self)
	var p: Vector3 = k(x, [[0.0, Vector3(.28, .95, -.1)], [.4, Vector3(.06, 1.24, -.50)], [.55, Vector3(.06, 1.24, -.50)], [.85, Vector3(.06, 1.06, -.50)], [1.0, Vector3(.2, 1.0, -.2)]])
	t.position = p + Vector3(-.03, .05, -.04)
	_agarra("R", p, Vector3(-.3, .6, -.8))
	inclina = .08
	nuca = .1
	_son("clic", dur * .8, 0.0, 1.3)


# --- La granja ---
func _plantar() -> void:
	var x := s / dur
	_rodilla(k(x, [[0.0, 0.0], [.18, 1.0], [.86, 1.0], [1.0, 0.0]]))
	inclina = k(x, [[0.0, .05], [.18, 1.05], [.86, 1.05], [1.0, .05]])
	nuca = -.1
	var hoyo := Vector3(.02, .12, -.72)
	var c := fposmod(s * 1.3, 1.0)
	var cava := x < .55
	var mango: Vector3 = hoyo + (k(c, [[0.0, Vector3(.10, .30, .20)], [.4, Vector3(.06, .20, .10)], [.7, Vector3(.10, .22, .18)], [1.0, Vector3(.10, .30, .20)]]) if cava else Vector3(.24, .02, .22))
	_util("paletin", mango, hoyo + (k(c, [[0.0, Vector3(0, .08, 0)], [.4, Vector3(0, -.08, 0)], [.7, Vector3(-.08, .04, -.02)], [1.0, Vector3(0, .08, 0)]]) if cava else Vector3(.28, -.12, -.1)), Vector3(0, .5, -1))
	if cava:
		_agarra("R", mango, (mango - hoyo).normalized())
	else:
		_palma("R", hoyo + Vector3(.09, .03 + .04 * absf(sin(s * 9.0)), .03), Vector3(-.3, -1, 0), .1)
	var pat := _pieza("patata", func() -> Node3D: return Recursos.modelo("patata"), self)
	var q: Vector3 = k(x, [[.3, Vector3(-.28, .62, -.22)], [.5, hoyo + Vector3(-.03, .10, 0)], [.58, hoyo + Vector3(0, -.06, 0)]])
	pat.visible = x < .68
	pat.position = q
	pat.scale = Vector3.ONE * .4
	util["paletin"].visible = x > .10
	_palma("L", q + Vector3(-.02, .05, .02) if x < .56 else hoyo + Vector3(-.09, .03 + .04 * absf(cos(s * 9.0)), .03), Vector3(.2, -1, 0), .6 if x < .5 else .1)
	for i in 3:
		_son("tierra", dur * (.22 + .13 * i), -14.0, 1.4)


func _cosechar() -> void:
	var x := s / dur
	_rodilla(k(x, [[0.0, 0.0], [.25, 1.0], [.65, 1.0], [1.0, .1]]))
	inclina = k(x, [[0.0, .05], [.25, 1.0], [.5, .95], [.75, .25], [1.0, .1]])
	nuca = .15
	var p: Vector3 = k(x, [[0.0, Vector3(0, .8, -.3)], [.28, Vector3(0, .26, -.72)], [.5, Vector3(0, .30, -.70)], [.72, Vector3(0, .85, -.48)], [1.0, Vector3(0, .95, -.40)]])
	p += Vector3(sin(s * 30.0) * .008, 0, 0) * float(x > .3 and x < .55)
	_agarra("R", p + Vector3(.03, 0, 0), Vector3(-.2, 1, 0))
	_agarra("L", p + Vector3(-.03, -.05, 0), Vector3(.2, 1, 0))
	var mata := _pieza("mata", func() -> Node3D:
		var n := Node3D.new()
		for i in 4:
			var t := Recursos.modelo("patata")
			t.position = Vector3([-.05, .05, .0, .03][i], -.16 - .05 * i, [.02, -.02, .05, -.04][i])
			t.scale = Vector3.ONE * .42
			n.add_child(t)
		var hojas := Recursos.modelo("planta")
		hojas.scale = Vector3.ONE * .7
		n.add_child(hojas)
		return n, self)
	mata.visible = x > .5
	mata.position = p
	_son("tierra", dur * .5, -6.0, .9)
	if _en(dur * .52):
		_particulas(Vector3(0, .15, -.7), Vector3(0, 1.4, .2), "tierra", 22)

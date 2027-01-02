# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Desplome extends Node
## Un cuerpo que cae por su propio peso: puntos en las articulaciones unidos por huesos de largo fijo (Verlet).
## Choca con el suelo, las paredes y los coches, y se queda como caiga. Mueve a su dueño con él.

const PUNTOS := ["Pelvis", "Spine2", "Neck", "Head", "L UpperArm", "L Forearm", "L Hand", "R UpperArm", "R Forearm", "R Hand", "L Thigh", "L Calf", "L Foot", "R Thigh", "R Calf", "R Foot"]
const GROSOR := [.12, .13, .09, .11, .08, .05, .04, .08, .05, .04, .10, .07, .06, .10, .07, .06]
## Parejas que mantienen su distancia: tronco rígido por triángulos, y los huesos de brazos y piernas.
const HUESOS := [[0, 1], [1, 2], [2, 3], [1, 4], [1, 7], [4, 7], [2, 4], [2, 7], [0, 10], [0, 13], [10, 13], [1, 10], [1, 13], [4, 5], [5, 6], [7, 8], [8, 9], [10, 11], [11, 12], [13, 14], [14, 15]]
## Parejas que no pueden acercarse más de esa fracción de lo que distan de pie: ni codos ni rodillas ni cintura se pliegan del todo.
const TOPES := [[4, 6, .35], [7, 9, .35], [10, 12, .42], [13, 15, .42], [0, 2, .80], [1, 3, .85], [11, 14, .6], [12, 15, .5], [0, 3, .8]]
const TOPE_VEL := 45.0
static var activos := 0

var f: Figura
var actor: Node3D
var nivel: Nivel
var p := PackedVector3Array()
var antes := PackedVector3Array()
var largo := PackedFloat32Array()
var minimo := PackedFloat32Array()
var base_p: Basis                 ## Giro de la pelvis respecto a su triángulo.
var fijo_y := NAN                 ## Suelo plano de un interior o una azotea.
var aletea := false               ## Cae desde alto: brazos y piernas buscan dónde agarrarse.
var lejos := INF                  ## Metros que se aleja como mucho mientras cae.
var de := Vector3.ZERO
var t := 0.0
var quieto := 0.0
var toco := -1.0                  ## Cuándo ha dado contra el suelo.
var fin := false
var al_dar := Callable()          ## Al primer golpe contra el suelo.
var _contado := false


static func cabe(n: Node3D) -> bool:
	if activos >= 5 or not n.is_inside_tree():
		return false
	var c := n.get_viewport().get_camera_3d()
	return c != null and c.global_position.distance_squared_to(n.global_position) < 2500.0


## [param empuje]: velocidad del golpe; [param arriba]: 0 a ras de suelo, .99 a la altura de la cabeza; 1, todo el cuerpo por igual.
static func poner(fig: Figura, quien: Node3D, niv: Nivel, empuje: Vector3, arriba := .7) -> Desplome:
	var d := Desplome.new()
	d.f = fig
	d.actor = quien
	d.nivel = niv
	fig.desplome = d
	fig.sombra.visible = false
	var g := fig.esq.global_transform
	for n: String in PUNTOS:
		d.p.append(g * fig._global(n).origin)
	for h: Array in HUESOS:
		d.largo.append(d.p[h[0]].distance_to(d.p[h[1]]))
	# de pie sería lo que da el hueso estirado, no la postura de ahora
	for h: Array in TOPES:
		var r := 0.0
		for k in range(h[0], h[1]):
			r += d.p[k].distance_to(d.p[k + 1]) if h[1] - h[0] < 3 else 0.0
		d.minimo.append((r if r > 0.0 else .25) * h[2])
	d.base_p = d._marco(0).inverse() * (g.basis * fig._global("Pelvis").basis).orthonormalized()
	var dt := 1.0 / Engine.physics_ticks_per_second
	var pie := quien.global_position.y
	for k in d.p.size():
		var alto := clampf((d.p[k].y - pie) / 1.7, 0.0, 1.0)
		var w := 1.0 - absf(alto - arriba) * 1.1 if arriba < 1.0 else 1.0
		d.antes.append(d.p[k] - (empuje * maxf(w, .15) + Vector3(randf_range(-.25, .25), 0, randf_range(-.25, .25))) * dt)
	d.de = quien.global_position
	if absf(pie - (niv.suelo(quien.global_position))) > .5:
		d.fijo_y = pie
	fig.add_child(d)
	d._contado = true
	activos += 1
	return d


## Gira en el aire hacia delante: el pecho sale antes que los pies, como quien se va de cabeza por encima de un pretil.
func volcar(hacia: Vector3, ritmo: float) -> void:
	var eje := Vector3.UP.cross(hacia).normalized()
	var dt := 1.0 / Engine.physics_ticks_per_second
	for k in p.size():
		antes[k] -= (eje * ritmo).cross(p[k] - p[0]) * dt


## Lo que levanta un cuerpo al dar contra el suelo.
static func polvo(n: Nivel, donde: Vector3) -> void:
	var q := CPUParticles3D.new()
	q.one_shot = true
	q.explosiveness = .95
	q.amount = 18
	q.lifetime = 1.1
	q.direction = Vector3.UP
	q.spread = 85.0
	q.initial_velocity_min = .6
	q.initial_velocity_max = 2.0
	q.gravity = Vector3(0, -1.2, 0)
	q.damping_min = 1.5
	q.damping_max = 2.5
	q.scale_amount_min = .25
	q.scale_amount_max = .7
	q.color = Color(.5, .47, .42, .16)
	var m := QuadMesh.new()
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = Recursos.mancha()
	m.material = mat
	q.mesh = m
	n.add_child(q)
	q.global_position = donde + Vector3(0, .15, 0)
	q.emitting = true
	n.get_tree().create_timer(2.0, false).timeout.connect(q.queue_free)


func _exit_tree() -> void:
	if _contado:
		_contado = false
		activos -= 1


## Ejes del tronco: 0, la cadera; 1, el pecho.
func _marco(k: int) -> Basis:
	var x := (p[13] - p[10]) if k == 0 else (p[7] - p[4])
	var y := (p[1] - p[0]) if k == 0 else (p[2] - p[1])
	y = y.normalized() if y.length_squared() > 1e-8 else Vector3.UP
	x = x - y * x.dot(y)
	x = x.normalized() if x.length_squared() > 1e-8 else y.cross(Vector3.FORWARD if absf(y.z) < .9 else Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y))


func _piso(q: Vector3) -> float:
	return fijo_y if not is_nan(fijo_y) else maxf(nivel.suelo(q) + nivel.altura(q), Costa.MAR - .12 if nivel is Ciudad else -INF)


func _physics_process(dt: float) -> void:
	if fin or dt <= 0.0:
		return
	t += dt
	var mundo := f.get_world_3d().direct_space_state
	var cae := -9.8 * dt * dt
	var previa := p.duplicate()
	var freno := 1.0 if toco < 0.0 else .97
	var plano := Vector2(p[0].x - de.x, p[0].z - de.z).length()
	for k in p.size():
		var v := (p[k] - antes[k]) * freno
		if v.length() > TOPE_VEL * dt:
			v = v.limit_length(TOPE_VEL * dt)
		if toco < 0.0 and plano > lejos:      # no cruza la calle volando
			v.x *= .86
			v.z *= .86
		v.y += cae
		if toco < 0.0:      # el aire frena más cuanto más rápido: unos 50 m/s de tope, tendido
			v *= 1.0 - .0039 * v.length()
		if aletea and toco < 0.0 and k in [6, 9, 12, 15]:
			var g := (34.0 if k < 10 else 20.0) * clampf(1.5 - t * .45, .35, 1.0)      # al principio busca dónde agarrarse; luego se rinde
			v += Vector3(sin(t * 6.5 + k * 1.9), .7 * cos(t * 7.5 + k), cos(t * 5.5 + k * 2.7)) * dt * dt * g
		antes[k] = p[k]
		p[k] += v
	for vez in 7:
		for h in HUESOS.size():
			var i: int = HUESOS[h][0]
			var j: int = HUESOS[h][1]
			var d := p[j] - p[i]
			var l := maxf(d.length(), 1e-5)
			d *= .5 * (l - largo[h]) / l
			p[i] += d
			p[j] -= d
		for h in TOPES.size():
			var i: int = TOPES[h][0]
			var j: int = TOPES[h][1]
			var d := p[j] - p[i]
			var l := maxf(d.length(), 1e-5)
			if l < minimo[h]:
				d *= .5 * (l - minimo[h]) / l
				p[i] += d
				p[j] -= d
		if vez % 2 == 0:
			_articular()
		for k in p.size():
			var s: float = _piso(p[k]) + GROSOR[k]
			if p[k].y < s:
				p[k].y = s
	# paredes, bancos y coches; al saltar por encima de un pretil, no hasta haberlo librado
	if not aletea or p[0].y < de.y - .6:
		for k in p.size():
			var q := PhysicsRayQueryParameters3D.create(previa[k], p[k] + (p[k] - previa[k]).normalized() * GROSOR[k], 1 | 2 | 8)
			if actor is CollisionObject3D:
				q.exclude = [(actor as CollisionObject3D).get_rid()]
			var da := mundo.intersect_ray(q)
			if not da.is_empty():
				p[k] = da.position + da.normal * GROSOR[k]
				antes[k] = p[k].lerp(antes[k], .2)
	var vivo := 0.0
	for k in p.size():
		if p[k].y <= _piso(p[k]) + GROSOR[k] + .01:      # roza: se para pronto y apenas rebota
			var v := p[k] - antes[k]
			if toco < 0.0 and (k != 12 and k != 15):
				toco = t
				if al_dar.is_valid():
					al_dar.call()
			antes[k] = p[k] - Vector3(v.x * .72, -minf(v.y, 0.0) * .12 if v.y < -.02 else v.y * .5, v.z * .72)
		vivo = maxf(vivo, (p[k] - previa[k]).length() / dt)
	_seguir()
	_posar()
	quieto = quieto + dt if vivo < .16 and toco >= 0.0 else 0.0
	if quieto > .3 or toco >= 0.0 and t - toco > 3.2:
		acabar()


## Las rodillas doblan hacia delante y los codos hacia atrás.
func _articular() -> void:
	var frente := -_marco(0).z
	for q: Array in [[10, 11, 12, frente], [13, 14, 15, frente], [4, 5, 6, _marco(1).z], [7, 8, 9, _marco(1).z]]:
		var s: float = (p[q[1]] - (p[q[0]] + p[q[2]]) * .5).dot(q[3])
		if s < .012:
			var c: Vector3 = q[3] * (.012 - s) * .5
			p[q[1]] += c
			p[q[0]] -= c * .5
			p[q[2]] -= c * .5


## El dueño va con el cuerpo: los puntos de acción, la cámara y quien lo busca lo encuentran donde ha caído.
func _seguir() -> void:
	var y := maxf(p[0].y - .9, _piso(p[0]))
	if not is_nan(fijo_y):
		y = maxf(y, fijo_y)
	elif toco >= 0.0:
		y = nivel.suelo(p[0]) if nivel.suelo(p[0]) > -.5 else Costa.MAR - .2
	actor.global_position = Vector3(p[0].x, y, p[0].z)


func _posar() -> void:
	var e := f.esq
	var inv := e.global_transform.affine_inverse()
	var ib := e.global_transform.basis.orthonormalized().inverse()
	var i: int = f.h["Pelvis"]
	var padre := e.get_bone_global_pose(e.get_bone_parent(i)) if e.get_bone_parent(i) >= 0 else Transform3D()
	e.set_bone_pose_position(i, padre.affine_inverse() * (inv * p[0]))
	e.set_bone_pose_rotation(i, (padre.basis.get_rotation_quaternion().inverse() * (ib * _marco(0) * base_p).get_rotation_quaternion()).normalized())
	# el pecho, repartido entre dos vértebras
	var meta := ib * _marco(1)
	for q: Array in [["Spine", .35], ["Spine1", .5], ["Spine2", 1.0]]:
		if q[0] == "Spine2":      # antes de orientarlo, el pecho va a su sitio: si no, los hombros se hunden en el suelo
			f._llevar(f.h["Spine"], f._entre(f._global("Spine2").origin - f._global("Spine").origin, inv * p[1] - f._global("Spine").origin))
		var a := f._global("L UpperArm").origin
		var b := f._global("R UpperArm").origin
		var y := (f._global("Neck").origin - f._global("Spine2").origin).normalized()
		var x := b - a
		x = (x - y * x.dot(y)).normalized()
		var g := (meta * Basis(x, y, x.cross(y)).inverse()).get_rotation_quaternion()
		f._llevar(f.h[q[0]], Quaternion.IDENTITY.slerp(g, q[1]))
	if toco >= 0.0:      # los hombros van fijos al pecho
		_apoyar("Spine2", "L UpperArm", GROSOR[4])
		_apoyar("Spine2", "R UpperArm", GROSOR[7])
	for q: Array in [["Neck", "Head", 3], ["L UpperArm", "L Forearm", 5], ["L Forearm", "L Hand", 6], ["R UpperArm", "R Forearm", 8], ["R Forearm", "R Hand", 9],
			["L Thigh", "L Calf", 11], ["L Calf", "L Foot", 12], ["R Thigh", "R Calf", 14], ["R Calf", "R Foot", 15]]:
		f._llevar(f.h[q[0]], f._entre(f._global(q[1]).origin - f._global(q[0]).origin, inv * p[q[2]] - f._global(q[0]).origin))
		if toco >= 0.0:
			_apoyar(q[0], q[1], GROSOR[q[2]])


## El hueso no mide justo lo que su tramo: si su punta queda bajo el suelo, se gira hasta apoyarla.
func _apoyar(hueso: String, punta: String, grosor: float) -> void:
	var g := f.esq.global_transform
	var ib := g.basis.orthonormalized().inverse()
	var a := g * f._global(hueso).origin
	var b := g * f._global(punta).origin
	var hondo := _piso(b) + grosor * .5
	if b.y >= hondo:
		return
	var l := a.distance_to(b)
	var dy := clampf(hondo - a.y, -l, l)
	var lado := Vector3(b.x - a.x, 0, b.z - a.z)
	lado = lado.normalized() if lado.length() > .01 else Vector3.RIGHT
	f._llevar(f.h[hueso], f._entre(ib * (b - a), ib * (lado * sqrt(l * l - dy * dy) + Vector3.UP * dy)))


## Boca abajo o boca arriba.
func de_bruces() -> bool:
	return _marco(1).z.y > 0.0


## Se queda quieto. La figura pasa a estar «tendida», que es como la esperan quienes cargan con ella.
func acabar() -> void:
	if fin:
		return
	fin = true
	var y := p[2] - p[0]
	y.y = 0.0
	y = y.normalized() if y.length() > .05 else Vector3.FORWARD
	var z := Vector3.UP if de_bruces() else Vector3.DOWN
	f.global_transform = Transform3D(Basis(y.cross(z), y, z), Vector3(p[0].x, p[0].y, p[0].z) - y * .93)
	f.reset_physics_interpolation()
	_posar()
	set_physics_process(false)
	if _contado:
		_contado = false
		activos -= 1

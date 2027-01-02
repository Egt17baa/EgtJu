# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Carcel
extends RefCounted
## Decorado de la prisión: módulo de dos pisos, taller y patio. Las reglas de la fuga están en prision.gd.

const TECHO := 6.8
const PISO2 := 3.25
const CELDAS := 8

var n: Nivel
var pared := Recursos.tex(Color(.5, .5, .45), "revoco", 2.0, .9)
var zocalo := Recursos.tex(Color(.17, .24, .235), "revoco", 2.0, .45)
var hormigon := Recursos.tex(Color(.38, .39, .37), "hormigon", 3.0)
var losa := Recursos.tex(Color(.25, .25, .235), "hormigon", 3.0, .4)
var acero := Recursos.color(Color(.2, .25, .26), .45)
var negro := Recursos.color(Color(.03, .035, .04), .5)
var amarillo := Recursos.color(Color(.55, .38, .05), .7)
var cristal := Recursos.brillo(Color(.3, .38, .48), .55)
var presos: Array[Figura] = []
var _piezas := {}
var _tubos: Array[Transform3D] = []
var _partes := [[], [], []]           ## Lo que se ve de cada zona: módulo, taller y patio.
var _lamparas := [[], [], []]


static func vestir(nivel: Nivel) -> Carcel:
	var c := Carcel.new()
	c.n = nivel
	c._suelos()
	for k in 3:
		var antes := nivel.get_child_count()
		[c._modulo, c._taller, c._patio][k].call()
		for i in range(antes, nivel.get_child_count()):
			if nivel.get_child(i) is Node3D:
				c._partes[k].append(nivel.get_child(i))
	c._luces()
	c._juntar()
	return c


## Solo se dibuja e ilumina la zona en la que estás y la que se ve por la puerta ya abierta: el móvil no pasa de ocho luces por malla.
func ver(zona: int) -> void:
	for k in 3:
		for o: Node3D in _partes[k]:
			o.visible = k <= zona
		for l: OmniLight3D in _lamparas[k]:
			l.visible = k <= zona and not (zona == 2 and k == 0)


## Pieza lisa: se juntan por material y por zona para dibujarlas de una vez.
func pieza(c: Vector3, t: Vector3, mat: Material) -> void:
	var k := [mat, 0 if c.x < -21.5 else (1 if c.x < 5.0 else 2)]
	if not _piezas.has(k):
		_piezas[k] = [] as Array[Transform3D]
	_piezas[k].append(Transform3D(Basis.from_scale(t), c))


func _juntar() -> void:
	for k: Array in _piezas:
		var b := BoxMesh.new()
		b.material = k[0]
		_partes[k[1]].append(Recursos.multiplicar(n, b, _piezas[k]))
	_piezas.clear()


## Muro con zócalo pintado; [param pintado] en falso deja el hormigón visto.
func muro(centro: Vector3, ancho: float, fondo: float, alto: float, pintado := true) -> Array:
	var m := n.muro(centro, ancho, fondo, alto, pared if pintado else hormigon)
	if pintado:
		n.caja(Vector3(0, .65 - alto / 2, 0), Vector3(ancho + .03, 1.3, fondo + .03), zocalo, m[0])
		n.caja(Vector3(0, 1.32 - alto / 2, 0), Vector3(ancho + .04, .05, fondo + .04), negro, m[0])
	return m


## Bulto macizo para las colisiones y el sigilo; lo que se ve lo ponen los modelos.
func hueco(p: Vector3, w: float, d: float, h: float) -> void:
	n.obstaculo(p, w, d, h)


func poner(nombre: String, p: Vector3, giro := 0.0, escala := Vector3.ONE) -> Node3D:
	var m := Recursos.modelo(nombre)
	m.position = p
	m.rotation.y = giro
	m.scale = escala
	n.add_child(m)
	return m


func rotulo(texto: String, p: Vector3, giro: float, alto := .3, c := Color(.75, .75, .7)) -> void:
	var l := Label3D.new()
	l.text = texto
	l.font_size = 96
	l.pixel_size = alto / 96.0
	l.outline_size = 0
	l.modulate = c
	l.shaded = true
	l.double_sided = false      # desde detrás se leería al revés
	l.position = p
	l.rotation.y = giro
	n.add_child(l)


func _suelos() -> void:
	# a trozos: en el móvil cada malla solo admite ocho luces
	for k in 4:
		n.caja(Vector3(-30.5, .01, -25.5 + k * 17), Vector3(19, .02, 17), losa)
		n.caja(Vector3(-8, .01, -25.5 + k * 17), Vector3(26, .02, 17), losa)
		n.caja(Vector3(-17.5, TECHO + .1, -25.5 + k * 17), Vector3(46, .2, 17), hormigon)
		n.caja(Vector3(22.5, .01, -25.5 + k * 17), Vector3(35, .02, 17), Recursos.tex(Color(.16, .16, .155), "asfalto2", 4.0))
	# línea que no se pisa
	for x in [-30.9, -23.0]:
		pieza(Vector3(x, .025, 2), Vector3(.1, .01, 50), amarillo)
	for s in [-1, 1]:
		muro(Vector3(-17.5, 0, 34 * s), 46, 1, TECHO)
		muro(Vector3(22.75, 0, 34 * s), 34.5, 1, 4.5, false)
	muro(Vector3(-40, 0, 0), 1, 68, TECHO)
	# cerchas
	for k in 9:
		pieza(Vector3(-30.75, TECHO - .2, -32 + k * 8), Vector3(18.5, .3, .2), acero)      # una por zona
		pieza(Vector3(-8.25, TECHO - .2, -32 + k * 8), Vector3(26.5, .3, .2), acero)
	for x in [-29.0, -10.0]:
		n.caja(Vector3(x, TECHO - .45, 0), Vector3(.5, .4, 66), Recursos.color(Color(.4, .42, .42), .4))


func _modulo() -> void:
	rotulo("TALLER", Vector3(-21.54, 3.5, 0), -PI / 2, .5)
	var rejas: Array[Transform3D] = []
	var camas: Array[Transform3D] = []
	var banos: Array[Transform3D] = []
	var este := Basis(Vector3.UP, PI / 2)
	for k in CELDAS + 1:
		var z := -21.0 + k * 6.0
		muro(Vector3(-36, 0, z), 7, .5, PISO2)
		n.caja(Vector3(-36, 5.1, z), Vector3(7, 3.5, .5), pared)
		n.colision(Vector3(-36, 5.1, z), Vector3(7, 3.5, .5))      # la cámara tampoco lo atraviesa
		pieza(Vector3(-32.5, PISO2 / 2, z), Vector3(.22, PISO2, .6), acero)
		if k == CELDAS:
			break
		for p in 2:
			var y := p * (PISO2 + .05)
			if p == 1:
				rejas.append(Transform3D(este * Basis.from_scale(Vector3(1.35, 1.0, 1.0)), Vector3(-32.5, y, z + 3)))
			camas.append(Transform3D(este, Vector3(-38.38, y, z + 5.2)))
			banos.append(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-39.25, y, z + 1.3)))
			# ventana enrejada al fondo
			pieza(Vector3(-39.49, y + 2.4, z + 3.1), Vector3(.04, .5, .9), cristal)
			for b in 5:
				pieza(Vector3(-39.44, y + 2.4, z + 2.74 + b * .18), Vector3(.03, .56, .025), negro)
			rotulo("%d%02d" % [p + 1, k + 1], Vector3(-32.34, y + (2.98 if p else 2.98), z + .62), PI / 2, .2)
		_tubos.append(Transform3D(este, Vector3(-36, PISO2 - .1, z + 3)))
		if k != CELDAS - 1:
			_vida(k, z)
	Recursos.repetir(n, "verja", rejas)
	Recursos.repetir(n, "litera", camas)
	Recursos.repetir(n, "sanitario", banos)
	# la celda propia es la única en la que se entra: su cama y su lavabo chocan
	mueble(Vector3(-38.38, 0, 26.2), Vector3(2.05, 1.9, .95))
	mueble(Vector3(-39.25, 0, 22.3), Vector3(.5, 1.9, .55))
	# galería del segundo piso
	n.caja(Vector3(-35.1, PISO2 + .02, 3), Vector3(8.8, .16, 48.6), hormigon)
	n.colision(Vector3(-35.1, PISO2 + .02, 3), Vector3(8.8, .16, 48.6))
	pieza(Vector3(-30.72, PISO2, 3), Vector3(.06, .3, 48.6), acero)
	for y in [.55, 1.05]:
		pieza(Vector3(-30.75, PISO2 + y, 3), Vector3(.05, .05, 48.6), acero)
	for k in 25:
		pieza(Vector3(-30.75, PISO2 + .55, -21.2 + k * 2.02), Vector3(.04, 1.1, .04), acero)
	# pilares
	for z in [-16.0, -4.0, 8.0, 20.0]:
		muro(Vector3(-26, 0, z), 2, 2, TECHO)
		pieza(Vector3(-26, .12, z), Vector3(2.2, .24, 2.2), negro)
	rotulo("MÓDULO 4", Vector3(-24.94, 2.6, 8), PI / 2, .5)
	rotulo("SILENCIO", Vector3(-27.06, 2.6, -4), -PI / 2, .36)
	# caseta del guardia: mesa, pantallas y cristal blindado
	muro(Vector3(-29, 0, -24), 5, .6, PISO2)
	n.caja(Vector3(-29, 2.15, -24), Vector3(3.4, .9, .68), Recursos.color(Color(.03, .05, .06), .08))
	rotulo("CONTROL", Vector3(-29, 2.85, -23.66), 0, .3)
	hueco(Vector3(-31, 0, -31), 3, 1.4, 1)
	n.caja(Vector3(-31, .97, -31), Vector3(3.1, .07, 1.5), Recursos.tex(Color(.2, .13, .08), "madera"))
	pieza(Vector3(-31, .47, -31.1), Vector3(2.9, .93, 1.1), acero)
	for k in 3:
		poner("tele", Vector3(-32 + k * .6, 1.0, -31.25), 0.0 if k == 1 else (-.3 if k == 2 else .3))
	poner("portapapeles", Vector3(-30.3, 1.02, -30.8), .4)
	poner("silla", Vector3(-31.2, 0, -32.4), 0)
	poner("taquillas", Vector3(-37.5, 0, -33.2), PI)
	poner("taquillas", Vector3(-35.8, 0, -33.2), PI)
	hueco(Vector3(-36.6, 0, -33.2), 3.4, .5, 1.85)


func mueble(p: Vector3, t: Vector3) -> void:
	n.marcar(p, t.x, t.z, true, .2)
	n.colision(p + Vector3(0, t.y / 2, 0), t, n.mobiliario)


## Presos en las celdas de al lado: el módulo no está vacío.
func _vida(k: int, z: float) -> void:
	poner("taburete", Vector3(-34.2 - k % 3, 0, z + 1.0 + k % 2 * .6))
	if k % 3 == 1:
		return
	var f := Figura.new()
	n.add_child(f)
	f.vestir("preso", k * 3 + 2)
	f.cambiar_cara(["civil1", "civil3", "civil2", "civil5", "civil6"][presos.size()])
	f.position = Vector3(-33.6 - k % 2 * 2.2, 0, z + 2.2 + k % 4 * .6)
	f.rotation.y = -PI / 2 + (k % 3 - 1) * .5
	f.animar(.02, 0.0)
	presos.append(f)


## Solo se mueven los que están cerca.
func animar(dt: float, desde: Vector3) -> void:
	for f in presos:
		if f.position.distance_squared_to(desde) < 900.0:
			f.animar(dt, 0.0)


func _taller() -> void:
	var baldas: Array[Transform3D] = []
	var cartones: Array[Transform3D] = []
	var cofres: Array[Transform3D] = []
	var latas: Array[Transform3D] = []
	var az := RandomNumberGenerator.new()
	az.seed = 4
	for x in [-15.0, -7.0, 1.0]:
		for z in [-24.0, -12.0, 8.0, 20.0]:
			hueco(Vector3(x, 0, z), 2, 7, 2.3)
			pieza(Vector3(x, 1.1, z), Vector3(.12, 2.2, 6.9), acero)
			for s in [-1, 1]:
				var g := Basis(Vector3.UP, PI / 2 * s)
				for k in 6:
					var q := Vector3(x + .52 * s, 0, z - 2.9 + k * 1.16)
					baldas.append(Transform3D(g * Basis.from_scale(Vector3(1.05, 1.05, 1.6)), q))
					for y in [.12, .82, 1.5]:
						var r := az.randf()
						var t := Transform3D(g.rotated(Vector3.UP, az.randf_range(-.2, .2)), q + Vector3(.06 * s, y, az.randf_range(-.25, .25)))
						if r < .45:
							cartones.append(t)
						elif r < .6:
							cofres.append(t.scaled_local(Vector3.ONE * .7))
	Recursos.repetir(n, "estante", baldas)
	Recursos.repetir(n, "carton", cartones)
	Recursos.repetir(n, "cofre_taller", cofres)
	for z in [-2.0, 28.0]:
		hueco(Vector3(-3, 0, z), 5, 1.6, 1)
		n.caja(Vector3(-3, .95, z), Vector3(5.1, .1, 1.7), Recursos.tex(Color(.27, .18, .1), "madera"))
		pieza(Vector3(-3, .46, z), Vector3(4.6, .88, 1.1), acero)
		for d: Array in [["cofre_taller", -4.9, .2], ["llave", -3.6, .8], ["alicates", -3.0, 2.0], ["caja", -1.4, .1]]:
			poner(d[0], Vector3(d[1], 1.0, z + .1), d[2], Vector3.ONE * (.45 if d[0] == "caja" else 1.0))
	for k in 6:      # ventanas altas del taller
		for s in [-1, 1]:
			var x := -18.5 + k * 4.4
			pieza(Vector3(x, 5.1, 33.48 * s), Vector3(2.6, 1.3, .06), cristal)
			for b in 9:
				pieza(Vector3(x - 1.2 + b * .3, 5.1, 33.43 * s), Vector3(.04, 1.4, .04), negro)
	rotulo("PATIO", Vector3(4.46, 3.5, 27), -PI / 2, .5)
	poner("taquillas", Vector3(-20.2, 0, 12), -PI / 2)
	poner("taquillas", Vector3(-20.2, 0, 13.7), -PI / 2)
	hueco(Vector3(-20.2, 0, 12.85), .5, 3.3, 1.85)


func _patio() -> void:
	var i := 0
	for p: Vector3 in [Vector3(15, 0, 18), Vector3(25, 0, 10), Vector3(14, 0, 2), Vector3(27, 0, -6), Vector3(16, 0, -14), Vector3(30, 0, 22), Vector3(33, 0, -18), Vector3(22, 0, -24)]:
		hueco(p, 4, 2, 1.7)
		match i % 3:
			0:      # gradas de hormigón
				for k in 4:
					n.caja(p + Vector3(0, .2125 * (k + 1), .75 - k * .5), Vector3(4, .425 * (k + 1), .5), hormigon)
					n.caja(p + Vector3(0, .425 * (k + 1) + .03, .75 - k * .5), Vector3(3.9, .06, .36), Recursos.tex(Color(.25, .17, .1), "madera"))
			1:
				for s in [-1, 1]:
					poner("contenedor", p + Vector3(s * 1.0, 0, 0), 0, Vector3(.86, 1.16, 1.45))
			2:
				for a in 4:
					for b in 2:
						poner("caja", p + Vector3(-1.5 + a, 0, -.5 + b), 0, Vector3(.96, .96, .96))
						if (a + b) % 4 != 3:
							poner("caja", p + Vector3(-1.5 + a, .96, -.5 + b), .06 * a, Vector3(.9, .74, .9))
		i += 1
	# pista de baloncesto
	var blanco := Recursos.color(Color(.5, .5, .48), .8)
	for l: Array in [[20, 9.5, 11, .08], [20, -1.5, 11, .08], [14.5, 4, .08, 11], [25.5, 4, .08, 11], [14.5 + 2.9, 4, .08, 3.6], [16, 5.8, 3, .08], [16, 2.2, 3, .08]]:
		pieza(Vector3(l[0], .025, l[1]), Vector3(l[2], .01, l[3]), blanco)
	poner("canasta", Vector3(9.2, 0, 5.5), -PI / 2)
	mueble(Vector3(8.1, 0, 5.5), Vector3(.2, 3.4, .2))
	for z in [-30.0, 30.0]:
		poner("torreta", Vector3(36, 0, z))
		hueco(Vector3(36, 0, z), 3, 3, 10)
	# focos del patio
	for p: Vector3 in [Vector3(12, 0, 24), Vector3(12, 0, -20), Vector3(33, 0, 3)]:
		pieza(p + Vector3(0, 4.3, 0), Vector3(.16, 8.6, .16), acero)
		mueble(p, Vector3(.3, 3.4, .3))
		for s in [-1, 1]:
			pieza(p + Vector3(s * .5, 8.5, 0), Vector3(.7, .4, .3), negro)
			n.caja(p + Vector3(s * .5, 8.45, 0), Vector3(.6, .32, .34), Recursos.brillo(Color(1, .88, .68), 3.0))
	# espino sobre los muros y la valla
	var pinchos: Array[Transform3D] = []
	for k in 17:
		for s in [-1, 1]:
			pinchos.append(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(6.5 + k * 2, 4.45, 34.0 * s)))
	for k in 34:
		pinchos.append(Transform3D(Basis.IDENTITY, Vector3(40, 3.1, -33 + k * 2)))
	Recursos.repetir(n, "concertina", pinchos)
	for z in [-20.0, 0.0, 18.0]:
		rotulo("ALTO\nZONA VIGILADA", Vector3(39.9, 1.9, z), -PI / 2, .24, Color(.8, .2, .12))


func _luces() -> void:
	for z in [-26.0, -10.0, 6.0, 22.0]:
		for d in [-1.6, 1.6]:
			_tubos.append(Transform3D(Basis.IDENTITY, Vector3(-27, TECHO - .7, z + d)))
			_tubos.append(Transform3D(Basis.IDENTITY, Vector3(-16.5 if d < 0 else -3.0, TECHO - .7, z)))
	Recursos.repetir(n, "fluorescente", _tubos)
	var fria := Color(.84, .94, 1)
	for p: Array in [[-27, 4.8, -26, 15, 3.4], [-27, 4.8, -9, 15, 3.4], [-27, 4.8, 8, 15, 3.4], [-27, 4.8, 23, 15, 3.4], [-36, 2.5, 24, 7, 1.6],
			[-10, 5.4, -23, 19, 4.2], [-10, 5.4, 0, 19, 4.2], [-10, 5.4, 23, 19, 4.2], [12, 8.2, 24, 24, 5.0], [12, 8.2, -20, 24, 5.0], [33, 8.2, 3, 24, 5.0]]:
		var l := OmniLight3D.new()
		l.position = Vector3(p[0], p[1], p[2])
		l.light_color = fria if p[0] < 5 else Color(1, .86, .66)
		l.omni_attenuation = .8
		l.omni_range = p[3]
		l.light_energy = p[4]
		n.add_child(l)
		_lamparas[0 if p[0] < -21.5 else (1 if p[0] < 5 else 2)].append(l)

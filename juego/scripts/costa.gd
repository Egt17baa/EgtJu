# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Costa extends Node3D
## Todo lo que hay más allá del muelle: estrecho, puente, los bordes de Puerto Claro, playa, pantalanes y mar abierto.

const MAR := .025                ## Altura del agua.
const PUENTE_Z := 28.0
const PUENTE_A := 258.0
const PUENTE_B := 464.0
const ANCHO := 8.25              ## Medio tablero, con aceras.
const ALTO := 11.0
const ESTE := 766.0              ## Donde acaba el asfalto de Puerto Claro y empieza la arena.
const FONDO := 148.0             ## Medio ancho de Puerto Claro, de norte a sur.
const FIN := 1000.0              ## Hasta aquí se navega.
const ORILLA := 790.5            ## Por aquí rompe el agua en la playa.
## Pantalanes: [extremo en tierra, dirección, largo].
const PANTALANES := [[Vector3(258, 0, 57), Vector3(1, 0, 0), 36.0], [Vector3(561, 0, 148), Vector3(0, 0, 1), 42.0], [Vector3(593, 0, 148), Vector3(0, 0, 1), 42.0], [Vector3(625, 0, 148), Vector3(0, 0, 1), 42.0]]
const ALTO_PANTALAN := .36
## Escalas del muelle: [pie en tierra, hacia el agua].
const ESCALAS := [[Vector3(257.2, 0, -140), Vector3(1, 0, 0)], [Vector3(257.2, 0, -50), Vector3(1, 0, 0)], [Vector3(257.2, 0, 150), Vector3(1, 0, 0)], [Vector3(292, 0, 57), Vector3(0, 0, -1)],
	[Vector3(464.8, 0, -90), Vector3(-1, 0, 0)], [Vector3(464.8, 0, 96), Vector3(-1, 0, 0)], [Vector3(600, 0, -147.2), Vector3(0, 0, -1)], [Vector3(700, 0, 147.2), Vector3(0, 0, 1)], [Vector3(561, 0, 182), Vector3(1, 0, 0)], [Vector3(625, 0, 182), Vector3(1, 0, 0)]]

var nivel: Ciudad
var orilla := StaticBody3D.new()      ## Capa 16: el borde del muelle, para quien camina, conduce o navega.
var solo_coches := StaticBody3D.new() ## Capa 32.
var solo_barcos := StaticBody3D.new() ## Capa 64.


static func perfil(x: float) -> float:
	var s := sin(PI * clampf((x - PUENTE_A) / (PUENTE_B - PUENTE_A), 0.0, 1.0))
	return ALTO * s * s


static func en_puente(p: Vector3) -> bool:
	return p.x > PUENTE_A and p.x < PUENTE_B and absf(p.z - PUENTE_Z) < ANCHO


static func en_pantalan(p: Vector3) -> bool:
	for q: Array in PANTALANES:
		var l: Vector3 = p - q[0]
		var a := l.dot(q[1])
		if a > -.1 and a < q[2] and absf(l.dot((q[1] as Vector3).cross(Vector3.UP))) < 1.3:
			return true
	return false


## Terreno sin contar puente ni pantalanes; en el agua, el fondo.
static func terreno(p: Vector3) -> float:
	if p.x <= PUENTE_A:
		return 0.0
	if p.x < PUENTE_B or absf(p.z) > FONDO:
		return -9.0
	if p.x <= ESTE:
		return 0.0
	if p.x < 772.0:
		return .35 * (p.x - ESTE) / 6.0
	return maxf(.35 - maxf(p.x - 784.0, 0.0) * .05, -9.0)


## Superficie sobre la que está quien se encuentra en [param p]. Bajo el puente no cuenta el tablero.
static func suelo(p: Vector3) -> float:
	if p.x <= PUENTE_A:
		return 0.0
	if en_puente(p):
		var h := perfil(p.x)
		if p.y > h - 1.6:
			return h
	if en_pantalan(p) and p.y > -.9:
		return ALTO_PANTALAN
	return terreno(p)


static func zona(p: Vector3) -> String:
	if p.x <= PUENTE_A + 2.0:
		return ""
	if en_puente(p):
		return "Puente del Estrecho"
	if p.x < PUENTE_B or absf(p.z) > FONDO:
		return "" if en_pantalan(p) else ("El Estrecho" if p.x < PUENTE_B else "Mar abierto")
	if p.x > ESTE:
		return "Playa de Levante" if p.x < 830.0 else "Mar abierto"
	return ""


static func levantar(n: Ciudad, asfalto: Material, losa: Material) -> Costa:
	var c := Costa.new()
	c.nivel = n
	n.add_child(c)
	for par: Array in [[c.orilla, 16], [c.solo_coches, 32], [c.solo_barcos, 64]]:
		par[0].collision_layer = par[1]
		par[0].collision_mask = 0
		c.add_child(par[0])
	c._mar()
	c._bordes(asfalto)
	c._puente(asfalto, losa)
	c._playa()
	c._pantalanes()
	c._escalas()
	return c


func _limite(cuerpo: StaticBody3D, a: Vector3, b: Vector3, alto := 4.0) -> void:
	if a.distance_to(b) < .1:
		return
	var f := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(.4, alto, a.distance_to(b))
	f.shape = s
	f.position = (a + b) / 2
	f.rotation.y = atan2(b.x - a.x, b.z - a.z)
	cuerpo.add_child(f)


func _mar() -> void:
	var agua := ShaderMaterial.new()
	agua.shader = Clima.sombreador("agua")
	agua.set_shader_parameter("ruido", load("res://texturas/ruido.png"))
	# el agua queda unos centímetros por encima del asfalto: bajo los estribos del puente no hay
	var largo := PUENTE_B - PUENTE_A + .15
	var canto := ANCHO - .1
	for r: Rect2 in [Rect2(PUENTE_A - .15, -700, largo, 700 + PUENTE_Z - canto), Rect2(PUENTE_A - .15, PUENTE_Z + canto, largo, 700 - PUENTE_Z - canto), Rect2(PUENTE_A + 24.0, PUENTE_Z - canto, PUENTE_B - PUENTE_A - 48.0, canto * 2), Rect2(PUENTE_B, -700, 1200, 700 - FONDO), Rect2(PUENTE_B, FONDO, 1200, 700 - FONDO), Rect2(ESTE + 2.0, -FONDO, 898, FONDO * 2)]:
		var m := MeshInstance3D.new()
		var p := PlaneMesh.new()
		p.size = r.size
		p.material = agua
		m.mesh = p
		m.position = Vector3(r.get_center().x, MAR, r.get_center().y)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
	# el agua no se pisa: nadie busca camino por ella
	var g := nivel.rejilla
	var c := Nivel.CELDA
	g.fill_solid_region(Rect2i(int(PUENTE_A / c), g.region.position.y, g.region.end.x - int(PUENTE_A / c), g.region.size.y), true)
	g.fill_solid_region(Rect2i(int(PUENTE_B / c), int(-FONDO / c), int((800.0 - PUENTE_B) / c), int(FONDO * 2 / c)), false)
	g.fill_solid_region(Rect2i(int(PUENTE_A / c), int(20 / c), int((PUENTE_B - PUENTE_A) / c), int(16 / c)), false)
	for q: Array in PANTALANES:
		for k in int(q[2] / c):
			g.set_point_solid(nivel.celda(q[0] + q[1] * (k * c + 1.0)), false)


func _bordes(asfalto: Material) -> void:
	var ancho := ESTE - PUENTE_B
	nivel.caja(Vector3(PUENTE_B + ancho / 2, -.6, 0), Vector3(ancho, 1.2, FONDO * 2), asfalto).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var piedra := Recursos.tex(Color(.36, .355, .34), "revoco", 2.0)
	var tramos := [[Vector3(PUENTE_A, 0, -MEDIO_LARGO), Vector3(PUENTE_A, 0, MEDIO_LARGO), [Vector2(PUENTE_Z - ANCHO, PUENTE_Z + ANCHO), Vector2(55.7, 58.3)]],
		[Vector3(PUENTE_B, 0, -FONDO), Vector3(PUENTE_B, 0, FONDO), [Vector2(PUENTE_Z - ANCHO, PUENTE_Z + ANCHO)]],
		[Vector3(PUENTE_B, 0, -FONDO), Vector3(ESTE, 0, -FONDO), []], [Vector3(PUENTE_B, 0, FONDO), Vector3(ESTE, 0, FONDO), [Vector2(559.7, 562.3), Vector2(591.7, 594.3), Vector2(623.7, 626.3)]]]
	for t: Array in tramos:
		var d: Vector3 = ((t[1] as Vector3) - (t[0] as Vector3)).normalized()
		var de: Vector3 = t[0]
		for h: Vector2 in t[2] + [Vector2(INF, INF)]:
			var hasta: Vector3 = t[1] if h.x == INF else (Vector3(de.x, 0, h.x) if d.z else Vector3(h.x, 0, de.z))
			_limite(orilla, de, hasta)
			var largo := de.distance_to(hasta)
			nivel.caja((de + hasta) / 2 + Vector3(0, -.33, 0), Vector3(.5, 1.0, largo) if d.z else Vector3(largo, 1.0, .5), piedra)
			if h.x != INF:
				de = Vector3(de.x, 0, h.y) if d.z else Vector3(h.y, 0, de.z)
	# farolas y bancos del paseo que da a la playa
	var postes: Array[Transform3D] = []
	var palmeras: Array[Transform3D] = []
	for k in 10:
		var z := -126.0 + k * 28.0
		postes.append(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(764.6, 0, z)))
		nivel.farolas.append(Vector3(763.1, 5.6, z))
		nivel.mueble(Vector3(764.6, 0, z), Vector3(.36, 5, .36))
		palmeras.append(Transform3D(Basis(Vector3.UP, k * 1.9).scaled(Vector3.ONE * (.95 + .1 * (k % 3))), Vector3(768.5, .12, z + 14.0)))
		if k < 9:
			nivel.mueble(Vector3(768.5, 0, z + 14.0), Vector3(.5, 3, .5))
	Recursos.repetir_trozos(nivel, "farola", postes)
	palmeras.pop_back()
	nivel.palmeras.append_array(palmeras)


const MEDIO_LARGO := 258.0


func _malla(filas: Array, mat: Material, normal_arriba := true) -> void:
	# cada fila: dos puntos enfrentados; las normales salen de la pendiente
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	for i in filas.size() - 1:
		var a: Array = filas[i]
		var b: Array = filas[i + 1]
		for v: Vector3 in [a[0], b[1], b[0], a[0], a[1], b[1]]:
			st.set_uv(Vector2(v.x, v.z if normal_arriba else v.y))
			st.add_vertex(v)
	st.generate_normals()
	if mat is StandardMaterial3D:
		st.generate_tangents()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	add_child(m)


func _puente(asfalto: Material, losa: Material) -> void:
	var n := 56
	var x := func(i: int) -> float: return PUENTE_A - .3 + (PUENTE_B - PUENTE_A + .6) * i / n
	var tira := func(z0: float, z1: float, alza: float) -> Array:
		var r := []
		for i in n + 1:
			var h := perfil(x.call(i)) + alza
			r.append([Vector3(x.call(i), h, PUENTE_Z + z0), Vector3(x.call(i), h, PUENTE_Z + z1)])
		return r
	var canto := func(z: float, de: float, a: float) -> Array:
		var r := []
		for i in n + 1:
			var h := perfil(x.call(i))
			r.append([Vector3(x.call(i), h + de, PUENTE_Z + z), Vector3(x.call(i), h + a, PUENTE_Z + z)])
		return r
	var hormigon := Recursos.tex(Color(.44, .43, .41), "hormigon")
	_malla(tira.call(6.0, -6.0, .0), asfalto)
	for l: float in [-1.0, 1.0]:
		var dentro := l * 6.0
		var fuera := l * ANCHO
		_malla(tira.call(maxf(dentro, fuera), minf(dentro, fuera), .09), losa)
		_malla(canto.call(dentro, .09 if l > 0 else -.02, -.02 if l > 0 else .09), hormigon, false)
		_malla(canto.call(fuera, .12 if l > 0 else -.95, -.95 if l > 0 else .12), hormigon, false)
	_malla(tira.call(-ANCHO, ANCHO, -.95), hormigon)
	# estribos macizos hasta que el agua da paso
	var largo := 32.0
	var paso := largo / 8.0
	for lado in 2:
		for k in 8:
			var a := PUENTE_A + k * paso if lado == 0 else PUENTE_B - (k + 1) * paso
			var h := minf(perfil(a), perfil(a + paso))
			nivel.caja(Vector3(a + paso / 2, (h - .55 - 3.0) / 2, PUENTE_Z), Vector3(paso, h - .55 + 3.0, ANCHO * 2 - .5), hormigon)
			nivel.colision(Vector3(a + paso / 2, (h - .7 - 3.0) / 2, PUENTE_Z), Vector3(paso, h - .7 + 3.0, ANCHO * 2))
	# pilas
	for x0: float in [311.0, 336.0, 386.0, 411.0]:
		for l: float in [-5.5, 5.5]:
			var h := perfil(x0) - .9
			nivel.caja(Vector3(x0, h / 2 - 1.0, PUENTE_Z + l), Vector3(2.0, h + 2.0, 2.2), hormigon)
			nivel.colision(Vector3(x0, h / 2 - 1.0, PUENTE_Z + l), Vector3(2.0, h + 2.0, 2.2))
	# torres, cables y péndolas
	var acero := Recursos.color(Color(.34, .07, .05), .5)
	var torres := [PUENTE_A + 52.0, PUENTE_B - 52.0]
	for tx: float in torres:
		for l: float in [-1.0, 1.0]:
			nivel.caja(Vector3(tx, 14.0, PUENTE_Z + l * (ANCHO + .9)), Vector3(1.5, 34.0, 1.5), acero)
			nivel.colision(Vector3(tx, 14.0, PUENTE_Z + l * (ANCHO + .9)), Vector3(1.5, 34.0, 1.5))
		for h: float in [30.2, 22.0]:
			nivel.caja(Vector3(tx, h, PUENTE_Z), Vector3(1.1, 1.3, ANCHO * 2 + 3.2), acero)
	var unidad := Recursos.malla_caja(Vector3.ONE, acero)
	var cable: Array[Transform3D] = []
	var pende: Array[Transform3D] = []
	var alto_cable := func(q: float) -> float:
		if q < torres[0]:
			return lerpf(1.0, 30.6, pow((q - PUENTE_A) / 52.0, 1.25))
		if q > torres[1]:
			return lerpf(1.0, 30.6, pow((PUENTE_B - q) / 52.0, 1.25))
		var t: float = (q - torres[0]) / (torres[1] - torres[0]) * 2.0 - 1.0
		return lerpf(perfil(361.0) + 1.6, 30.6, t * t)
	for l: float in [-1.0, 1.0]:
		var z := PUENTE_Z + l * (ANCHO + .35)
		for i in 68:
			var p := Vector3(PUENTE_A + (PUENTE_B - PUENTE_A) * i / 68.0, 0, z)
			var q := Vector3(PUENTE_A + (PUENTE_B - PUENTE_A) * (i + 1) / 68.0, 0, z)
			p.y = alto_cable.call(p.x)
			q.y = alto_cable.call(q.x)
			cable.append(Transform3D(Basis.looking_at(q - p).scaled_local(Vector3(.26, .26, p.distance_to(q) + .05)), (p + q) / 2))
			var base := perfil(p.x)
			if p.y - base > 1.2 and i % 2 == 0:
				pende.append(Transform3D(Basis().scaled(Vector3(.07, p.y - base, .07)), Vector3(p.x, (p.y + base) / 2, z)))
	Recursos.multiplicar(self, unidad, cable)
	Recursos.multiplicar(self, unidad, pende)
	# barandillas: chocan, pero se ve por encima
	var metal := Recursos.malla_caja(Vector3.ONE, Recursos.color(Color(.2, .21, .22), .5))
	var barras: Array[Transform3D] = []
	var farolas: Array[Transform3D] = []
	for l: float in [-1.0, 1.0]:
		var z := PUENTE_Z + l * (ANCHO - .12)
		for i in 52:
			var p := Vector3(PUENTE_A + (PUENTE_B - PUENTE_A) * i / 52.0, 0, z)
			var q := Vector3(PUENTE_A + (PUENTE_B - PUENTE_A) * (i + 1) / 52.0, 0, z)
			p.y = perfil(p.x) + .09
			q.y = perfil(q.x) + .09
			var b := Basis.looking_at(q - p)
			for h: float in [1.02, .7, .4]:
				barras.append(Transform3D(b.scaled_local(Vector3(.05, .06 if h > 1.0 else .035, p.distance_to(q) + .02)), (p + q) / 2 + Vector3(0, h, 0)))
			barras.append(Transform3D(Basis().scaled(Vector3(.06, 1.02, .06)), p + Vector3(0, .51, 0)))
			if i % 2 == 0:
				var f := CollisionShape3D.new()
				var s := BoxShape3D.new()
				s.size = Vector3(.25, 1.5, p.distance_to(q) * 2.0 + .1)
				f.shape = s
				f.transform = Transform3D(b, q + Vector3(0, .3, 0))
				nivel.mobiliario.add_child(f)
		for k in 7:
			var fx := PUENTE_A + 14.0 + k * 29.6
			farolas.append(Transform3D(Basis(Vector3.UP, PI if l > 0 else 0.0) * Basis(Vector3.UP, PI), Vector3(fx, perfil(fx) + .05, PUENTE_Z + l * (ANCHO - .4))))
			nivel.farolas.append(Vector3(fx, perfil(fx) + 5.6, PUENTE_Z + l * (ANCHO - 1.9)))
	Recursos.multiplicar(self, metal, barras).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Recursos.repetir(nivel, "farola", farolas)


func _playa() -> void:
	var arena := Recursos.suelo("arena", Color(.52, .43, .29), {"girar": 1.0, "charcos": .15, "brillo_mojado": .1})
	nivel.suelos.append(arena)
	var xs := [ESTE, 769.0, 772.0, 778.0, 784.0, 790.0, 797.0, 806.0, 820.0, 840.0]
	for i in xs.size() - 1:
		var filas := []
		for k in 20:
			var z := FONDO - k * FONDO * 2 / 19.0
			filas.append([Vector3(xs[i + 1], terreno(Vector3(xs[i + 1], 0, 0)), z), Vector3(xs[i], terreno(Vector3(xs[i], 0, 0)), z)])
		_malla(filas, arena)
	_limite(solo_coches, Vector3(792.5, 0, -FONDO), Vector3(792.5, 0, FONDO))
	_limite(solo_barcos, Vector3(801.0, 0, -FONDO), Vector3(801.0, 0, FONDO))
	var rocas: Array[Transform3D] = []
	var r := RandomNumberGenerator.new()
	r.seed = 41
	for l: float in [-1.0, 1.0]:
		_limite(orilla, Vector3(ESTE, 0, l * FONDO), Vector3(812.0, 0, l * FONDO))
		for k in 9:
			rocas.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(.75, r.randf_range(2.2, 4.2), .6)), Vector3(769.0 + k * 5.4, -.45 - k * .05, l * (FONDO + r.randf_range(-1.0, 2.5)))))
	Recursos.repetir(self, "rocas", rocas)
	var sombras: Array[Transform3D] = []
	var tumbonas: Array[Transform3D] = []
	for k in 15:
		var z := -128.0 + k * 18.0 + r.randf_range(-3, 3)
		if absf(z - 8.0) < 7.0:
			continue
		var p := Vector3(r.randf_range(776.0, 783.0), .33, z)
		sombras.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU), p))
		nivel.mueble(p, Vector3(.2, 2, .2))
		for l: float in [-1.0, 1.0]:
			var t := Transform3D(Basis(Vector3.UP, -PI / 2 + PI + r.randf_range(-.12, .12)), p + Vector3(r.randf_range(-.2, .3), .02, l * 1.15))
			tumbonas.append(t)
			nivel.mueble(t.origin, Vector3(1.9, .5, .6))
	nivel.tumbonas = tumbonas
	Recursos.repetir_trozos(self, "sombrilla", sombras, 168.0, 180.0)
	Recursos.repetir_trozos(self, "tumbona", tumbonas, 168.0, 140.0)
	var torre := Recursos.modelo("socorrista")
	torre.position = Vector3(780, .33, 8)
	torre.rotation.y = -PI / 2
	add_child(torre)
	nivel.obstaculo(torre.position, 3.0, 2.8, 4.0, false, 0.0)
	var aro := Recursos.modelo("salvavidas")
	aro.position = Vector3(781.6, 2.2, 8.9)
	aro.rotation.y = PI / 2
	add_child(aro)
	for z: float in [-60.0, 0.0, 60.0]:
		var b := Recursos.modelo("boya")
		b.position = Vector3(868.0, -1.3, z)
		b.scale = Vector3.ONE * 1.6
		add_child(b)
		nivel.colision(Vector3(868.0, 0, z), Vector3(1.7, 7.0, 1.6))      # ni nadando ni navegando se atraviesa


func _pantalanes() -> void:
	var t: Array[Transform3D] = []
	for q: Array in PANTALANES:
		var d: Vector3 = q[1]
		var fuera := d.cross(Vector3.UP)
		for k in int(q[2] / 6.0):
			t.append(Transform3D(Basis.looking_at(-d), q[0] + d * (k * 6.0 + 3.0) + Vector3(0, ALTO_PANTALAN, 0)))
		for l: float in [-1.0, 1.0]:
			_limite(orilla, q[0] + fuera * l * 1.45, q[0] + d * q[2] + fuera * l * 1.45)
		_limite(orilla, q[0] + d * (q[2] + .15) - fuera * 1.4, q[0] + d * (q[2] + .15) + fuera * 1.4)
	Recursos.repetir(self, "pantalan", t)


func _escalas() -> void:
	var hierro := Recursos.malla_caja(Vector3.ONE, Recursos.color(Color(.5, .12, .06), .6))
	var t: Array[Transform3D] = []
	for e: Array in ESCALAS:
		var d: Vector3 = e[1]
		var lado: Vector3 = d.cross(Vector3.UP)
		var borde: Vector3 = e[0] + d * (1.6 if en_pantalan(e[0]) else 1.25)
		for l: float in [-.24, .24]:
			t.append(Transform3D(Basis().scaled(Vector3(.05, 2.0, .05)), borde + lado * l + Vector3(0, .1, 0)))
		for k in 5:
			t.append(Transform3D(Basis.looking_at(d).scaled_local(Vector3(.48, .04, .04)), borde + Vector3(0, .8 - k * .32, 0)))
		var agua: Vector3 = borde + d * .9
		var sale := nivel.poner_punto(Punto.crear("Subir por la escala", 2.6, 0.0, Color.TRANSPARENT), agua)
		sale.condicion = func() -> bool: return nivel.jugador.nada
		sale.usado.connect(func() -> void: nivel.jugador.trasladar(e[0]))
		var baja := nivel.poner_punto(Punto.crear("Tirarse al agua", 1.5, 0.0, Color.TRANSPARENT), e[0])
		baja.condicion = func() -> bool: return not nivel.jugador.nada and nivel.jugador.carga == null
		baja.usado.connect(func() -> void: nivel.jugador.trasladar(agua + d * 1.2 + Vector3(0, -1.0, 0)))
	Recursos.multiplicar(self, hierro, t)

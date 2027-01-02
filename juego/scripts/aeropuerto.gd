# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Aeropuerto extends Node3D
## Aeropuerto de Almudena, al sur de la ciudad: terminal, plataforma, pista sobre el mar, aeroclub y helipuertos.
## Aquí va también el mar que rodea el mapa, que solo se ve desde el aire.

const NORTE := 258.0
const SUR := 504.0
const OESTE := -256.0
const ESTE := 258.0
const PISTA_Z := 458.0
const PISTA_A := -236.0
const PISTA_B := 240.0
const MEDIA_PISTA := 14.0
const RODAJE_Z := 412.0
const ACCESO_X := 28.0          ## La calle de la ciudad que baja hasta la terminal.
const TERMINAL := Vector3(0, 0, 308)
const PUERTAS := [-40.0, 0.0, 40.0]      ## Posiciones de embarque.
const HANGARES := [Vector3(122, 0, 300), Vector3(152, 0, 300), Vector3(182, 0, 300)]
const HELIPUERTOS := [Vector3(220, 0, 300), Vector3(220, 0, 330), Vector3(220, 0, 360)]
const PLAZAS := [Vector3(118, 0, 338), Vector3(140, 0, 338), Vector3(162, 0, 338), Vector3(184, 0, 338)]
const TORRE := Vector3(84, 0, 330)
const ESCALA_REMOTA := Vector3(-120, 0, 352)
const TECHO_VUELO := 230.0
const CIELO := Rect2(-690, -430, 1675, 1130)     ## Espacio aéreo (x, z).

var nivel: Ciudad
var linea: AvionLinea
var _terminal: Node3D
var _forma_terminal: CollisionShape3D


## Estando dentro se quita el edificio macizo que se ve desde la calle.
func mostrar_terminal(si: bool) -> void:
	_terminal.visible = si
	_forma_terminal.disabled = not si


static func dentro(p: Vector3) -> bool:
	return p.x > OESTE and p.x < ESTE and p.z > NORTE + 1.0 and p.z < SUR


static func en_pista(p: Vector3) -> bool:
	return p.x > PISTA_A and p.x < PISTA_B and absf(p.z - PISTA_Z) < MEDIA_PISTA + 2.0


static func zona(p: Vector3) -> String:
	if not dentro(p):
		return ""
	return "Aeroclub" if p.x > 100.0 and p.z < 400.0 else "Aeropuerto de Almudena"


static func levantar(n: Ciudad, asfalto: Material) -> Aeropuerto:
	var a := Aeropuerto.new()
	a.nivel = n
	n.add_child(a)
	a._suelo(asfalto)
	a._pintura()
	a._edificios()
	a._vallas()
	a._mar()
	a._calzada()
	a._luces()
	return a


func _suelo(asfalto: Material) -> void:
	var fondo := SUR - NORTE
	nivel.caja(Vector3(1, -.6, NORTE + fondo / 2), Vector3(ESTE - OESTE, 1.2, fondo), Recursos.suelo("hierba", Color(.115, .15, .05), {"girar": 1.0, "roto": .3, "charcos": .4, "contraste": 1.6, "brillo_mojado": 0.0}, "tierra")).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hormigon := Recursos.suelo("asfalto", Color(.33, .325, .31), {"girar": 1.0, "charcos": .6}, "asfalto2")
	var pista := Recursos.suelo("asfalto", Color(.085, .087, .092), {"girar": 1.0, "roto": .12, "charcos": .7}, "asfalto2")
	for q: Array in [
		[Rect2(PISTA_A, PISTA_Z - MEDIA_PISTA, PISTA_B - PISTA_A, MEDIA_PISTA * 2), pista, .03],
		[Rect2(-232, RODAJE_Z - 8, 464, 16), pista, .03],
		[Rect2(-232, RODAJE_Z + 8, 18, PISTA_Z - MEDIA_PISTA - RODAJE_Z - 8), pista, .03],
		[Rect2(214, RODAJE_Z + 8, 18, PISTA_Z - MEDIA_PISTA - RODAJE_Z - 8), pista, .03],
		[Rect2(40, RODAJE_Z + 8, 18, PISTA_Z - MEDIA_PISTA - RODAJE_Z - 8), pista, .03],
		[Rect2(-170, 322, 400, RODAJE_Z - 8 - 322), hormigon, .03],
		[Rect2(104, 288, 126, 34), hormigon, .03],
		[Rect2(-70, NORTE, 156, 38), asfalto, .03],
	]:
		var r: Rect2 = q[0]
		var m := nivel.caja(Vector3(r.get_center().x, q[2] - .1, r.get_center().y), Vector3(r.size.x, .2, r.size.y), q[1])
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# acera de la terminal
	nivel.caja(Vector3(0, .0, 299), Vector3(92, .1, 5), Recursos.suelo("losa", Color(.4, .385, .36), {"charcos": .6})).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Rótulos y rayas: cada trazo es (x, z, ancho en x, ancho en z, giro).
func _pintura() -> void:
	var blanco: Array = []
	var amarillo: Array = []
	for k in 15:
		blanco.append([PISTA_A + 58.0 + k * 26.0, PISTA_Z, 14.0, .6, 0.0])
	for l: float in [-1.0, 1.0]:
		blanco.append([(PISTA_A + PISTA_B) / 2, PISTA_Z + l * (MEDIA_PISTA - .8), PISTA_B - PISTA_A - 6.0, .45, 0.0])
		for e: float in [-1.0, 1.0]:
			var x := PISTA_A + 12.0 if e < 0 else PISTA_B - 12.0
			for k in 5:
				blanco.append([x, PISTA_Z + l * (2.2 + k * 2.2), 12.0, 1.1, 0.0])
			blanco.append([x - e * 58.0, PISTA_Z + l * 4.5, 16.0, 2.2, 0.0])
	amarillo.append([0.0, RODAJE_Z, 446.0, .28, 0.0])
	for x: float in [-223.0, 49.0, 223.0]:
		amarillo.append([x, (RODAJE_Z + PISTA_Z - MEDIA_PISTA) / 2, .28, PISTA_Z - MEDIA_PISTA - RODAJE_Z, 0.0])
		for k in 2:
			amarillo.append([x, PISTA_Z - MEDIA_PISTA - 6.0 - k * .8, 17.0, .3, 0.0])
	for x: float in PUERTAS + [ESCALA_REMOTA.x]:
		amarillo.append([x, 370.0, .25, 70.0, 0.0])
		blanco.append([x, 334.0, 3.0, .3, 0.0])
	for p: Vector3 in PLAZAS:
		amarillo.append([p.x, p.z + 8.0, .2, 20.0, 0.0])
	for p: Vector3 in HELIPUERTOS:
		for l: float in [-1.0, 1.0]:
			blanco.append([p.x + l * 1.5, p.z, .7, 5.0, 0.0])
		blanco.append([p.x, p.z, 2.4, .7, 0.0])
		for k in 28:
			var a := TAU * k / 28.0
			amarillo.append([p.x + cos(a) * 6.6, p.z + sin(a) * 6.6, .35, 1.5, -a])
	# aparcamiento y vial de acceso
	for k in 13:
		blanco.append([-64.0 + k * 3.2, 279.0, .12, 5.0, 0.0])
		blanco.append([-64.0 + k * 3.2, 266.0, .12, 5.0, 0.0])
	for k in 5:
		blanco.append([ACCESO_X, NORTE + 3.0 + k * 5.5, .14, 2.2, 0.0])
	for par: Array in [[blanco, Color(.8, .8, .78)], [amarillo, Color(.78, .55, .06)]]:
		var m := StandardMaterial3D.new()
		m.albedo_color = par[1]
		m.roughness = .7
		var b := BoxMesh.new()
		b.size = Vector3.ONE
		b.material = m
		var t: Array[Transform3D] = []
		for q: Array in par[0]:
			t.append(Transform3D(Basis(Vector3.UP, q[4]).scaled_local(Vector3(q[2], .02, q[3])), Vector3(q[0], .03, q[1])))
		Recursos.multiplicar(self, b, t).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for e: float in [-1.0, 1.0]:
		_texto("09" if e < 0 else "27", Vector3(PISTA_A + 34.0 if e < 0 else PISTA_B - 34.0, .05, PISTA_Z), e * PI / 2, 9.0)


func _texto(t: String, p: Vector3, giro: float, alto: float, tumbado := true, c := Color(.8, .8, .78)) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.font_size = 128
	l.pixel_size = alto / 128.0
	l.modulate = c
	l.outline_size = 0
	l.shaded = tumbado
	l.double_sided = false
	l.position = p
	l.basis = Basis(Vector3.UP, giro) * (Basis(Vector3.RIGHT, -PI / 2) if tumbado else Basis())
	add_child(l)
	return l


func _pieza(nombre: String, p: Vector3, giro := 0.0, colores := {}, escala := Vector3.ONE) -> Node3D:
	var m := Recursos.modelo(nombre, colores)
	m.position = p
	m.basis = Basis(Vector3.UP, giro).scaled_local(escala)
	add_child(m)
	return m


func _edificios() -> void:
	_terminal = _pieza("terminal", TERMINAL, PI)
	_forma_terminal = nivel.obstaculo(TERMINAL, 86, 13.6, 9.2)
	for x: float in Terminal.ACCESOS:
		var d := {"q": TERMINAL, "clase": "cafeteria", "nombre": "Café Pista Sur", "tienda": TERMINAL + Vector3(x, 0, -9.6)}
		var q := nivel.poner_punto(Punto.crear("Entrar en la terminal", 2.6, 0.0, Color(.3, .7, 1)), d.tienda)
		q.condicion = func() -> bool: return nivel.dentro == null
		q.usado.connect(func() -> void: Interior.entrar(nivel, d, "terminal", d.tienda + Vector3(0, 0, -1)))
	var rot := Color(.95, .97, 1.0)
	_texto("AEROPUERTO DE ALMUDENA", TERMINAL + Vector3(0, 7.0, -7.1), PI, 1.5, false, rot)
	_texto("LLEGADAS", TERMINAL + Vector3(24, 3.75, -9.05), PI, .5, false, Color(1, .8, .25))
	_texto("SALIDAS", TERMINAL + Vector3(-24, 3.75, -9.05), PI, .5, false, Color(1, .8, .25))
	_pieza("torre_control", TORRE, PI)
	nivel.obstaculo(TORRE, 9, 7, 3.4)
	nivel.colision(TORRE + Vector3(0, 15, 0), Vector3(6, 30, 6))
	for k in HANGARES.size():
		var h: Vector3 = HANGARES[k]
		var c: Color = [Color(.5, .12, .08), Color(.08, .2, .38), Color(.1, .3, .2)][k]
		_pieza("hangar", h, PI, {"pintura": c})
		for l: float in [-1.0, 1.0]:
			nivel.obstaculo(h + Vector3(l * 11.2, 0, 0), .8, 18, 7, false, 0.0)
		nivel.obstaculo(h + Vector3(0, 0, -8.8), 22, .8, 9, false, 0.0)
		nivel.colision(h + Vector3(0, 8.6, 0), Vector3(20, 1.4, 18))
		nivel.bloques.append(Rect2(h.x - 11.5, h.z - 9, 23, 18))
		_texto(["AEROCLUB ALMUDENA", "TALLER DE VUELO", "HANGAR 3"][k], h + Vector3(0, 8.35, 9.18), 0.0, .8, false, Color(.95, .95, .9))
	for x: float in PUERTAS:
		_pieza("pasarela", Vector3(x - 3.85, 0, 319.0), PI, {}, Vector3(1, 1, 1.35))
		nivel.obstaculo(Vector3(x - 3.85, 0, 335.5), 3.2, 1.6, 6, false, 0.0)
		nivel.colision(Vector3(x - 3.85, 4.6, 328), Vector3(3.4, 3, 22))
	_pieza("manga", Vector3(64, 0, 434), -.44, {"pintura": Color(.85, .25, .03)})
	nivel.mueble(Vector3(64, 0, 434), Vector3(.3, 6, .3))


## Vallas del recinto. Se entra por el vial del aeropuerto; entre la terminal y el aeroclub queda paso libre.
func _vallas() -> void:
	var t: Array[Transform3D] = []
	var malla := StandardMaterial3D.new()
	malla.albedo_color = Color(.3, .32, .33)
	malla.metallic = .6
	malla.roughness = .5
	for s: Array in [[Vector3(OESTE, 0, NORTE + .4), Vector3(-71, 0, NORTE + .4)], [Vector3(87, 0, NORTE + .4), Vector3(ESTE - .6, 0, NORTE + .4)], [Vector3(OESTE + .4, 0, NORTE), Vector3(OESTE + .4, 0, SUR)], [Vector3(-71, 0, NORTE + .4), Vector3(-71, 0, 300)], [Vector3(-71, 0, 300), Vector3(-46, 0, 300)]]:
		var a: Vector3 = s[0]
		var b: Vector3 = s[1]
		var l := a.distance_to(b)
		var c := (a + b) / 2
		nivel.obstaculo(c, maxf(absf(b.x - a.x), .3), maxf(absf(b.z - a.z), .3), 2.6, false, 0.0)
		var g := Basis(Vector3.UP, 0.0 if a.z == b.z else PI / 2)
		for y: float in [.35, 1.25, 2.15]:
			t.append(Transform3D(g.scaled_local(Vector3(l, .05, .05)), c + Vector3(0, y, 0)))
		for k in int(l / 3.0) + 1:
			t.append(Transform3D(Basis().scaled(Vector3(.08, 2.4, .08)), a.lerp(b, minf(k * 3.0 / l, 1.0)) + Vector3(0, 1.2, 0)))
	var q := BoxMesh.new()
	q.material = malla
	Recursos.multiplicar(self, q, t).visibility_range_end = 260.0


## El mar alrededor de todo y el corte del terreno del valle, para quien mire desde arriba.
func _mar() -> void:
	var agua := ShaderMaterial.new()
	agua.shader = Clima.sombreador("agua")
	agua.set_shader_parameter("ruido", load("res://texturas/ruido.png"))
	var l := 1500.0
	for r: Rect2 in [Rect2(-800 - l, SUR - .2, 1058 + l - .15, l), Rect2(-800, 344, 800 + OESTE, SUR - 344 - .2), Rect2(-800 - l, -344 - l, l + 1, 848 + l),
			Rect2(-800, -344 - l, 800 + OESTE, l), Rect2(OESTE, -344 - l, ESTE - OESTE - .15, 344 + l - NORTE + .2), Rect2(ESTE - .15, -700 - l, 1700, l), Rect2(ESTE - .15, 700, 1700, l), Rect2(1664, -700, l, 1400)]:
		var m := MeshInstance3D.new()
		var p := PlaneMesh.new()
		p.size = r.size
		p.material = agua
		m.mesh = p
		m.position = Vector3(r.get_center().x, Costa.MAR, r.get_center().y)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
	var piedra := Recursos.tex(Color(.36, .355, .34), "revoco", 2.0)
	for q: Array in [[Vector3(1, -.33, SUR), Vector3(514, 1.0, .5)], [Vector3(ESTE, -.33, (NORTE + SUR) / 2), Vector3(.5, 1.0, SUR - NORTE)], [Vector3(OESTE, -.33, (344 + SUR) / 2), Vector3(.5, 1.0, SUR - 344)], [Vector3(1, -.33, -NORTE), Vector3(514, 1.0, .5)]]:
		nivel.caja(q[0], q[1], piedra)
	nivel.costa._limite(nivel.costa.orilla, Vector3(ESTE, 0, NORTE), Vector3(ESTE, 0, SUR))
	nivel.costa._limite(nivel.costa.orilla, Vector3(OESTE, 0, SUR), Vector3(ESTE, 0, SUR))
	# faldón de roca bajo los bordes del valle
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var roca := Recursos.tex(Color(.27, .25, .225), "roca", 6.0) as StandardMaterial3D
	roca.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(roca)
	var borde: Array[Vector3] = []
	for k in 69:
		borde.append(Vector3(-256.0 - k * 8.0, 0, 343.9))
	for k in 87:
		borde.append(Vector3(-799.9, 0, 343.9 - k * 8.0))
	for k in 69:
		borde.append(Vector3(-799.9 + k * 8.0, 0, -343.9))
	for k in borde.size() - 1:
		var a := borde[k]
		var b := borde[k + 1]
		if a.distance_to(b) > 20.0:
			continue
		a.y = Campo.terreno(a) + .05
		b.y = Campo.terreno(b) + .05
		for v: Vector3 in [a, b, Vector3(b.x, -2, b.z), a, Vector3(b.x, -2, b.z), Vector3(a.x, -2, a.z)]:
			st.set_uv(Vector2(v.x + v.z, v.y) / 6.0)
			st.add_vertex(v)
	st.generate_normals()
	var f := MeshInstance3D.new()
	f.mesh = st.commit()
	add_child(f)


## Delante de la terminal: coches, palmeras, farolas y gente con prisa.
func _calzada() -> void:
	var postes: Array[Transform3D] = []
	for k in 6:
		var x := -60.0 + k * 27.0
		postes.append(Transform3D(Basis(), Vector3(x, 0, 292.5)))
		nivel.farolas.append(Vector3(x, 5.6, 291.0))
		nivel.mueble(Vector3(x, 0, 292.5), Vector3(.36, 5, .36))
		if k < 5:
			nivel.palmeras.append(Transform3D(Basis(Vector3.UP, k * 2.3).scaled(Vector3.ONE * .95), Vector3(x + 13.5, 0, 294.0)))
			nivel.mueble(Vector3(x + 13.5, 0, 294.0), Vector3(.5, 3, .5))
	for k in 5:
		var x := 112.0 + k * 27.0
		postes.append(Transform3D(Basis(Vector3.UP, PI), Vector3(x, 0, 290.5)))
		nivel.farolas.append(Vector3(x, 5.6, 292.0))
	Recursos.repetir_trozos(nivel, "farola", postes)
	for k in 9:
		if hash(k * 7 + 3) % 4 == 0:
			continue
		var c := Coche.crear(nivel, Vector3(-62.4 + k * 3.2 * 1.0 + (k / 5) * 6.4, 0, 279.0 if k % 2 else 266.0), 0.0 if k % 3 else PI, k * 5 + 2)
		c.add_to_group("aparcados")


func _luces() -> void:
	if not nivel.noche:
		return
	var b := SphereMesh.new()
	b.radius = .13
	b.height = .26
	b.radial_segments = 6
	b.rings = 3
	var blancas: Array[Transform3D] = []
	var azules: Array[Transform3D] = []
	var rojas: Array[Transform3D] = []
	for l: float in [-1.0, 1.0]:
		for k in 25:
			blancas.append(Transform3D(Basis(), Vector3(PISTA_A + 4 + k * 19.5, .2, PISTA_Z + l * (MEDIA_PISTA + .8))))
		for k in 24:
			azules.append(Transform3D(Basis(), Vector3(-230 + k * 20.0, .2, RODAJE_Z + l * 8.6)))
		for k in 7:
			rojas.append(Transform3D(Basis(), Vector3(PISTA_A if l < 0 else PISTA_B, .2, PISTA_Z - 12 + k * 4.0)))
	for p: Vector3 in HELIPUERTOS:
		for k in 8:
			azules.append(Transform3D(Basis(), p + Vector3(cos(k * TAU / 8) * 7.3, .12, sin(k * TAU / 8) * 7.3)))
	for q: Array in [[blancas, Color(1, .92, .75)], [azules, Color(.15, .35, 1)], [rojas, Color(1, .1, .06)]]:
		var m := b.duplicate() as SphereMesh
		m.material = Recursos.brillo(q[1], 3.5)
		Recursos.multiplicar(self, m, q[0]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Aparatos aparcados, avión de línea y personal. Se llama cuando el nivel ya tiene jugador.
func poblar() -> void:
	for k in 2:
		Aeronave.aparcar(nivel, "avion", Vector3(PUERTAS[k * 2], 0, 352.5), 0.0, [Color(.05, .16, .36), Color(.55, .1, .06)][k]).cerrado = "Está embarcando pasaje."
	Aeronave.aparcar(nivel, "avion", ESCALA_REMOTA, PI, Color(.06, .3, .28))
	Aeronave.aparcar(nivel, "avioneta", PLAZAS[0], PI, Color(.55, .06, .05))
	Aeronave.aparcar(nivel, "avioneta", PLAZAS[1], PI, Color(.06, .2, .45))
	Aeronave.aparcar(nivel, "avioneta", HANGARES[1] + Vector3(0, 0, -.5), PI, Color(.75, .5, .05))
	Aeronave.aparcar(nivel, "helicoptero", HELIPUERTOS[0], PI, Color(.55, .08, .05))
	Aeronave.aparcar(nivel, "helicoptero", HELIPUERTOS[1], PI, Color(.06, .1, .22), true)
	for t: String in Juego.aeronaves:
		entregar(t)
	linea = AvionLinea.new()
	linea.nivel = nivel
	add_child(linea)
	_mostrador()
	if nivel.noche:
		return
	var rutas := [[Vector3(-20, 0, 299), Vector3(22, 0, 299), Vector3(8, 0, 297)], [Vector3(30, 0, 298), Vector3(28, 0, 264), Vector3(-10, 0, 288)], [Vector3(-34, 0, 297), Vector3(-44, 0, 272), Vector3(-20, 0, 298)],
		[Vector3(112, 0, 326), Vector3(188, 0, 326)], [Vector3(206, 0, 316), Vector3(204, 0, 352)], [Vector3(150, 0, 314), Vector3(166, 0, 330), Vector3(128, 0, 328)], [Vector3(-8, 0, 340), Vector3(20, 0, 372), Vector3(-24, 0, 376)]]
	for k in rutas.size():
		var r: Array[Vector3] = []
		r.assign(rutas[k])
		var n := Npc.crear(nivel, "calle", r[0], 140 + k * 3)
		n.ruta = r
		n.i_ruta = 1
		n.vel = 1.3 + .1 * (k % 4)
		n.pausa_ruta = 2.0 + k
		n.vel_carrera = 4.6
		n.solo_cerca = true
		n.mente = Mente.new(n, k * 7 + 3)


## Deja en el aeroclub un aparato comprado.
func entregar(t: String) -> void:
	Aeronave.aparcar(nivel, t, PLAZAS[2] if t == "avioneta" else HELIPUERTOS[2], PI, Color(.9, .88, .8) if t == "avioneta" else Color(.04, .04, .045)).add_to_group("mio")


func _mostrador() -> void:
	var p: Vector3 = HANGARES[0] + Vector3(-6.5, 0, 3.5)
	_pieza("mesa", p, 0.0)
	nivel.mueble(p, Vector3(1.4, .9, .8))
	var n := Npc.crear(nivel, "civil", p + Vector3(0, 0, -1.3), 105)
	n.figura.rotation.y = PI
	n.quieto = true
	n.fijo = true
	n.solo_cerca = true
	var q := nivel.poner_punto(Punto.crear("Hablar con la instructora", 2.2, 0.0, Color.TRANSPARENT), p + Vector3(0, 0, .9))
	q.usado.connect(_vender)


const PRECIOS := {"avioneta": 1200, "helicoptero": 2200}


func _vender() -> void:
	await UI.decir("Instructora", "Aquí se vuela de día, de noche y sin preguntar mucho. ¿Qué te pongo?" if nivel.noche else "Despegar es fácil. Lo difícil es querer bajar. ¿Qué necesitas?")
	while is_inside_tree():
		var ops := ["Nada más", "¿Cómo se pilota esto?"]
		var que := ["", "clase"]
		for t: String in PRECIOS:
			if t not in Juego.aeronaves:
				ops.append("%s (%d €): te espera siempre aquí" % [{"avioneta": "Avioneta", "helicoptero": "Helicóptero"}[t], PRECIOS[t]])
				que.append(t)
		var i := await UI.elegir("Aeroclub Almudena · tienes %d €" % Juego.dinero, ops)
		if i <= 0 or not is_inside_tree():
			return
		if que[i] == "clase":
			await UI.decir("Instructora", "La avioneta: acelera por la pista y, cuando corra, sube. El helicóptero: espera a que el rotor coja vueltas y sube sin más. Y para bajar, despacio.")
			continue
		if Juego.dinero < PRECIOS[que[i]]:
			UI.aviso("No te llega el dinero.", true)
			return
		Juego.dinero -= PRECIOS[que[i]]
		Juego.aeronaves.append(que[i])
		Sonido.tocar("caja", -6.0)
		entregar(que[i])
		UI.aviso("Es tuyo. Te espera en el aeroclub.")

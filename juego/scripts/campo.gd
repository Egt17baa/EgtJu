# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Campo extends Node3D
## Parque de la Ribera y valle del Salto, al oeste de Nueva Almudena. El relieve lo calcula herramientas/crear_campo.py.

const ESTE := -258.0
const OESTE := -700.0            ## Hasta aquí se puede andar; la sierra sigue más allá.
const AGUA := .025
const TABLERO := 2.02            ## Puente de madera sobre el río.
static var d := {}
static var alturas := PackedFloat32Array()
static var no_pisable := PackedByteArray()
static var verde := PackedFloat32Array()
static var _nx := 0
static var _nz := 0
static var _mapa: ImageTexture

var nivel: Ciudad
var salpica: CPUParticles3D
var rumor := AudioStreamPlayer3D.new()
var rumor_rio := AudioStreamPlayer3D.new()


static func cargar() -> void:
	if not d.is_empty():
		return
	d = JSON.parse_string(FileAccess.get_file_as_string("res://datos/campo.json"))
	_nx = d.nx
	_nz = d.nz
	var b := FileAccess.get_file_as_bytes("res://datos/campo.bin")
	var n := _nx * _nz * 4
	var c := (_nx - 1) * (_nz - 1)
	alturas = b.slice(0, n).to_float32_array()
	no_pisable = b.slice(n, n + c)
	verde = b.slice(n + c).to_float32_array()


## Altura del terreno, sin contar el puente.
static func terreno(p: Vector3) -> float:
	if alturas.is_empty():
		cargar()
	var u := clampf((p.x - d.x0) / 2.0, 0.0, _nx - 1.001)
	var v := clampf((p.z - d.z0) / 2.0, 0.0, _nz - 1.001)
	var i := int(u)
	var j := int(v)
	u -= i
	v -= j
	var k := j * _nx + i
	return lerpf(lerpf(alturas[k], alturas[k + 1], u), lerpf(alturas[k + _nx], alturas[k + _nx + 1], u), v)


static func eje_puente(x: float) -> float:
	return 99.6 + (x + 452.0) * -.03


static func en_puente(p: Vector3) -> bool:
	return p.x > -454.0 and p.x < -422.0 and absf(p.z - eje_puente(p.x)) < 3.7


static func suelo(p: Vector3) -> float:
	if en_puente(p) and p.y > .2:
		return maxf(TABLERO, terreno(p))
	return terreno(p)


static func zona(p: Vector3) -> String:
	if p.x > -346.0:
		return "Parque de la Ribera"
	if p.distance_to(Vector3(-616, p.y, -70)) < 46.0:
		return "El Salto"
	if Vector2(p.x + 408, p.z - 196).length() < 62.0:
		return "La Laguna"
	if Vector2(p.x + 606, p.z - 186).length() < 50.0:
		return "Granja de los Olmos"
	return "Valle del Salto"


## Alturas y densidad de hierba como textura, para sembrar briznas sobre el relieve.
static func mapa() -> ImageTexture:
	if _mapa == null:
		cargar()
		var f := PackedFloat32Array()
		f.resize(alturas.size() * 2)
		for i in alturas.size():
			f[i * 2] = alturas[i]
			f[i * 2 + 1] = verde[i]
		_mapa = ImageTexture.create_from_image(Image.create_from_data(_nx, _nz, false, Image.FORMAT_RGF, f.to_byte_array()))
	return _mapa


static func levantar(n: Ciudad) -> Campo:
	cargar()
	var c := Campo.new()
	c.nivel = n
	n.add_child(c)
	c._relieve()
	c._agua()
	c._cascada()
	c._carretera()
	c._puente()
	c._arbolado()
	c._parque()
	c._granja()
	return c


func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[2] if a.size() > 2 else 0.0, a[1])


func _relieve() -> void:
	var m := ShaderMaterial.new()
	m.shader = Clima.sombreador("terreno")
	m.set_shader_parameter("ruido", load("res://texturas/ruido.png"))
	for q: Array in [["prado", "hierba", Color(.13, .175, .055)], ["hojas", "hojarasca", Color(.15, .125, .07)], ["tierra", "tierra", Color(.25, .19, .125)], ["cantos", "cantos", Color(.27, .25, .215)], ["roca", "roca", Color(.27, .25, .225)]]:
		var k: Array = Recursos.MEDIAS[q[1]]
		m.set_shader_parameter(q[0], load("res://texturas/%s_c.jpg" % q[1]))
		if q[0] in ["prado", "cantos", "roca"]:
			m.set_shader_parameter(q[0] + "_n", load("res://texturas/%s_n.jpg" % q[1]))
		m.set_shader_parameter("t_" + q[0], Vector3(q[2].r / pow(k[0], 2.2), q[2].g / pow(k[1], 2.2), q[2].b / pow(k[2], 2.2)))
	var malla: Node3D = load("res://modelos/campo.glb").instantiate()
	for t: MeshInstance3D in malla.find_children("*", "MeshInstance3D", true, false):
		t.material_override = m
	add_child(malla)
	# para la cámara y la vista de la gente; los pies leen la altura directamente
	var s := HeightMapShape3D.new()
	s.map_width = _nx
	s.map_depth = _nz
	var media := alturas.duplicate()
	for i in media.size():
		media[i] *= .5
	s.map_data = media
	var f := CollisionShape3D.new()
	f.shape = s
	var b := StaticBody3D.new()
	b.collision_layer = 128
	b.collision_mask = 0
	b.add_child(f)
	b.position = Vector3(d.x0 + _nx - 1, 0, d.z0 + _nz - 1)
	b.scale = Vector3.ONE * 2.0
	add_child(b)
	var ancho := _nx - 1
	for i in no_pisable.size():
		if no_pisable[i]:
			var c := Vector2i(int(d.x0 / 2.0) + i % ancho, int(d.z0 / 2.0) + i / ancho)
			if nivel.rejilla.is_in_boundsv(c):
				nivel.rejilla.set_point_solid(c)


func _agua() -> void:
	var agua := ShaderMaterial.new()
	agua.shader = Clima.sombreador("agua")
	agua.set_shader_parameter("ruido", load("res://texturas/ruido.png"))
	agua.set_shader_parameter("calma", .45)
	agua.set_shader_parameter("verdor", 1.0)
	for r: Rect2 in [Rect2(-322, -116, 46, 36), Rect2(-640, -110, 290, 450)]:
		var m := MeshInstance3D.new()
		var p := PlaneMesh.new()
		p.size = r.size
		p.material = agua
		m.mesh = p
		m.position = Vector3(r.get_center().x, AGUA, r.get_center().y)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)


func _tira(filas: Array, mat: Material) -> void:
	# cada fila: izquierda, derecha, metros recorridos, espuma
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var n := 6
	for i in filas.size() - 1:
		for k in n:
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var f: Array = filas[i + q.x]
				var u := float(k + q.y) / n
				var ancho: float = (f[0] as Vector3).distance_to(f[1])
				st.set_uv(Vector2(u * ancho, f[2]))
				st.set_color(Color(f[3], minf(u, 1.0 - u) * 2.0, 0))
				st.add_vertex((f[0] as Vector3).lerp(f[1], u) + (f[4] as Vector3) * sin(u * PI))
	st.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)


func _cascada() -> void:
	var cima: float = d.cima
	var corre := ShaderMaterial.new()
	corre.shader = Clima.sombreador("cascada")
	corre.set_shader_parameter("ruido", load("res://texturas/ruido.png"))
	var cae := corre.duplicate() as ShaderMaterial
	corre.set_shader_parameter("rapidez", 2.2)
	corre.set_shader_parameter("cae", 0.0)
	cae.set_shader_parameter("rapidez", 9.0)
	# arroyo de arriba
	var filas := []
	var l := 0.0
	var alto: Array = d.alto
	for i in alto.size():
		var a := _v(alto[i])
		var b := _v(alto[mini(i + 1, alto.size() - 1)])
		var de := _v(alto[maxi(i - 1, 0)])
		var lado := (b - de).normalized().cross(Vector3.UP) * 5.0
		filas.append([a - lado + Vector3(0, cima - .15, 0), a + lado + Vector3(0, cima - .15, 0), l, .0 if i < alto.size() - 6 else .35, Vector3.ZERO])
		l += a.distance_to(b)
	_tira(filas, corre)
	# tres velos que se despegan de la pared a distintas distancias
	var labio := Vector3(d.salto[0], 0, d.salto[1])
	for v: Array in [[0.0, 5.0, 5.4, .55], [.9, 3.6, 3.9, .75], [-.5, 2.0, 2.6, .9]]:
		filas = []
		for i in 15:
			var t := i / 14.0
			var y := lerpf(cima - .15, -.3, t * t)
			var x: float = labio.x + 1.0 + v[0] + 9.5 * t - t * t * 1.0
			var w: float = lerpf(v[1], v[2], t) * .9
			filas.append([Vector3(x, y, labio.z + w), Vector3(x, y, labio.z - w), t * t * cima, v[3] * lerpf(.7, 1.0, t), Vector3(.5 + v[0] * .3, 0, 0)])
		_tira(filas, cae)
	var cortados: Array[Transform3D] = []
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for k in 30:
		var z: float = labio.z + (r.randf_range(7.5, 44.0)) * (1.0 if k % 2 else -1.0)
		var x := labio.x + r.randf_range(-1.0, 7.0)
		var y := terreno(Vector3(x, 0, z))
		if y > 20.0:
			continue
		if y > 7.0:
			continue
		cortados.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(1, 3.2, 1) * r.randf_range(.5, 1.0)), Vector3(x + 3.0, y - .5, z)))
	Recursos.repetir(self, "rocas", cortados)
	if not (UI.automatico and DisplayServer.get_name() == "headless"):
		salpica = CPUParticles3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(5, 5)
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true      # sin esto, las que aún no han salido se ven como un disco negro
		m.vertex_color_use_as_albedo = true
		var bruma := GradientTexture2D.new()
		bruma.fill = GradientTexture2D.FILL_RADIAL
		bruma.fill_from = Vector2(.5, .5)
		bruma.fill_to = Vector2(.5, .0)
		bruma.width = 64
		bruma.height = 64
		bruma.gradient = Gradient.new()
		bruma.gradient.colors = PackedColorArray([Color(1, 1, 1, .55), Color(1, 1, 1, .2), Color(1, 1, 1, 0)])
		bruma.gradient.offsets = PackedFloat32Array([0, .5, 1])
		m.albedo_texture = bruma
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		q.material = m
		salpica.mesh = q
		salpica.amount = 42
		salpica.lifetime = 3.2
		salpica.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		salpica.emission_box_extents = Vector3(1.5, .2, 5.0)
		salpica.direction = Vector3(.5, 1, 0)
		salpica.spread = 40.0
		salpica.gravity = Vector3(.3, -.5, 0)
		salpica.initial_velocity_min = 1.0
		salpica.initial_velocity_max = 3.4
		salpica.angle_max = 360.0
		salpica.scale_amount_min = .6
		salpica.scale_amount_max = 1.7
		var g := Gradient.new()
		var b := .12 if nivel.noche else 1.0
		g.colors = PackedColorArray([Color(b, b, b, 0), Color(.9 * b, .95 * b, b, .2), Color(.9 * b, .95 * b, b, 0)])
		g.offsets = PackedFloat32Array([0, .25, 1])
		salpica.color_ramp = g
		salpica.position = Vector3(labio.x + 9.5, .6, labio.z)
		add_child(salpica)
	for par: Array in [[rumor, Vector3(labio.x + 9, 4, labio.z), 26.0, 190.0, 1.0], [rumor_rio, Vector3.ZERO, 5.0, 40.0, .8]]:
		par[0].stream = Sonido.pista("cascada", true)
		par[0].position = par[1]
		par[0].unit_size = par[2]
		par[0].max_distance = par[3]
		par[0].pitch_scale = par[4]
		par[0].volume_db = -4.0
		add_child(par[0])


func _carretera() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(Recursos.suelo("asfalto", Color(.125, .128, .135), {"roto": .35}, "asfalto2"))
	var c: Array = d.carretera
	var filas := []
	for i in c.size():
		var p := _v(c[i])
		var lado := (_v(c[mini(i + 1, c.size() - 1)]) - _v(c[maxi(i - 1, 0)])).slide(Vector3.UP).normalized().cross(Vector3.UP)
		var f: Array[Vector3] = []
		for k in 5:
			var q := p + lado * (k - 2.0) * 1.6
			q.y = terreno(q) + .07 - absf(k - 2.0) * .012
			f.append(q)
		filas.append(f)
	for i in filas.size() - 1:
		if en_puente(filas[i][2]) and en_puente(filas[i + 1][2]):
			continue
		for k in 4:
			for q: Vector3 in [filas[i][k], filas[i + 1][k + 1], filas[i + 1][k], filas[i][k], filas[i][k + 1], filas[i + 1][k + 1]]:
				st.set_uv(Vector2(q.x, q.z))
				st.add_vertex(q)
	st.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)


func _puente() -> void:
	var madera := Recursos.tex(Color(.30, .2, .12), "madera", 1.5)
	var tabla := Recursos.malla_caja(Vector3(.46, .09, 7.2), madera)
	var t: Array[Transform3D] = []
	var palos: Array[Transform3D] = []
	for k in 68:
		var x := -454.5 + k * .48 + .24
		t.append(Transform3D(Basis(), Vector3(x, TABLERO - .045, eje_puente(x))))
	for l: float in [-1.0, 1.0]:
		for k in 12:
			var x := -454.0 + k * 2.9
			palos.append(Transform3D(Basis().scaled(Vector3(.16, 1.25, .16)), Vector3(x, TABLERO + .55, eje_puente(x) + l * 3.5)))
		for h: float in [.55, 1.05]:
			palos.append(Transform3D(Basis(Vector3.UP, atan2(.03, 1.0)).scaled_local(Vector3(32.4, .12, .09)), Vector3(-438, TABLERO + h, eje_puente(-438) + l * 3.5)))
		palos.append(Transform3D(Basis(Vector3.UP, atan2(.03, 1.0)).scaled_local(Vector3(32.4, .4, .3)), Vector3(-438, TABLERO - .3, eje_puente(-438) + l * 2.6)))
		nivel.mueble(Vector3(-438, 2.0, eje_puente(-438) + l * 3.75), Vector3(32, 1.6, .3), atan2(.03, 1.0))
		for x: float in [-446.0, -430.0]:
			palos.append(Transform3D(Basis().scaled(Vector3(.45, 5.0, .45)), Vector3(x, -.7, eje_puente(x) + l * 2.6)))
	Recursos.multiplicar(self, tabla, t)
	Recursos.multiplicar(self, Recursos.malla_caja(Vector3.ONE, madera), palos)
	nivel.rejilla.fill_solid_region(Rect2i(-227, 48, 17, 4), false)


func _copias(lista: Array, baja := 0.0, escala := 1.0) -> Array[Transform3D]:
	var t: Array[Transform3D] = []
	for a: Array in lista:
		t.append(Transform3D(Basis(Vector3.UP, a[4]).scaled(Vector3.ONE * a[3] * escala), Vector3(a[0], a[2] - baja, a[1])))
	return t


func _arbolado() -> void:
	Recursos.repetir_trozos(self, "arbol", _copias(d.arboles), 96.0)
	var piedras: Array[Transform3D] = []
	for t in _copias(d.rocas, .35, .34):
		piedras.append(t.scaled_local(Vector3(1, 4.5, 1)))
	Recursos.repetir_trozos(self, "rocas", piedras, 168.0)
	Recursos.repetir_trozos(self, "tronco_caido", _copias(d.troncos, -.05, 1.3), 300.0)
	for a: Array in (d.arboles as Array) + (d.rocas as Array):
		if a[0] > OESTE and absf(a[1]) < 258.0:
			nivel.mueble(Vector3(a[0], a[2], a[1]), Vector3(.55, 2.4, .55))


func _parque() -> void:
	var bancos: Array[Transform3D] = []
	var farolas: Array[Transform3D] = []
	for c: Array in d.paseos:
		for i in range(3, c.size() - 2, 5):
			var p := _v(c[i])
			var dir := (_v(c[i + 1]) - _v(c[i - 1]))
			dir.y = 0.0
			var lado := dir.normalized().cross(Vector3.UP)
			if i % 2:
				var q := p + lado * 2.6
				q.y = terreno(q)
				bancos.append(Transform3D(Basis.looking_at(lado), q))
				nivel.mueble(q, Vector3(1.2, .9, .5), atan2(lado.x, lado.z))
			else:
				var q := p - lado * 2.5
				q.y = terreno(q)
				farolas.append(Transform3D(Basis.looking_at(-lado), q))
				nivel.farolas.append(q + lado * 1.5 + Vector3(0, 5.6, 0))
				nivel.mueble(q, Vector3(.36, 4, .36))
	Recursos.repetir_trozos(self, "banco", bancos, 168.0, 120.0)
	Recursos.repetir_trozos(self, "farola", farolas)
	var mesas: Array[Transform3D] = []
	for p: Vector3 in [Vector3(-268, 0, -116), Vector3(-284, 0, -60), Vector3(-310, 0, -184), Vector3(-280, 0, 20), Vector3(-588, 0, -40), Vector3(-376, 0, 176), Vector3(-372, 0, 184)]:
		p.y = terreno(p)
		mesas.append(Transform3D(Basis(Vector3.UP, p.x), p))
		nivel.obstaculo(p, 2.0, 2.0, 1.0 + p.y, false, 0.0)
	Recursos.repetir(self, "merendero", mesas)


func _granja() -> void:
	var y: float = d.granja
	for q: Array in [["casa", Vector3(-616, y, 196), 10.0, 8.0, 3.4], ["granero", Vector3(-598, y, 198), 9.0, 12.0, 6.0]]:
		var m := Recursos.modelo(q[0])
		m.position = q[1]
		add_child(m)
		nivel.obstaculo(q[1], q[2], q[3], q[4] + y * 2.0)
	var surcos: Array[Transform3D] = []
	var plantas: Array[Transform3D] = []
	for k in 7:
		surcos.append(Transform3D(Basis().scaled(Vector3(14, .22, .8)), Vector3(-608, y + .05, 168 + k * 1.9)))
		for i in 11:
			plantas.append(Transform3D(Basis(Vector3.UP, i * 2.1 + k).scaled(Vector3.ONE * (.8 + .1 * (i % 4))), Vector3(-614.3 + i * 1.25, y + .14, 168 + k * 1.9)))
	Recursos.multiplicar(self, Recursos.malla_caja(Vector3.ONE, Recursos.tex(Color(.2, .13, .08), "tierra", 1.5, 1.0)), surcos)
	Recursos.repetir(self, "planta", plantas, [] as Array[Color], "", 90.0)


## El rumor del río sigue al jugador por la orilla.
func _process(_dt: float) -> void:
	var j := nivel.jugador
	if j == null:
		return
	var p := j.global_position
	var cerca := p.x < -250.0
	if cerca != rumor.playing:
		if cerca:
			rumor.play()
			rumor_rio.play()
		else:
			rumor.stop()
			rumor_rio.stop()
	if salpica:
		salpica.emitting = p.x < -400.0
	if not cerca:
		return
	var mejor := Vector3.ZERO
	var dist := INF
	for q: Array in d.rio:
		var e := Vector2(q[0] - p.x, q[1] - p.z).length_squared()
		if e < dist:
			dist = e
			mejor = Vector3(q[0], .2, q[1])
	rumor_rio.position = mejor

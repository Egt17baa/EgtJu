# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Ciudad extends Nivel
## Nueva Almudena (9 x 9 manzanas) y, al otro lado del puente, Puerto Claro (5 x 5). Siempre iguales (semilla fija), con peatones y tráfico reciclados.

const N := 9
const PASO := 56.0
const MEDIO := 258.0
const LEJOS := 105.0           ## Más allá, peatones y tráfico se recolocan cerca del jugador.
const COMISARIA := Vector2i(3, 5)
const CASA := Vector2i(6, 6)
const PUERTO := Vector2i(8, 1)
const BOSQUE := Vector2i(0, 8)
const OBRA := Vector2i(1, 1)
const PARQUE := [Vector2i(4, 3), Vector2i(5, 3), Vector2i(4, 4), Vector2i(5, 4), Vector2i(15, 4)]
const COSTERA := Rect2i(13, 2, 5, 5)      ## Manzanas de Puerto Claro.
const BARRIOS := [["Ensanche Norte", "La Torre", "Puerto Gris"], ["Malasombra", "Gran Vía", "Almacenes"], ["El Pinar", "Las Letras", "Colina Sur"]]

var peatones: Array[Npc] = []
var trafico: Array[Coche] = []
var usados: Array[Coche] = []   ## Sacados del tráfico por el jugador.
var farolas: Array[Vector3] = []
var luces: Array[OmniLight3D] = []
var azar := RandomNumberGenerator.new()
var reloj := 0.0
const HORA := 1.0 / 50.0        ## Horas de la ciudad por segundo de juego: un turno son diez minutos.
var reloj_trafico := 0.0       ## Mueve todos los semáforos.
var _semaforos: ShaderMaterial
var palmeras: Array[Transform3D] = []
var tumbonas: Array[Transform3D] = []
var puertas: Array[Dictionary] = []       ## Comercios y portales: dónde están, qué hay dentro y qué altura tiene el edificio.
var costa: Costa
var campo: Campo
var aeropuerto: Aeropuerto
var ruta: Ruta
var p_tienda: Punto
var p_portal: Punto
var rotulo_tienda: Label3D
var rotulo_portal: Label3D
var _tienda := {}
var _portal := {}
static var _manzanas: Array[Vector2i] = []


static func todas() -> Array[Vector2i]:
	if _manzanas.is_empty():
		for i in N:
			for j in N:
				_manzanas.append(Vector2i(i, j))
		for i in COSTERA.size.x:
			for j in COSTERA.size.y:
				_manzanas.append(COSTERA.position + Vector2i(i, j))
	return _manzanas


static func existe(b: Vector2i) -> bool:
	return Rect2i(0, 0, N, N).has_point(b) or COSTERA.has_point(b)


static func hay_cruce(n: Vector2i) -> bool:
	return Rect2i(0, 0, N + 1, N + 1).has_point(n) or Rect2i(COSTERA.position, COSTERA.size + Vector2i.ONE).has_point(n)


const CABEZA_A := Vector2i(9, 5)           ## Cruces que une el puente.
const CABEZA_B := Vector2i(13, 5)
const NINGUNO := Vector2i(-99, -99)


## Cruce al que se llega desde [param n] yendo hacia [param d], o NINGUNO.
static func vecino(n: Vector2i, d: Vector2i) -> Vector2i:
	if n == CABEZA_A and d == Vector2i(1, 0):
		return CABEZA_B
	if n == CABEZA_B and d == Vector2i(-1, 0):
		return CABEZA_A
	return n + d if hay_cruce(n + d) else NINGUNO


static func costera(p: Vector3) -> bool:
	return p.x > (Costa.PUENTE_A + Costa.PUENTE_B) / 2


static func centro(b: Vector2i) -> Vector3:
	return Vector3((b.x - 4) * PASO, 0, (b.y - 4) * PASO)


static func manzana(p: Vector3) -> Vector2i:
	return ajustar(Vector2i(roundi(p.x / PASO) + 4, roundi(p.z / PASO) + 4), costera(p))


## Manzana válida más próxima dentro de la misma ciudad.
static func ajustar(b: Vector2i, otra := false) -> Vector2i:
	if otra:
		return b.clamp(COSTERA.position, COSTERA.end - Vector2i.ONE)
	return b.clamp(Vector2i.ZERO, Vector2i(N - 1, N - 1))


static func barrio(p: Vector3) -> String:
	var z := Aeropuerto.zona(p)
	if z == "":
		z = Campo.zona(p) if p.x < Campo.ESTE - 2.0 else Costa.zona(p)
	if z:
		return z
	var b := manzana(p)
	if costera(p):
		return "La Marina" if b.y >= 5 else ("Paseo del Mar" if b.x >= 16 else "El Faro")
	return BARRIOS[b.y / 3][b.x / 3]


func acera(b: Vector2i, r := 19.6) -> Array[Vector3]:
	var c := centro(b)
	return [c + Vector3(-r, 0, -r), c + Vector3(r, 0, -r), c + Vector3(r, 0, r), c + Vector3(-r, 0, r)]


func calzada(b: Vector2i) -> Array[Vector3]:
	var c := centro(b)
	return [c + Vector3(-25, 0, 19), c + Vector3(-25, 0, -19), c + Vector3(-19, 0, -25), c + Vector3(19, 0, -25),
		c + Vector3(25, 0, -19), c + Vector3(25, 0, 19), c + Vector3(19, 0, 25), c + Vector3(-19, 0, 25)]


func suelo(p: Vector3) -> float:
	if absf(p.z) > MEDIO:
		if p.x < Campo.ESTE and absf(p.z) > 344.0:
			return -9.0
		if p.x >= Campo.ESTE and p.x <= MEDIO:
			return 0.0 if p.z > 0.0 and p.z < Aeropuerto.SUR else -9.0
	if p.x < -800.0:
		return -9.0
	return Campo.suelo(p) if p.x < Campo.ESTE else Costa.suelo(p)


func altura(p: Vector3) -> float:
	if p.x < Campo.ESTE or (p.z > MEDIO and p.x < MEDIO):
		return 0.0
	if Costa.en_puente(p):
		return .09 if absf(p.z - Costa.PUENTE_Z) > 6.0 else 0.0
	if p.x > MEDIO and (p.x < Costa.PUENTE_B or p.x > Costa.ESTE or absf(p.z) > Costa.FONDO):
		return 0.0
	var x := absf(fposmod(p.x + PASO / 2, PASO) - PASO / 2)
	var z := absf(fposmod(p.z + PASO / 2, PASO) - PASO / 2)
	return 0.07 if maxf(x, z) < 22.0 else 0.0


const MUELLE := MEDIO - .15         ## Línea del bordillo que da al agua, al este de la ciudad.


## Zanja de cimentación con su encofrado, sacos y montón de áridos.
func _encofrado(c: Vector3) -> void:
	var tabla := Recursos.color(Color(.42, .29, .16), .9)
	for l: float in [-1.0, 1.0]:
		caja(c + Vector3(l * .5, .2, 0), Vector3(.04, .40, 1.90), tabla)
		caja(c + Vector3(0, .2, l * .93), Vector3(1.0, .40, .04), tabla)
		for k: float in [-.7, 0.0, .7]:
			caja(c + Vector3(l * .55, .16, k), Vector3(.05, .5, .06), tabla)
	caja(c + Vector3(0, .01, 0), Vector3(.98, .02, 1.84), Recursos.color(Color(.09, .085, .08), .95))
	mueble(c, Vector3(1.0, .5, 1.7))
	for k: Array in [[-1.75, .0, -.55, .4], [-1.8, .0, .15, 1.9], [-1.72, .17, -.2, .9]]:
		var s := Recursos.modelo("cemento")
		s.position = c + Vector3(k[0], k[1], k[2])
		s.rotation.y = k[3]
		add_child(s)


func _darsena() -> void:
	var noray := Node3D.new()
	add_child(noray)
	for k in 9:
		for d: Array in [[.13, .15, .34, .17], [.21, .21, .07, .37]]:
			var c := MeshInstance3D.new()
			var q := CylinderMesh.new()
			q.top_radius = d[0]
			q.bottom_radius = d[1]
			q.height = d[2]
			q.material = Recursos.color(Color(.05, .05, .055), .45)
			c.mesh = q
			c.position = Vector3(MUELLE, .17 + d[3] - .0, centro(PUERTO).z - 22 + k * 5.5)
			noray.add_child(c)


## [param tiempo]: estado inicial del clima; vacío, al azar.
func construir(de_noche: bool, tiempo := "") -> void:
	ambientar(de_noche, 0.005 if de_noche else 0.0009)
	preparar(-Campo.OESTE, MEDIO, Costa.FIN, Aeropuerto.SUR)
	azar.seed = 2025
	var asfalto := Recursos.suelo("asfalto", Color(.125, .128, .135), {"via": 1.0, "girar": 1.0, "roto": .2}, "asfalto2")
	var contacto := .55 if RenderingServer.get_current_rendering_method() == "mobile" else .35
	var losa := Recursos.suelo("losa", Color(.38, .365, .34), {"charcos": .85, "zocalo": contacto})
	var losa_lisa := Recursos.suelo("losa", Color(.38, .365, .34), {"charcos": .85})
	var cesped := Recursos.suelo("hierba", Color(.095, .15, .042), {"girar": 1.0, "roto": .25, "charcos": .6, "contraste": 1.7, "brillo_mojado": 0.0}, "tierra")
	caja(Vector3(0, -.25, 0), Vector3(MEDIO * 2, .5, MEDIO * 2), asfalto).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	suelos = [asfalto, cesped]
	costa = Costa.levantar(self, asfalto, losa)
	campo = Campo.levantar(self)
	ruta = Ruta.new(self)
	aeropuerto = Aeropuerto.levantar(self, asfalto)
	_darsena()
	var ed := {}
	var arboles: Array[Transform3D] = []
	var postes: Array[Transform3D] = []
	var bancos: Array[Transform3D] = []
	var basura: Array[Transform3D] = []
	var cajas: Array[Transform3D] = []
	var tintes := {}
	var fino := {}
	var tintes_fino := {}
	var rotulos := {}
	var calle := {"semaforo": [] as Array[Transform3D], "parada": [] as Array[Transform3D], "hidrante": [] as Array[Transform3D], "papelera": [] as Array[Transform3D],
		"armario": [] as Array[Transform3D], "basura": [] as Array[Transform3D], "alcantarilla": [] as Array[Transform3D], "jardinera": [] as Array[Transform3D], "terraza": [] as Array[Transform3D], "pizarra": [] as Array[Transform3D],
		"fruta": [] as Array[Transform3D], "carton": [] as Array[Transform3D], "barrera": [] as Array[Transform3D]}
	var matas: Array[Transform3D] = []
	var losas := {"losa": [] as Array[Transform3D], "lisa": [] as Array[Transform3D], "cesped": [] as Array[Transform3D]}
	for b in todas():
		var i := b.x
		var j := b.y
		var c := centro(b)
		var verde: bool = b in PARQUE or b == CASA or b == BOSQUE
		losas["cesped" if verde else ("lisa" if b in [COMISARIA, PUERTO, OBRA] else "losa")].append(Transform3D(Basis(), c + Vector3(0, .02, 0)))
		for k in 4:
			var g := k * PI / 2
			var q := c + Vector3(0, 0, -21.2).rotated(Vector3.UP, g) + Vector3(11, 0, 0).rotated(Vector3.UP, g)
			postes.append(Transform3D(Basis(Vector3.UP, g), q))
			farolas.append(q + Vector3(0, 5.6, -1.5).rotated(Vector3.UP, g))
			calle["semaforo"].append(Transform3D(Basis(Vector3.UP, g + PI / 2), c + Vector3(20.9, 0, -20.9).rotated(Vector3.UP, g)))
			mueble(q, Vector3(.36, 5, .36))
			mueble(c + Vector3(20.9, 0, -20.9).rotated(Vector3.UP, g), Vector3(.3, 4, .3))
			if azar.randf() < .3:
				mueble(c + Vector3(15, 0, -21.3).rotated(Vector3.UP, g), Vector3(.4, .8, .4))
				calle["hidrante"].append(Transform3D(Basis(), c + Vector3(15, 0, -21.3).rotated(Vector3.UP, g)))
			if azar.randf() < .5:
				mueble(c + Vector3(7.5, 0, -21).rotated(Vector3.UP, g), Vector3(.55, .95, .55))
				calle["papelera"].append(Transform3D(Basis(), c + Vector3(7.5, 0, -21).rotated(Vector3.UP, g)))
			# decorado con sorteo propio: no altera el reparto de lo que sí afecta al juego
			var d := RandomNumberGenerator.new()
			d.seed = hash(Vector3i(i, j, k))
			var gb := Basis(Vector3.UP, g)
			calle["alcantarilla"].append(Transform3D(gb, c + Vector3(d.randf_range(-12, 12), -.045, -25.0).rotated(Vector3.UP, g)))
			if not verde and b != COMISARIA:
				if d.randf() < .35:
					mueble(c + Vector3(-3.1, .07, -17.35).rotated(Vector3.UP, g), Vector3(.9, 1.3, .5), g)
					calle["armario"].append(Transform3D(gb, c + Vector3(-3.1, .07, -17.35).rotated(Vector3.UP, g)))
				if d.randf() < .6:
					for m in d.randi_range(2, 5):
						calle["basura"].append(Transform3D(Basis(Vector3.UP, d.randf() * TAU).scaled(Vector3.ONE * d.randf_range(.9, 1.3)), c + Vector3(6.2 + m * .5, .07, -20.9 + d.randf_range(-.25, .25)).rotated(Vector3.UP, g)))
			if not verde and b not in [COMISARIA, PUERTO, OBRA]:
				_vestir_acera(calle, matas, c, g, d)
			elif b == OBRA:
				for x: float in [-15, -12.5, -8, -5.5, 5.5, 8, 12.5, 15]:
					var v := c + Vector3(x, .07, -18.2).rotated(Vector3.UP, g)
					calle["barrera"].append(Transform3D(gb * Basis(Vector3.UP, d.randf_range(-.06, .06)), v))
					mueble(v, Vector3(1.6, 1.1, .5), g)
			if not verde and azar.randf() < .7:
				mueble(c + Vector3(-6, 0, -20.9).rotated(Vector3.UP, g), Vector3(.45, 3, .45))
				arboles.append(Transform3D(Basis(Vector3.UP, azar.randf() * TAU).scaled(Vector3.ONE * azar.randf_range(.8, 1.1)), c + Vector3(-6, 0, -20.9).rotated(Vector3.UP, g)))
			if azar.randf() < .4:
				mueble(c + Vector3(3, 0, -20.6).rotated(Vector3.UP, g), Vector3(1.2, .9, .5), g)
				bancos.append(Transform3D(Basis(Vector3.UP, g + PI), c + Vector3(3, 0, -20.6).rotated(Vector3.UP, g)))
		if (i * 3 + j * 5) % 4 == 0 and not verde:
			var pp := c + Vector3(-14, 0, 20.2)
			calle["parada"].append(Transform3D(Basis(Vector3.UP, PI), pp))
			obstaculo(pp, 4.0, 1.2, 2.4, false, 0.0)
		if b == COMISARIA:
			_edificio("comisaria", c, 30, 18, 9)
		elif b == CASA:
			_edificio("casa", c + Vector3(0, 0, 2), 10, 8, 3.2)
			for k in 9:
				_arbol(arboles, c + Vector3((12 + azar.randf() * 4) * (1 if k % 2 else -1), 0, azar.randf_range(-15, 15)), azar)
		elif b in PARQUE or b == BOSQUE:
			for k in (34 if b == BOSQUE else 15):
				var q := c + Vector3(azar.randf_range(-16, 16), 0, azar.randf_range(-16, 16))
				if q.distance_to(c) > 5.0:
					_arbol(arboles, q, azar)
		elif b == PUERTO:
			for k in 8:
				var q := c + Vector3(-13.5 + 9 * (k % 4), 0, -11 if k < 4 else 9)
				var m := Recursos.modelo("carga", {"pintura": [Color(.5, .12, .06), Color(.08, .2, .35), Color(.45, .35, .1), Color(.12, .3, .22)][azar.randi() % 4]})
				m.position = q
				add_child(m)
				obstaculo(q, 2.5, 6.2, 2.6)
		elif b == OBRA:
			_encofrado(c + Vector3(0, .07, -.28))
			for k in 26:
				var q := c + Vector3(azar.randi_range(-7, 7) * 2 + 1, 0, azar.randi_range(-7, 7) * 2 + 1)
				if q.distance_to(c) > 6.0 and libre(q):
					cajas.append(Transform3D(Basis(Vector3.UP, 0).scaled(Vector3(1.8, 1.4, 1.8)), q))
					obstaculo(q, 1.1, 1.1, 1.4, false)
		else:
			var central := maxi(absi(i - 4), absi(j - 4))
			for k in 4:
				var q := c + Vector3(9.5 if k % 2 else -9.5, 0, 9.5 if k > 1 else -9.5)
				var tipos: Array = ["edificio_e", "edificio_c", "edificio_g", "edificio_f"] if central <= 2 else (["edificio_g", "edificio_f", "edificio_a", "edificio_d"] if central == 3 else ["edificio_a", "edificio_b", "edificio_b", "edificio_f"])
				var tipo: String = tipos[azar.randi() % 4]
				# troceado por distritos para que la GPU descarte lo que no se ve
				var clave := "%s/%d/%d" % [tipo, i / 3, j / 3]
				if not ed.has(clave):
					ed[clave] = [] as Array[Transform3D]
					tintes[clave] = [] as Array[Color]
				var alto := azar.randf_range(.96, 1.06)
				var tr := Transform3D(Basis(Vector3.UP, (azar.randi() % 4) * PI / 2).scaled(Vector3(1, alto, 1)), q)
				ed[clave].append(tr)
				var tinte := (Color.from_hsv(azar.randf_range(.04, .12), azar.randf_range(.0, .2), azar.randf_range(.7, 1.0)))
				tintes[clave].append(tinte)
				var cerca := "%s/%d/%d" % [tipo, i, j]
				if not fino.has(cerca):
					fino[cerca] = [] as Array[Transform3D]
					tintes_fino[cerca] = [] as Array[Color]
				fino[cerca].append(tr)
				tintes_fino[cerca].append(tinte)
				_rotulos(rotulos, q, c, tipo, alto)
				var forma := obstaculo(q, 15, 15, float(Interior.AZOTEA[tipo]) * alto, true, 0.0)   # sin margen: los callejones de 4 m son transitables
				_apuntar_puerta(b, k, q, c, tipo, alto, tr.basis.get_euler().y, forma)
				_remate(tipo, Transform3D(Basis(Vector3.UP, tr.basis.get_euler().y), q + Vector3.UP * float(Interior.AZOTEA[tipo]) * alto), alto)
			if azar.randf() < .7:
				var q := c + Vector3(1.25, 0, azar.randf_range(-12, 12))
				basura.append(Transform3D(Basis(Vector3.UP, PI / 2), q))
				obstaculo(q, 1.3, 2.2, 1.4, false, 0.0)
	for k: String in ed:
		Recursos.repetir(self, k.get_slice("/", 0), ed[k], tintes[k], "Base")
	for k: String in fino:
		Recursos.repetir(self, k.get_slice("/", 0), fino[k], tintes_fino[k], "Fino", 75.0 if OS.has_feature("mobile") else 130.0)
	for k in losas:
		var b := Recursos.malla_caja(Vector3(44, .1, 44), {"losa": losa, "lisa": losa_lisa, "cesped": cesped}[k])
		Recursos.multiplicar(self, b, losas[k]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Recursos.repetir_trozos(self, "arbol", arboles)
	Recursos.repetir_trozos(self, "farola", postes)
	Recursos.repetir_trozos(self, "banco", bancos)
	Recursos.repetir_trozos(self, "contenedor", basura)
	Recursos.repetir(self, "caja", cajas)
	var bordillo: Array[Transform3D] = []
	for b in todas():
		for k in 4:
			bordillo.append(Transform3D(Basis(Vector3.UP, k * PI / 2), centro(b) + Vector3(0, .02, -22.0).rotated(Vector3.UP, k * PI / 2)))
	Recursos.multiplicar(self, Recursos.malla_caja(Vector3(44.2, .13, .28), Recursos.tex(Color(.42, .41, .39), "revoco", 2.0)), bordillo).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k: String in calle:
		if k in ["terraza", "pizarra", "fruta", "carton", "jardinera", "barrera"]:
			Recursos.repetir_trozos(self, k, calle[k], 56.0, 75.0)
		else:
			Recursos.repetir_trozos(self, k, calle[k])
	_plantar(matas)
	_luces_semaforo(calle["semaforo"])
	_colgar_rotulos(rotulos)
	Clima.crear(self, tiempo)
	var verdes: Array[Vector3] = [centro(CASA), centro(BOSQUE)]
	for b: Vector2i in PARQUE:
		verdes.append(centro(b))
	clima.sembrar(verdes)
	_paseos(losa_lisa)
	_marcas()
	GranVia.cafe(self)      # solo esa cafetería se llama Café Lisboa
	_aparcados()
	_indicadores()
	_flota()
	for par: Array in [["palmera", 0], ["palmera2", 1]]:
		Recursos.repetir_trozos(self, par[0], palmeras.filter(func(t: Transform3D) -> bool: return int(absf(t.origin.z) + absf(t.origin.x)) % 2 == par[1]) as Array[Transform3D])
	if not noche:
		_paseantes()
	if noche:
		_charcos()
		for k in (4 if OS.has_feature("mobile") else 5):
			var l := OmniLight3D.new()
			l.light_color = Color(1, .68, .36)
			l.light_energy = 5.0
			l.omni_range = 15.0
			l.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(l)
			luces.append(l)
	azar.randomize()
	Sonido.poner_ambiente("ambiente_noche" if noche else "ambiente_dia")
	rincones = Rincones.new(self)
	add_child(rincones)


## Caminos del parque, con bancos y jardineras a los lados.
func _paseos(mat: Material) -> void:
	var tramos: Array[Transform3D] = []
	var bancos: Array[Transform3D] = []
	var plantas: Array[Transform3D] = []
	for b: Vector2i in PARQUE:
		var c := centro(b)
		for k in 2:
			tramos.append(Transform3D(Basis(Vector3.UP, k * PI / 2), c + Vector3(0, .026 + k * .002, 0)))
		for k in 4:
			var g := k * PI / 2
			var p := c + Vector3(2.5, .07, 8.0).rotated(Vector3.UP, g)
			bancos.append(Transform3D(Basis(Vector3.UP, g + PI / 2), p))
			mueble(p, Vector3(.5, .9, 1.2), g)
			p = c + Vector3(-2.3, .07, 6.0).rotated(Vector3.UP, g)
			plantas.append(Transform3D(Basis(Vector3.UP, g + PI / 2), p))
			mueble(p, Vector3(.5, .5, 1.3), g)
	Recursos.multiplicar(self, Recursos.malla_caja(Vector3(3.4, .1, 44), mat), tramos).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Recursos.repetir_trozos(self, "banco", bancos)
	Recursos.repetir_trozos(self, "jardinera", plantas)
	_plantar(plantas)


## Terrazas, carteles, fruta, cajas y jardineras delante de los comercios. Dejan libre el paso central de la acera.
func _vestir_acera(calle: Dictionary, matas: Array[Transform3D], c: Vector3, g: float, d: RandomNumberGenerator) -> void:
	var gb := Basis(Vector3.UP, g)
	var lado := 1.0 if d.randf() < .5 else -1.0
	var que := d.randf()
	if que < .38:
		for m in d.randi_range(2, 3):
			var p := c + Vector3(lado * (5.4 + m * 2.5), .07, -17.55).rotated(Vector3.UP, g)
			calle["terraza"].append(Transform3D(gb * Basis(Vector3.UP, PI / 2 + d.randf_range(-.08, .08)), p))
			mueble(p, Vector3(1.7, .8, .72), g)
		var v := c + Vector3(lado * 3.6, .07, -17.7).rotated(Vector3.UP, g)
		calle["pizarra"].append(Transform3D(gb * Basis(Vector3.UP, d.randf_range(-.4, .4)), v))
		mueble(v, Vector3(.8, 1.4, .6), g)
	elif que < .6:
		for m in 4:
			for h in (2 if m % 2 else 1):
				calle["fruta"].append(Transform3D(gb * Basis(Vector3.UP, d.randf_range(-.05, .05)), c + Vector3(lado * (6.0 + m * .55), .07 + h * .26, -17.35).rotated(Vector3.UP, g)))
		mueble(c + Vector3(lado * 6.8, .07, -17.35).rotated(Vector3.UP, g), Vector3(2.2, .6, .45), g)
	elif que < .78:
		for m in d.randi_range(2, 4):
			calle["carton"].append(Transform3D(Basis(Vector3.UP, d.randf() * TAU).scaled(Vector3.ONE * d.randf_range(.85, 1.2)), c + Vector3(lado * 9.0 + m * .55, .07, -17.45 + d.randf_range(-.1, .1)).rotated(Vector3.UP, g)))
	if d.randf() < .5:
		for m in 2:
			var p := c + Vector3(-10.2 - m * 2.1, .07, -21.1).rotated(Vector3.UP, g)
			calle["jardinera"].append(Transform3D(gb, p))
			matas.append(Transform3D(gb * Basis(Vector3.UP, PI * m), p))
			mueble(p, Vector3(1.3, .5, .5), g)


func _plantar(matas: Array[Transform3D]) -> void:
	var malla := Recursos.mata()
	var g := {}
	for t in matas:
		var k := manzana(t.origin)
		if not g.has(k):
			g[k] = [] as Array[Transform3D]
		g[k].append(t)
	for k: Vector2i in g:
		Recursos.multiplicar(self, malla, g[k]).visibility_range_end = 80.0


func _luces_semaforo(sitios: Array[Transform3D]) -> void:
	_semaforos = ShaderMaterial.new()
	_semaforos.shader = Clima.sombreador("semaforo")
	var q := QuadMesh.new()
	q.size = Vector2(.28, .9)
	q.material = _semaforos
	var t: Array[Transform3D] = []
	for s in sitios:
		t.append(s * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 3.9, -.345)))
	Recursos.multiplicar(self, q, t).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Segundo del ciclo (0 a 26) de un cruce: hasta 10 verde, hasta 12,5 ámbar y luego rojo. Igual que semaforo.gdshader.
func fase(nodo: Vector2i, eje_x: bool) -> float:
	return fposmod(reloj_trafico + posmod(nodo.x + nodo.y, 2) * 13.0 + (13.0 if eje_x else 0.0), 26.0)


static func cruce(nodo: Vector2i) -> Vector3:
	return Vector3((nodo.x - 4.5) * PASO, 0, (nodo.y - 4.5) * PASO)


## Siguiente cruce de un coche que deambula: línea de detención, giro y salida por su carril.
func tramo(c: Coche) -> void:
	var d := c.rumbo
	var ops: Array[Vector2i] = []
	var pesos := PackedFloat32Array()
	for o: Array in [[d, 3.0], [Vector2i(-d.y, d.x), 2.0], [Vector2i(d.y, -d.x), 1.0]]:
		if vecino(c.nodo, o[0]) != NINGUNO:
			ops.append(o[0])
			pesos.append(o[1])
	var e := ops[azar.rand_weighted(pesos)]
	var o := cruce(c.nodo)
	var v := Vector3(d.x, 0, d.y)
	var w := Vector3(e.x, 0, e.y)
	var der := Vector3(-v.z, 0, v.x)
	c.parada = o - v * 12.6 + der * 3.0
	c.parada_nodo = c.nodo
	c.parada_eje = d.x != 0
	c.ruta.append(c.parada)
	if e == -Vector2i(-d.y, d.x):
		c.ruta.append(o + der * 2.4 - v * 1.0)      # a la izquierda: primero entra en el cruce
	elif e != d:
		c.ruta.append(o - v * 8.2 + der * 3.1)
	c.ruta.append(o + w * 9.5 + Vector3(-w.z, 0, w.x) * 3.0)
	c.nodo = vecino(c.nodo, e)
	c.rumbo = e


## Cada edificio tiene un comercio en la fachada norte o sur y un portal en la este u oeste.
func _apuntar_puerta(b: Vector2i, k: int, q: Vector3, c: Vector3, tipo: String, alto: float, giro: float, forma: CollisionShape3D) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(b.x, b.y, 77 + k))
	var clase: String = "nautica" if k == 3 and b in [Vector2i(8, 5), Vector2i(14, 6)] else Interior.CLASES[r.randi() % Interior.CLASES.size()]
	var nombres: Array = Interior.NOMBRES[clase]
	puertas.append({"q": q, "c": c, "tipo": tipo, "alto": alto, "giro": giro, "forma": forma, "clase": clase, "nombre": nombres[r.randi() % nombres.size()],
		"tienda": q + Vector3(0, 0, signf(q.z - c.z) * 8.5), "portal": q + Vector3(signf(q.x - c.x) * 8.5, 0, 0)})


## Lo que sobresale de la azotea. En una capa propia: solo chocan con ello las aeronaves.
func _remate(tipo: String, en: Transform3D, alto: float) -> void:
	if _remates == null:
		_remates = StaticBody3D.new()
		_remates.collision_layer = Aeronave.REMATES
		_remates.collision_mask = 0
		add_child(_remates)
	var piezas := [[Vector3(-3.6, 1.3, 3.6), Vector3(2.7, 2.6, 2.7)], [Vector3(3, .9, 2), Vector3(2.4, 1.8, 2.4)], [Vector3(-4, .7, -3.6), Vector3(1.6, 1.4, 1.6)]]
	if tipo in Aeronave.CON_DEPOSITO:
		piezas.append([Vector3(4, 3.2, -4), Vector3(2.7, 6.4, 2.7)])
	elif tipo == "edificio_e":
		piezas = [[Vector3(0, Interior.REMATE * alto / 2, 0), Vector3(9, Interior.REMATE * alto, 9)]]      # la antena no cuenta: tan fina no se ve venir
	for p: Array in piezas:
		colision(en * (p[0] as Vector3), p[1], _remates).rotation.y = en.basis.get_euler().y


var _remates: StaticBody3D


## La puerta más cercana de cada tipo lleva el punto de interacción y su rótulo.
func _atender_puertas(pj: Vector3) -> void:
	if p_tienda == null:
		p_tienda = poner_punto(Punto.crear("", 1.9, 0.0, Color.TRANSPARENT), Vector3(0, -900, 0))
		p_tienda.prioridad = -1      # no le quita la acción a un punto de la misión
		p_tienda.usado.connect(func() -> void: Interior.entrar(self, _tienda, "local", _tienda.tienda + (_tienda.tienda - _tienda.q).normalized() * .9))
		p_portal = poner_punto(Punto.crear("Llamar al ascensor", 1.7, 0.0, Color.TRANSPARENT), Vector3(0, -900, 0))
		p_portal.prioridad = -1
		p_portal.usado.connect(_subir_edificio)
		rotulo_tienda = Label3D.new()
		rotulo_tienda.font_size = 84
		rotulo_tienda.pixel_size = .006
		rotulo_tienda.outline_size = 14
		rotulo_tienda.shaded = false
		p_tienda.add_child(rotulo_tienda)
		rotulo_portal = Label3D.new()
		rotulo_portal.text = "PORTAL"
		rotulo_portal.font_size = 52
		rotulo_portal.pixel_size = .005
		rotulo_portal.outline_size = 12
		rotulo_portal.shaded = false
		rotulo_portal.modulate = Color(1, .95, .8)
		p_portal.add_child(rotulo_portal)
	var da := 26.0
	var db := 16.0
	var t := {}
	var o := {}
	if dentro == null:
		for d in puertas:
			if absf(d.q.x - pj.x) > 34.0 or absf(d.q.z - pj.z) > 34.0:
				continue
			var a: float = d.tienda.distance_to(pj)
			if a < da and abierta(d):
				da = a
				t = d
			a = d.portal.distance_to(pj)
			if a < db:
				db = a
				o = d
	p_tienda.position = t.tienda if not t.is_empty() else Vector3(0, -900, 0)
	p_portal.position = o.portal if not o.is_empty() else Vector3(0, -900, 0)
	if not t.is_empty() and t != _tienda:
		_tienda = t
		p_tienda.texto = "Entrar en " + Interior.QUE[t.clase]
		rotulo_tienda.text = t.nombre
		rotulo_tienda.modulate = (Interior.COLORES[t.clase] as Color).lightened(.35)
		var f: float = signf(t.tienda.z - t.q.z)
		rotulo_tienda.position = Vector3(0, 3.35, -f * .7)
		rotulo_tienda.rotation.y = 0.0 if f > 0.0 else PI
	if not o.is_empty():
		_portal = o
		var g: float = signf(o.portal.x - o.q.x)
		rotulo_portal.position = Vector3(-g * .7, 2.9, 0)
		rotulo_portal.rotation.y = g * PI / 2


func _subir_edificio() -> void:
	var d := _portal
	var r := await UI.elegir("Ascensor · %d plantas" % int(Interior.cubierta(d) / 3.2), ["Último piso", "Azotea", "Quedarse en la calle"])
	if r == 2 or not is_inside_tree():
		return
	Interior.entrar(self, d, "atico" if r == 0 else "azotea", d.portal + (d.portal - d.q).normalized() * .9)


## Barcos amarrados y navegando. Los tuyos esperan en el pantalán de Nueva Almudena.
func _flota() -> void:
	var calidad := Clima.calidad()
	if not noche:
		Barco.botar(self, "lancha", Vector3(290, 0, 59.9), -PI / 2, Color.WHITE, true)
	Barco.botar(self, "lancha", Vector3(265, 0, 54.1), -PI / 2, Color(.5, .08, .06))
	Barco.botar(self, "velero", Vector3(564.2, 0, 166), PI, Color(.75, .74, .7))
	Barco.botar(self, "lancha", Vector3(558.2, 0, 168), PI, Color(.08, .2, .38))
	Barco.botar(self, "yate", Vector3(589, 0, 174), PI, Color(.85, .85, .83))
	Barco.botar(self, "velero", Vector3(596.2, 0, 170), PI, Color(.12, .22, .32))
	Barco.botar(self, "lancha", Vector3(622.2, 0, 166), PI, Color(.8, .78, .7))
	for t: String in Juego.barcos:
		amarrar(t)
	for q: Array in [["velero", [Vector3(320, 0, -200), Vector3(410, 0, -200), Vector3(410, 0, -50), Vector3(320, 0, -50)], 4.0], ["lancha", [Vector3(860, 0, -180), Vector3(950, 0, -180), Vector3(950, 0, 180), Vector3(860, 0, 180)], 11.0],
		["velero", [Vector3(320, 0, 110), Vector3(410, 0, 110), Vector3(410, 0, 230), Vector3(320, 0, 230)], 3.5]].slice(0, 1 if noche or calidad == 0 else 3):
		var b := Barco.botar(self, q[0], q[1][0], -PI / 2)
		for p: Vector3 in q[1]:
			b.ruta.append(p)
		b.i_ruta = 1
		b.crucero = q[2]
		b.tripular()


## Pórticos de carretera: nadie debería buscar la playa a ciegas.
func _indicadores() -> void:
	for s: Array in [[Vector3(-112, 0, 28), Vector3(1, 0, 0), "PUENTE · PLAYA\nPUERTO CLARO", "↑"], [Vector3(56, 0, 28), Vector3(1, 0, 0), "PUENTE · PLAYA\nPUERTO CLARO", "↑"], [Vector3(232, 0, 28), Vector3(1, 0, 0), "PUERTO CLARO\nPLAYA", "↑"],
			[Vector3(500, 0, 28), Vector3(1, 0, 0), "PLAYA\n250 m", "↑"], [Vector3(736, 0, 28), Vector3(1, 0, 0), "PLAYA", "↑"], [Vector3(480, 0, 28), Vector3(-1, 0, 0), "NUEVA ALMUDENA", "↑"],
			[Vector3(28, 0, 64), Vector3(0, 0, 1), "AEROPUERTO", "↑"], [Vector3(28, 0, 226), Vector3(0, 0, 1), "AEROPUERTO", "↑"], [Vector3(28, 0, -6), Vector3(0, 0, 1), "PUENTE · PLAYA", "←"], [Vector3(28, 0, 62), Vector3(0, 0, -1), "PUENTE · PLAYA", "→"],
			[Vector3(-112, 0, 28), Vector3(-1, 0, 0), "EL VALLE\nEL SALTO", "↑"], [Vector3(-228, 0, 28), Vector3(-1, 0, 0), "EL VALLE\nEL SALTO", "↑"]]:
		_portico(s[0], s[1], s[2], s[3])


func _portico(p: Vector3, va: Vector3, texto: String, flecha: String) -> void:
	var g := Node3D.new()
	g.position = p
	g.rotation.y = atan2(-va.x, -va.z)      # el cartel mira a quien llega
	add_child(g)
	var acero := Recursos.color(Color(.32, .33, .34), .5)
	for q: Array in [[Vector3(6.7, 3.2, 0), Vector3(.2, 6.4, .2)], [Vector3(-6.7, 3.2, 0), Vector3(.2, 6.4, .2)], [Vector3(0, 6.3, 0), Vector3(13.4, .2, .2)]]:
		var m := MeshInstance3D.new()
		m.mesh = Recursos.malla_caja(q[1], acero)
		m.position = q[0]
		g.add_child(m)
	for l: float in [-6.7, 6.7]:
		mueble(g.transform * Vector3(l, 0, 0), Vector3(.25, 3, .25))
	for q: Array in [[Vector3(7.0, 2.0, .08), Color(.85, .86, .86), 0.0], [Vector3(6.84, 1.84, .1), Color(.02, .1, .34), .02]]:
		var m := MeshInstance3D.new()
		m.mesh = Recursos.malla_caja(q[0], Recursos.color(q[1], .6))
		m.position = Vector3(3.0, 5.75, .14 + q[2])
		g.add_child(m)
	# la trasera: chapa gris con sus nervios, que de frente parecía un cartel en blanco
	for q: Array in [[Vector3(7.0, 2.0, .05), Vector3(3.0, 5.75, .07), Color(.2, .21, .22)], [Vector3(6.8, .09, .07), Vector3(3.0, 6.3, .02), Color(.3, .31, .32)], [Vector3(6.8, .09, .07), Vector3(3.0, 5.2, .02), Color(.3, .31, .32)],
			[Vector3(.09, 1.9, .07), Vector3(.9, 5.75, .02), Color(.3, .31, .32)], [Vector3(.09, 1.9, .07), Vector3(5.1, 5.75, .02), Color(.3, .31, .32)]]:
		var m := MeshInstance3D.new()
		m.mesh = Recursos.malla_caja(q[0], Recursos.color(q[2], .7))
		m.position = q[1]
		g.add_child(m)
	for q: Array in [[texto, Vector3(2.45, 5.75, .25), .62 if "\n" in texto else .7], [flecha, Vector3(5.7, 5.75, .25), 1.3]]:
		var t := Label3D.new()
		t.text = q[0]
		t.font_size = 96
		t.pixel_size = q[2] / 96.0
		t.outline_size = 0
		t.modulate = Color(.95, .96, .97)
		t.double_sided = false
		t.position = q[1]
		t.visibility_range_end = 120.0
		g.add_child(t)


func amarrar(t: String) -> void:
	var b := Barco.botar(self, t, {"lancha": Vector3(290, 0, 54.1), "velero": Vector3(277, 0, 53.8), "yate": Vector3(272, 0, 61.2)}[t], -PI / 2, {"lancha": Color(.1, .32, .2), "velero": Color(.3, .06, .08), "yate": Color(.9, .88, .8)}[t])
	b.add_to_group("mio")


func puede_subir(c: Coche) -> bool:
	if c is Barco and not c.ruta.is_empty():
		UI.aviso("Hay gente a bordo.")
		return false
	if c is Barco and noche and not c.is_in_group("mio") and not c.has_meta("tomado"):
		c.set_meta("tomado", true)
		Juego.sumar_prueba("testigos", 2)
		UI.aviso("No es tuyo: mañana el dueño lo echará en falta.", true)
	if c is Aeronave and not c.is_in_group("mio") and not c.has_meta("tomado") and c.cerrado == "" and not (c.policial and not noche):
		c.set_meta("tomado", true)
		if noche:
			Juego.sumar_prueba("testigos", 3)
			UI.aviso("No es tuyo: mañana habrá preguntas en el aeroclub.", true)
		else:
			UI.aviso("Te identificas: la policía necesita el aparato.")
	return super(c)


func abierta(d: Dictionary) -> bool:
	return d.get("abre", not noche or d.clase == "bar" or hash(d.q) % 4 == 0)


func sobresalto(p: Vector3) -> void:
	if rincones:
		rincones.sobresalto(p)


var rincones: Rincones
var _agresiones := 0


func agresion(n: Npc) -> void:
	_agresiones += 1
	Cronica.anotar("asalto" if noche else "agresion", barrio(n.global_position))
	if noche:
		return
	Juego.sumar_prueba("testigos", 2 + _agresiones)
	UI.aviso("Un policía pegando a un vecino. Alguien lo está grabando." if _agresiones < 3 else "Asuntos Internos ya tiene tu número de placa.", true)


func noqueado() -> void:
	if Juego.bloqueado:
		return
	Juego.bloqueado = true
	jugador.dejar_trabajo()
	if not UI.automatico:      # que se vea caer
		await get_tree().create_timer(1.3, false).timeout
	await UI.fundir(1.0, .3)
	if not is_inside_tree():
		return
	for n: Npc in get_tree().get_nodes_in_group("pelean"):
		n._dejar_pelea()
	if dentro:
		dentro.queue_free()
		dentro = null
	var pierde := mini(Juego.dinero, 20 + Juego.dinero / 4)
	Juego.dinero -= pierde
	jugador.salud = .7
	jugador.trasladar(frente_casa() + Vector3(0, 0, -3) if noche else frente_comisaria() + Vector3(2, 0, -4))
	if noche:
		Juego.sumar_prueba("testigos", 3)
	Juego.bloqueado = false
	await UI.fundir(0.0, .6)
	UI.aviso("Te han tumbado. %s" % ("Has llegado a casa como has podido, con %d € menos." % pierde if noche else "Un compañero te ha traído a comisaría. Te faltan %d €." % pierde), true)


## De día cuesta medio bolsillo y un rato de hospital; de noche, [Noche] lo paga con una vida.
func estrellado(metros: float) -> void:
	_al_hospital("Una caída de %d metros." % roundi(metros))


## Con un aparato no importa la altura: el golpe es el golpe.
func accidentado(_a: Coche, _metros: float) -> void:
	_al_hospital("Siniestro total.")


## Deja un coche junto a la comisaría, en el primer hueco de la calle.
func grua(c: Coche) -> void:
	for k in 8:
		var p := centro(COMISARIA) + Vector3(9 - k * 7, 0, -23.2)
		if get_tree().get_nodes_in_group("coches").all(func(o: Node3D) -> bool: return o == c or o.global_position.distance_to(p) > 5.6):
			c.global_position = p
			c.rotation = Vector3(0, PI / 2, 0)
			return


func _al_hospital(que: String) -> void:
	Juego.bloqueado = true
	await UI.fundir(1.0, .05)
	if not is_inside_tree():
		return
	if dentro:
		dentro.queue_free()
		dentro = null
	var pierde := Juego.dinero / 2
	Juego.dinero -= pierde
	jugador.salud = .4
	jugador.trasladar(frente_comisaria() + Vector3(2, 0, -4))
	await UI.decir("", "Despiertas en el hospital. El médico no se explica cómo sigues vivo. Tú tampoco.")
	if not is_inside_tree():
		return
	Juego.bloqueado = false
	await UI.fundir(0.0, .8)
	UI.aviso("%s La factura: %d €." % [que, pierde], true)


## Gente fuera de las calles: el parque, el valle y la playa, solo de día.
func _paseantes() -> void:
	var rutas: Array = []
	for s: Array in (Campo.d.paseos as Array) + [Campo.d.senda, Campo.d.paseos[0], Campo.d.paseos[1]]:
		var l: Array[Vector3] = []
		for p: Array in s:
			l.append(Vector3(p[0], p[2], p[1]))
		var v := l.duplicate()
		v.reverse()
		l.append_array(v)
		rutas.append(l)
	for k in 7:
		var z := -110.0 + k * 34.0
		var x := 777.0 + (k * 7) % 9
		rutas.append([Vector3(x, 0, z), Vector3(x + 3, 0, z + 48), Vector3(x + 1, 0, z + 20)] as Array[Vector3])
	for k in rutas.size():
		var r: Array[Vector3] = rutas[k]
		var i := (k * 5) % r.size()
		var n := Npc.crear(self, "calle", r[i], 60 + k * 3)
		n.ruta = r
		n.i_ruta = (i + 1) % r.size()
		n.vel = azar.randf_range(1.0, 1.6)
		n.vel_carrera = 4.6
		n.solo_cerca = true
		n.mente = Mente.new(n, k * 5 + 1)


## Elige sitio para neones en la fachada que da a la calle y vallas en las azoteas bajas.
func _rotulos(r: Dictionary, q: Vector3, c: Vector3, tipo: String, alto: float) -> void:
	for eje in 2:
		var fuera := Vector3(signf(q.x - c.x), 0, 0) if eje == 0 else Vector3(0, 0, signf(q.z - c.z))
		var lado := Vector3.UP.cross(fuera)
		if azar.randf() < .6:
			var t := Transform3D(Basis(fuera, Vector3.UP, fuera.cross(Vector3.UP)), q + fuera * 8.75 + lado * azar.randf_range(-6, 6) + Vector3(0, 4.7, 0))
			_apuntar(r, azar.randi() % 12, t)
			_apuntar(r, azar.randi() % 12, t * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
		if tipo in ["edificio_a", "edificio_b"] and azar.randf() < .22:
			var h: float = ({"edificio_a": 21.0, "edificio_b": 17.7}[tipo] + 1.0) * alto
			_apuntar(r, 12 + azar.randi() % 4, Transform3D(Basis(Vector3.UP.cross(fuera), Vector3.UP, fuera).scaled(Vector3.ONE * 4.4), q + fuera * 6.6 + Vector3(0, h + 2.6, 0)))


func _apuntar(r: Dictionary, k: int, t: Transform3D) -> void:
	if not r.has(k):
		r[k] = [] as Array[Transform3D]
	r[k].append(t)


func _colgar_rotulos(r: Dictionary) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://texturas/rotulos.png")
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var e := 1.5 if noche else .8
	m.albedo_color = Color(e, e, e)
	for k: int in r:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var o := Vector2(k % 4, k / 4) * .25
		for v: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_normal(Vector3.BACK)
			st.set_uv(o + v * .25)
			st.add_vertex(Vector3((v.x - .5) * 2.4, (.5 - v.y) * 1.2, .05))
		st.set_material(m)
		Recursos.multiplicar(self, st.commit(), r[k]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _edificio(m: String, p: Vector3, w: float, d: float, h: float) -> void:
	var n := Recursos.modelo(m)
	n.position = p
	add_child(n)
	obstaculo(p, w, d, h)


func _arbol(lista: Array[Transform3D], p: Vector3, r: RandomNumberGenerator) -> void:
	lista.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(.62, .95)), p))
	obstaculo(p, .5, .5, 2, false, 0.0)


func _marcas() -> void:
	var raya: Array[Transform3D] = []
	var cebra: Array[Transform3D] = []
	var giro := Basis(Vector3.UP, PI / 2)
	# cada manzana pinta la calle de su izquierda y la de arriba; las últimas, también las de cierre
	for b in todas():
		var c := centro(b)
		for lado: Array in [[Vector3(-28, 0, 0), true], [Vector3(0, 0, -28), false], [Vector3(28, 0, 0), true], [Vector3(0, 0, 28), false]]:
			var o: Vector2i = b + Vector2i(signi(int(lado[0].x)), signi(int(lado[0].z)))
			if (lado[0].x > 0 or lado[0].z > 0) and existe(o):
				continue
			var m: Vector3 = c + lado[0] + Vector3(0, .005, 0)
			var vertical: bool = lado[1]
			var eje := Vector3(0, 0, 1) if vertical else Vector3(1, 0, 0)
			var lat := Vector3(1, 0, 0) if vertical else Vector3(0, 0, 1)
			for k in range(-4, 5):
				raya.append(Transform3D(Basis() if vertical else giro, m + eje * k * 4.6))
			for l: float in [-20.0, 20.0]:
				for k in 6:
					cebra.append(Transform3D(Basis() if vertical else giro, m + eje * l + lat * (-4.6 + k * 1.85)))
	for k in 44:
		var x := Costa.PUENTE_A + 2.0 + k * 4.6
		var y := Costa.perfil(x)
		raya.append(Transform3D(Basis(Vector3.BACK, atan2(Costa.perfil(x + 1.0) - Costa.perfil(x - 1.0), 2.0)) * giro, Vector3(x, y + .005, Costa.PUENTE_Z)))
	var blanco := ShaderMaterial.new()
	blanco.shader = Clima.sombreador("marca")
	blanco.set_shader_parameter("ruido", load("res://texturas/ruido.png"))
	for par in [[raya, Vector3(.14, .02, 2.2)], [cebra, Vector3(.7, .02, 2.6)]]:
		var b := BoxMesh.new()
		b.size = par[1]
		b.material = blanco
		Recursos.multiplicar(self, b, par[0]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Luz pintada bajo cada farola: toda la ciudad iluminada sin luces dinámicas.
func _charcos() -> void:
	var s := Shader.new()
	s.code = "shader_type spatial; render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled; uniform sampler2D suelo : source_color, filter_linear_mipmap_anisotropic; varying vec3 w; void vertex(){ w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; } void fragment(){ float d = 1.0 - smoothstep(0.0, 0.5, distance(UV, vec2(0.5))); ALBEDO = vec3(1.0, 0.66, 0.36) * texture(suelo, w.xz / 1.8).rgb * 2.3; ALPHA = d * d * 0.30; }"
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_shader_parameter("suelo", load("res://texturas/losa_c.jpg"))
	var q := PlaneMesh.new()
	q.size = Vector2(19, 19)
	q.material = m
	var t: Array[Transform3D] = []
	for f in farolas:
		t.append(Transform3D(Basis(), Vector3(f.x, .085, f.z)))
	Recursos.multiplicar(self, q, t).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _aparcados() -> void:
	for b in todas():
		if azar.randf() < .75:
			var lado := azar.randi() % 4
			Coche.crear(self, centro(b) + Vector3(23.0, 0, azar.randf_range(-10, 10)).rotated(Vector3.UP, lado * PI / 2), lado * PI / 2 + PI, azar.randi())


## Llena las calles alrededor del jugador.
func poblar(gente: int, coches: int, patrullas := 0) -> void:
	aeropuerto.poblar()
	# más vida si el aparato da para ello
	var q := Clima.calidad()
	gente = int(gente * [1.0, 1.25, 1.5, 1.7][q])
	coches = int(coches * [1.0, 1.25, 1.5, 1.7][q])
	for k in gente:
		var n := Npc.crear(self, "calle", Vector3.ZERO, k + 1)
		n.vel = azar.randf_range(1.1, 1.8)
		n.vel_carrera = azar.randf_range(4.2, 5.4)
		n.mente = Mente.new(n, k * 5 + 3)
		n.look = (k + 1) % Figura.ROPAS.calle.size()
		peatones.append(n)
		_recolocar(n, 12.0)
	for k in coches + patrullas:
		var c := Coche.crear(self, Vector3(0, 0, 900 + k * 9), 0, k, k >= coches)
		c.maxima = 12.0
		trafico.append(c)
		_recolocar_coche(c, 25.0)


func _manzana_cercana() -> Vector2i:
	var b := manzana(jugador.global_position)
	return ajustar(b + Vector2i(azar.randi_range(-1, 1), azar.randi_range(-1, 1)), b.x >= COSTERA.position.x)


## Dos personas con el mismo aspecto no se ponen a la vista una de otra.
func _hay_igual(n: Npc, p: Vector3) -> bool:
	for o in peatones:
		if is_instance_valid(o) and o != n and o.look == n.look and o.global_position.distance_squared_to(p) < 2500.0:
			return true
	return false


func _recolocar(n: Npc, minimo := 45.0) -> void:
	# a quien le toque estar por aquí a esta hora; si no hay nadie, alguien de paso
	var id := -1
	if Juego.fase in ["dia", "noche"]:
		var fuera := {}
		for o in peatones:
			if is_instance_valid(o) and o.vecino >= 0 and o != n:
				fuera[o.vecino] = true
		id = Padron.quien(n.look, manzana(jugador.global_position), fuera, Juego.hora)
	for intento in 8:
		if intento > 3:
			id = -1
		var b: Vector2i = Padron.sitio(Padron.todos()[id], Juego.hora)[1] if id >= 0 else _manzana_cercana()
		var r := acera(b, azar.randf_range(18.3, 20.2))
		var k := azar.randi() % 4
		var p := r[k].lerp(r[(k + 1) % 4], azar.randf())
		if p.distance_to(jugador.global_position) > minimo and p.distance_to(jugador.global_position) < LEJOS and (intento > 5 or not _hay_igual(n, p)):
			if azar.randf() < .5:
				r.reverse()
				n.i_ruta = 3 - k      # el mismo punto k, contado desde el final
			else:
				n.i_ruta = (k + 1) % 4
			n.ruta = r
			n.global_position = p
			n.mente.renovar()
			if id >= 0:
				Padron.encarnar(n, id)
			n.reset_physics_interpolation()
			return


## Quien iba al volante se baja. Es un peatón lejano que pasa a ser el conductor, así no crece la población.
func desalojar(c: Coche) -> void:
	trafico.erase(c)
	usados.append(c)
	var p := Vector3.INF
	for l: Vector3 in [Vector3(-1.8, 0, .2), Vector3(1.8, 0, .2), Vector3(0, 0, 3.3)]:
		var q := c.global_transform * l
		if libre(q) and q.distance_to(jugador.global_position) > .7:
			p = Vector3(q.x, 0, q.z)
			break
	if p == Vector3.INF:
		return
	if c.policial:
		var a := patrulla(manzana(p), azar.randi())
		a.global_position = p
		a.fuera_de_ruta = true
		a.reset_physics_interpolation()
		UI.aviso("El compañero te cede el patrulla." if not noche else "¡Le has quitado el patrulla!", noche)
		return
	var n: Npc = null
	for x in peatones:
		if is_instance_valid(x) and not x.muerto and not x.huye and not x.quieto and not x.mente.ocupado() and x.global_position.distance_to(p) > 40.0:
			if n == null or x.global_position.distance_to(p) > n.global_position.distance_to(p):
				n = x
	if n == null:
		return
	n.mente.renovar()
	n.ruta = acera(manzana(p), 19.0)
	n.i_ruta = 0
	n.fuera_de_ruta = true
	n.global_position = p
	n.reset_physics_interpolation()
	conductor_fuera(n, c)


## Cómo se lo toma. De día, de uniforme, es un fastidio; de noche es un robo y lo denuncia.
func conductor_fuera(n: Npc, _c: Coche) -> void:
	n.mente.percibe("robo", jugador.global_position)
	UI.aviso("Le has robado el coche. Va a llamar a la policía.", true)


func _recolocar_coche(c: Coche, minimo := 55.0) -> void:
	for intento in 8:
		var nodo := _manzana_cercana() + Vector2i(azar.randi() % 2, azar.randi() % 2)
		var v: Vector2i = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)][azar.randi() % 4]
		if vecino(nodo, -v) == NINGUNO:
			continue
		var d := Vector3(v.x, 0, v.y)
		var p := cruce(nodo) - d * azar.randf_range(18.0, 40.0) + Vector3(-d.z, 0, d.x) * 3.0
		var ok := p.distance_to(jugador.global_position) > minimo
		for o: Node3D in get_tree().get_nodes_in_group("coches"):
			if o != c and o.global_position.distance_to(p) < 9.0:
				ok = false
		if ok:
			c.reparar()
			c.ruta.clear()
			c.i_ruta = 0
			c.deambula = true
			c.nodo = nodo
			c.rumbo = v
			c.bloqueo = 0.0
			tramo(c)
			p.y = Costa.perfil(p.x) if Costa.en_puente(p) else 0.0
			c.global_position = p
			c.rotation = Vector3(0, atan2(-d.x, -d.z), 0)
			c.reset_physics_interpolation()
			return
	if c.ruta.is_empty():      # no había sitio: espera fuera del mapa y se reintenta
		c.global_position = Vector3(0, 0, 900 + trafico.find(c) * 9)
		c.reset_physics_interpolation()


func _process(dt: float) -> void:
	if jugador and ruta:
		ruta.seguir(dt)
	super(dt)
	if not Juego.bloqueado:
		reloj_trafico = fposmod(reloj_trafico + dt, 26.0)
		if jugador and Juego.fase in ["dia", "noche"]:
			Juego.pasar(dt * HORA)
		if _semaforos:
			_semaforos.set_shader_parameter("reloj", reloj_trafico)
	reloj -= dt
	if jugador == null or reloj > 0.0:
		return
	# repartido en tres tandas: todo junto costaba un tirón cada cuatro décimas
	reloj = .133
	_tanda = (_tanda + 1) % 3
	var pj := jugador.global_position
	pj.y = 0.0      # desde una azotea o un local cuenta la calle de abajo
	match _tanda:
		0:
			_atender_puertas(jugador.global_position)
			if dentro == null and Juego.fase in ["dia", "noche"]:
				Sonido.lugar(barrio(pj), Juego.hora)
			if dentro == null and jugador.coche is Aeronave:
				jugador.camara.far = [500.0, 800.0, 1100.0, 1700.0][Clima.calidad()]
			elif dentro == null and not jugador.mira and not VueloPanoramico.en_vuelo:
				jugador.camara.far = 640.0 if absf(pj.x - 100.0) > 340.0 and Clima.calidad() > 0 else 330.0
			_mover_luces(pj)
		1:
			var quedan := 3
			peatones.assign(peatones.filter(func(x: Variant) -> bool: return is_instance_valid(x)))
			for n in peatones.duplicate():
				if not n.muerto and not n.huye and not n.quieto and not n.mente.ocupado() and n.global_position.distance_to(pj) > LEJOS:
					if n.sobra:      # vino por un suceso: no se queda, o la calle se iría llenando
						peatones.erase(n)
						n.queue_free()
						continue
					_recolocar(n)
					quedan -= 1
					if quedan == 0:
						break
		2:
			var quedan := 3
			for c in trafico:
				var lejos := c.global_position.distance_to(pj)
				if (not c.ruta.is_empty() or c.global_position.z > 800.0) and c.conductor == null and (lejos > LEJOS + 15.0 or (c.bloqueo > 12.0 and lejos > 40.0)):
					_recolocar_coche(c)
					quedan -= 1
					if quedan == 0:
						break
			for c in usados:      # los que dejas tirados vuelven al tráfico cuando ya no los ves
				if c.conductor == null and c.cuerpo == null and not c.is_in_group("mio") and c.global_position.distance_to(pj) > LEJOS + 15.0:
					usados.erase(c)
					trafico.append(c)
					_recolocar_coche(c)
					break


var _tanda := -1


## Las luces de verdad van a las farolas más cercanas.
func _mover_luces(pj: Vector3) -> void:
	if luces.is_empty():
		return
	var f: Array = []
	var radio := 45.0
	while f.size() < luces.size() and radio < 3000.0:
		f.clear()
		for p: Vector3 in farolas:
			if absf(p.x - pj.x) < radio and absf(p.z - pj.z) < radio:
				f.append([p.distance_squared_to(pj), p])
		radio *= 1.7
	f.sort()
	for k in mini(luces.size(), f.size()):
		if luces[k].global_position != f[k][1]:
			luces[k].global_position = f[k][1]


func punto_lejano(de: Vector3) -> Vector3:
	for intento in 12:
		var b := _manzana_cercana()
		var p := acera(b)[azar.randi() % 4]
		if p.distance_to(de) > 45.0:
			return p
	return acera(Vector2i(4, 4))[0]


## Manzana con edificios, a una distancia dada en manzanas de un punto.
func manzana_a(de: Vector3, minimo: int, maximo: int) -> Vector2i:
	var o := manzana(de)
	for intento in 60:
		var b: Vector2i = todas()[azar.randi() % todas().size()]
		if (b.x >= COSTERA.position.x) != (o.x >= COSTERA.position.x):
			continue
		var d := maxi(absi(b.x - o.x), absi(b.y - o.y))
		if d >= minimo and d <= maximo and b not in PARQUE and b not in [COMISARIA, CASA, PUERTO, BOSQUE, OBRA]:
			return b
	return Vector2i(4, 5) if o.x < COSTERA.position.x else Vector2i(15, 5)


func patrulla(b: Vector2i, semilla: int) -> Npc:
	var r := acera(b, 20.0)
	if semilla % 2:
		r.reverse()
	var k := semilla % 4
	var n := Npc.crear(self, "policia", r[k], semilla + 50)
	n.ruta = r
	n.i_ruta = (k + 1) % 4
	n.vel = 1.5
	return n


func frente_casa() -> Vector3:
	return centro(CASA) + Vector3(0, 0, -4.5)


func frente_comisaria() -> Vector3:
	return centro(COMISARIA) + Vector3(0, 0, -14)

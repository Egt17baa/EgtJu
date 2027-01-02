# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Interior extends Node3D
## Comercios, áticos y azoteas. El local se monta al entrar, bajo la calle, y se desmonta al salir.

const HONDO := -40.0
const ANCHO := 12.0
const FONDO := 9.0
const ALTO := 3.4
const CLASES := ["cafeteria", "bar", "ropa", "ferreteria", "super"]
const QUE := {"cafeteria": "la cafetería", "bar": "el bar", "ropa": "la tienda de ropa", "ferreteria": "la ferretería", "super": "el supermercado", "nautica": "la náutica"}
const NOMBRES := {"cafeteria": ["Café Colón", "La Tahona", "Café Central"], "bar": ["Bar Morán", "El Ancla", "Bar Cuatro"], "ropa": ["Modas Elia", "Percha 9"], "ferreteria": ["Ferretería Ortiz", "Tornillo y Cía."], "super": ["Súper Díaz", "La Despensa"], "nautica": ["Náutica Farol"]}
const COLORES := {"cafeteria": Color(.9, .62, .3), "bar": Color(.85, .3, .3), "ropa": Color(.75, .5, .9), "ferreteria": Color(.6, .65, .7), "super": Color(.4, .8, .45), "nautica": Color(.35, .65, 1)}
const AZOTEA := {"edificio_a": 20.9, "edificio_b": 17.6, "edificio_c": 40.7, "edificio_d": 27.5, "edificio_e": 83.6, "edificio_f": 24.2, "edificio_g": 34.1}
const REMATE := 8.0             ## Lo que sube el bloque del rascacielos («edificio_e») sobre su azotea: encima está el helipuerto.
const BARCOS := {"lancha": 250, "velero": 200, "yate": 900}

var nivel: Ciudad
var dato: Dictionary
var sitio := "local"            ## local, atico, azotea o helipuerto
var fuera := Vector3.ZERO       ## Dónde reaparece en la calle.
var muros := StaticBody3D.new()
var trastos := StaticBody3D.new()
var dependiente: Npc
var _lejos := 330.0
var _apoyo := 0.0               ## Segundos empujando contra el pretil.
var _llevaba := 0.0             ## Velocidad con la que llegaba.
var _avisado := false
var andando := false            ## Ha llegado por las escaleras.


## [param junto_a]: sitio de la azotea donde se aparece, si no se sube en ascensor.
static func entrar(n: Ciudad, d: Dictionary, que: String, calle: Vector3, junto_a := Vector3.INF, a_pie := false, seguro := false) -> void:
	if seguro:      # quien baja de un avión entra aunque lo busquen
		pass
	elif n.perseguido() or n.alerta_maxima() > .6:
		UI.aviso("Te están viendo. Despístalos antes de entrar.", true)
		return
	if n.jugador.carga:
		UI.aviso("No con eso al hombro.", true)
		return
	Juego.bloqueado = true
	await UI.fundir(1.0, .25)
	if not is_instance_valid(n) or not n.is_inside_tree():
		return
	if n.dentro:      # fuera del árbol ya: al salir devuelve el choque al edificio y el nuevo tiene que quitárselo después
		var viejo := n.dentro
		n.dentro = null
		n.remove_child(viejo)
		viejo.queue_free()
	var i: Interior = Terminal.new() if que == "terminal" else (Discobar.new() if que == "disco" else Interior.new())
	i.nivel = n
	i.dato = d
	i.sitio = que
	i.fuera = calle
	i.andando = a_pie
	n.dentro = i
	n.add_child(i)
	i._montar()
	if junto_a != Vector3.INF:
		n.jugador.trasladar(junto_a, cubierta(d) + (REMATE * d.alto if que == "helipuerto" else 0.0))
	Juego.bloqueado = false
	await UI.fundir(0.0, .35)


func salir(otro := "", a_pie := false) -> void:
	if otro != "":
		entrar(nivel, dato, otro, fuera, Vector3.INF, a_pie)
		return
	Juego.bloqueado = true
	await UI.fundir(1.0, .25)
	if not is_inside_tree():
		return
	var j := nivel.jugador
	j.trasladar(fuera, NAN, atan2(-(fuera.x - dato.q.x), -(fuera.z - dato.q.z)))
	nivel.dentro = null
	queue_free()
	Juego.bloqueado = false
	UI.fundir(0.0, .35)


## Se va volando: la azotea se desmonta sin tocar al jugador.
static func despegar(n: Ciudad) -> void:
	var viejo := n.dentro
	n.dentro = null
	if viejo:
		n.remove_child(viejo)
		viejo.queue_free()


func _exit_tree() -> void:
	if is_instance_valid(dato.get("forma")):
		dato.forma.disabled = false
	if is_instance_valid(nivel):
		if nivel.sol:
			nivel.sol.visible = true
		if is_instance_valid(nivel.jugador):
			nivel.jugador.camara.environment = null
			nivel.jugador.camara.far = _lejos
			nivel.jugador.camara.fov = 68
			nivel.jugador.figura.vertigo = 0.0
	UI.minimapa.alcance = UI.minimapa.ALCANCE


func _montar() -> void:
	muros.collision_layer = 1
	trastos.collision_layer = 8
	add_child(muros)
	add_child(trastos)
	_lejos = nivel.jugador.camara.far
	match sitio:
		"azotea":
			_azotea()
		"helipuerto":
			_helipuerto()
		"atico":
			_atico()
		_:
			_local()


func _pared(centro: Vector3, tam: Vector3, mat: Material = null, en := muros) -> void:
	var f := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = tam
	f.shape = b
	f.position = centro
	en.add_child(f)
	if mat:
		_caja(centro, tam, mat)


func _caja(centro: Vector3, tam: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Recursos.malla_caja(tam, mat)
	m.position = centro
	add_child(m)
	return m


## Un mueble: [param tam] es su huella para chocar; cero, si se puede atravesar.
func _mueble(nombre: String, p: Vector3, giro := 0.0, tam := Vector3.ZERO, escala := 1.0) -> Node3D:
	var m := Recursos.modelo(nombre)
	m.position = p
	m.rotation.y = giro
	m.scale = Vector3.ONE * escala
	add_child(m)
	if tam != Vector3.ZERO:
		var t := Vector3(tam.z, tam.y, tam.x) if absf(sin(giro)) > .7 else tam
		_pared(p + Vector3(0, tam.y / 2, 0), t, null, trastos)
	return m


## El marco es un escaneo sin lienzo: se le pone un paisaje y se quita el cristal, que salía negro.
func _cuadro(p: Vector3, giro: float) -> void:
	var m := _mueble("cuadro_pared", p, giro, Vector3.ZERO, 1.5)
	for x: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		for k in x.mesh.get_surface_count():
			var nom := x.mesh.surface_get_material(k).resource_name
			x.set_surface_override_material(k, Recursos.color(Color(.3, .19, .1), .5))
			if nom.ends_with("glass"):
				x.visible = x.mesh.get_surface_count() > 1
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, .42, .5, .53, .7, 1.0])
	g.colors = PackedColorArray([Color(.36, .5, .66), Color(.9, .74, .55), Color(.95, .6, .35), Color(.2, .3, .38), Color(.14, .24, .3), Color(.4, .34, .22)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 8
	t.height = 128
	t.fill_to = Vector2(.12, 1)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = t
	mat.roughness = .8
	var q := QuadMesh.new()
	q.size = Vector2(.52, .77)
	q.material = mat
	var l := MeshInstance3D.new()
	l.mesh = q
	l.position = Vector3(0, .42, .012)
	m.add_child(l)


func _luz(p: Vector3, c: Color, fuerza: float, alcance := 9.0) -> void:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = c
	l.light_energy = fuerza
	l.omni_range = alcance
	l.omni_attenuation = 1.2
	add_child(l)


func _persona(ropa: String, p: Vector3, giro: float, semilla: int) -> Npc:
	var n := Npc.crear(nivel, ropa, global_position + p, semilla)
	n.fijo = true
	n.quieto = true
	n.rotation.y = giro
	n.mente = Mente.new(n, semilla)
	tree_exiting.connect(n.queue_free)
	return n


func _local() -> void:
	position = Vector3(dato.q.x, HONDO, dato.q.z)
	var clase: String = dato.clase
	var r := RandomNumberGenerator.new()
	r.seed = hash(dato.q)
	var ent := Environment.new()
	ent.background_mode = Environment.BG_COLOR
	ent.background_color = Color(.02, .02, .02)
	ent.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ent.ambient_light_color = Color(1, .93, .84)
	ent.ambient_light_energy = .42 if not nivel.noche else .3
	ent.tonemap_mode = nivel.entorno.tonemap_mode
	ent.tonemap_exposure = nivel.entorno.tonemap_exposure
	ent.ssao_enabled = nivel.entorno.ssao_enabled
	nivel.jugador.camara.environment = ent
	nivel.jugador.camara.far = 30.0      # la ciudad de arriba no se dibuja
	nivel.sol.visible = false
	var calido := clase in ["cafeteria", "bar"]
	var suelo := Recursos.tex(Color(.30, .2, .13) if calido else Color(.55, .54, .52), "tarima" if calido or clase == "ropa" else "baldosa", 2.0)
	var pared := Recursos.tex({"cafeteria": Color(.62, .55, .44), "bar": Color(.3, .2, .16), "ropa": Color(.75, .72, .7), "ferreteria": Color(.5, .52, .5), "super": Color(.72, .74, .7), "nautica": Color(.45, .58, .66)}[clase], "revoco", 2.0)
	_pared(Vector3(0, -.1, 0), Vector3(ANCHO, .2, FONDO), suelo)
	_pared(Vector3(0, ALTO + .1, 0), Vector3(ANCHO, .2, FONDO), Recursos.tex(Color(.7, .69, .66), "revoco", 2.0))
	_pared(Vector3(0, ALTO / 2, -FONDO / 2 - .1), Vector3(ANCHO, ALTO, .2), pared)
	_pared(Vector3(-ANCHO / 2 - .1, ALTO / 2, 0), Vector3(.2, ALTO, FONDO), pared)
	_pared(Vector3(ANCHO / 2 + .1, ALTO / 2, 0), Vector3(.2, ALTO, FONDO), pared)
	_pared(Vector3(0, ALTO / 2, FONDO / 2 + .1), Vector3(ANCHO, ALTO, .2), pared)
	# escaparates y puerta a la calle
	var cristal := Recursos.brillo(Color(.72, .84, .95) if not nivel.noche else Color(.05, .06, .11), 1.35 if not nivel.noche else .5)
	var marco := Recursos.color(Color(.07, .07, .075), .5)
	for x: float in [-3.7, 3.7]:
		_caja(Vector3(x, 1.5, FONDO / 2 - .01), Vector3(3.5, 2.1, .03), marco)
		for k in 3:
			_caja(Vector3(x - 1.14 + k * 1.14, 1.5, FONDO / 2 - .03), Vector3(1.06, 1.98, .03), cristal)
	_caja(Vector3(0, 1.1, FONDO / 2 - .01), Vector3(1.24, 2.3, .04), marco)
	_caja(Vector3(0, 1.2, FONDO / 2 - .04), Vector3(.98, 1.9, .03), cristal)
	_caja(Vector3(.4, 1.05, FONDO / 2 - .09), Vector3(.04, .34, .04), Recursos.color(Color(.7, .6, .35), .3))
	_caja(Vector3(0, 2.62, FONDO / 2 - .04), Vector3(.9, .26, .05), Recursos.brillo(Color(.1, .75, .35), 1.6))
	var salida := Label3D.new()
	salida.text = "SALIDA"
	salida.font_size = 44
	salida.pixel_size = .004
	salida.position = Vector3(0, 2.62, FONDO / 2 - .075)
	salida.rotation.y = PI
	add_child(salida)
	var fria := clase in ["super", "ferreteria", "nautica"]
	for x: float in [-3.2, 3.2]:
		for z: float in [-2.0, 2.0]:
			if fria:
				_caja(Vector3(x, ALTO - .04, z), Vector3(2.2, .07, .3), Recursos.brillo(Color(.95, 1, 1), 2.2))
			else:
				_mueble("lampara", Vector3(x, ALTO - 1.36, z))
	_luz(Vector3(-2.8, 2.6, 0), Color(1, .97, .92) if fria else Color(1, .78, .5), 2.6)
	_luz(Vector3(2.8, 2.6, 0), Color(1, .97, .92) if fria else Color(1, .78, .5), 2.6)
	if not nivel.noche:
		_luz(Vector3(0, 1.7, 3.3), Color(.85, .93, 1), 1.6, 6.0)
	var madera := Recursos.tex(Color(.26, .16, .09), "madera", 1.5)
	var en_mostrador := Vector3(0, 0, -3.75)
	if calido:
		_mostrador(Vector3(0, 0, -2.75), 6.4, madera)
		_mueble("caja_cobro", Vector3(2.3, 1.06, -2.75), PI)
		_mueble("botellas", Vector3(-1.2, 1.06, -2.7))
		for k in 3:
			_mueble("estante", Vector3(-3.6 + k * 3.6, 0, -4.2), 0.0, Vector3(1.1, 2.1, .5))
			for y: float in ([.62, 1.14, 1.66] if clase == "bar" else [1.14]):
				_mueble("botellas", Vector3(-3.6 + k * 3.6, y, -4.15))
		if clase == "cafeteria":
			_mueble("cafetera", Vector3(-4.7, 0, -.6), PI / 2, Vector3(2.1, 1.7, 1.0))
		for k in 4:
			_mueble("taburete", Vector3(-2.3 + k * 1.3, 0, -1.9), k * 1.1, Vector3(.4, .7, .4))
		for q: Vector3 in [Vector3(-3.4, 0, 2.3), Vector3(3.4, 0, 2.3), Vector3(4.2, 0, -.6)]:
			_mueble("mesa", q, 0.0, Vector3(1.1, 1.0, 1.1), .82)
			for g: float in [0.6, 2.8]:
				_mueble("silla", q + Vector3(0, 0, .95).rotated(Vector3.UP, g), g, Vector3(.42, .9, .42))
		_mueble("maceta", Vector3(5.3, 0, 3.8), 0.0, Vector3(.4, 1, .4))
	else:
		en_mostrador = Vector3(-4.9, 0, .6)
		_mostrador(Vector3(-3.9, 0, .6), 2.8, madera, true)
		_mueble("caja_cobro", Vector3(-3.9, 1.06, 1.2), PI / 2)
		if clase == "nautica":
			for k in 4:
				_mueble("salvavidas", Vector3(-4.5 + k * 1.3, 1.5, -4.42))
				_mueble("chaleco", Vector3(1.2 + k * 1.1, 1.3, -4.3))
			var maqueta := _mueble("velero", Vector3(1.6, .95, 0), .5, Vector3.ZERO, .16)
			maqueta.position.y = 1.05
			_pared(Vector3(1.6, .5, 0), Vector3(1.9, 1.0, .9), madera, trastos)
			_mueble("expositor", Vector3(4.9, 0, -2), -PI / 2, Vector3(1.55, 1.1, .4))
			_mueble("cofre_taller", Vector3(4.9, 0, 1.6), -PI / 2, Vector3(.7, .7, .4))
		elif clase == "ropa":
			var barra := Recursos.color(Color(.5, .5, .52), .3)
			for q: Vector3 in [Vector3(.6, 0, -3.3), Vector3(3.6, 0, -3.3), Vector3(1.2, 0, .4), Vector3(4.0, 0, .4)]:
				_caja(q + Vector3(0, 1.62, 0), Vector3(2.2, .03, .03), barra)
				for s: float in [-1.0, 1.0]:
					_caja(q + Vector3(s * 1.08, .81, 0), Vector3(.03, 1.62, .03), barra)
				_pared(q + Vector3(0, .8, 0), Vector3(2.2, 1.6, .5), null, trastos)
				for k in 12:
					_caja(q + Vector3(-.95 + k * .172, 1.12, 0), Vector3(.09, .86, .44), Recursos.tex(Color.from_hsv(r.randf(), r.randf_range(.05, .5), r.randf_range(.1, .6)), "revoco", 1.0)).rotation.y = r.randf_range(-.08, .08)
		else:
			for fila in 2:
				for k in 4:
					var q := Vector3(-.6 + k * 1.5, 0, -3.9 + fila * 3.3)
					_mueble("estante", q, 0.0, Vector3(1.1, 2.1, .5))
					for y: float in [.62, 1.14, 1.66]:
						if clase == "super":
							_mueble("latas" if (k + fila) % 2 else "conservas", q + Vector3(-.2, y, 0))
							_mueble("conservas", q + Vector3(.25, y, 0))
							_mueble("conservas", q + Vector3(-.28, y, .14), .3)
							_mueble("latas", q + Vector3(.18, y, .15), .2)
						elif y < 1.2:
							_mueble("cofre_taller", q + Vector3(0, y, 0), 0.0, Vector3.ZERO, .55)
						else:
							_mueble("latas", q + Vector3(0, y, 0))
			if clase == "super":
				_mueble("fruta", Vector3(3.6, 0, 3.0))
				_mueble("fruta", Vector3(2.4, 0, 3.0), .2)
	dependiente = _persona("calle", en_mostrador, PI if calido else -PI / 2, 40 + int(r.randi() % 40))
	for k in (r.randi_range(1, 3) if calido else r.randi_range(0, 2)):
		var q: Vector3 = [Vector3(-1.7, 0, -1.1), Vector3(3.0, 0, .9), Vector3(.9, 0, -1.1)][k] if calido else [Vector3(2.0, 0, -2.0), Vector3(3.4, 0, 1.7)][k]
		_persona("calle", q, r.randf() * TAU, 90 + int(r.randi() % 60))
	var venta := Punto.crear({"cafeteria": "Pedir algo", "bar": "Acercarse a la barra", "ropa": "Ver ropa", "ferreteria": "Comprar", "super": "Comprar", "nautica": "Ver barcos"}[clase], 2.0, 0.0, Color.TRANSPARENT)
	venta.position = Vector3(1.0, 0, -1.9) if calido else Vector3(-2.9, 0, .6)
	venta.prioridad = 2
	venta.condicion = func() -> bool: return is_instance_valid(dependiente) and dependiente.ko <= 0.0 and not dependiente.pelea and not dependiente.mente.ocupado()
	venta.usado.connect(_vender)
	add_child(venta)
	_punto_salida("Salir a la calle", Vector3(0, 0, FONDO / 2 - .9), salir)
	nivel.jugador.trasladar(global_position + Vector3(0, 0, FONDO / 2 - 1.3), HONDO, 0.0)
	Sonido.tocar("campanilla", -6.0)


## Una salida que no se pueda pasar por alto: puerta, rótulo encendido y luz en el suelo. [param p] está en la pared y [param cara] es hacia dónde mira.
func _salida(rotulo: String, texto: String, p: Vector3, cara: Vector3, que: Callable, ascensor := false) -> Punto:
	_hoja(rotulo, p, cara, ascensor)
	return _punto_salida(texto, p + cara * .8, que)


func _punto_salida(texto: String, p: Vector3, que: Callable) -> Punto:
	var q := Punto.crear(texto, 1.9, 0.0, Color(.15, .9, .45))
	(q.haz.mesh as CylinderMesh).height = 2.4
	q.haz.position.y = 1.2
	q.haz.scale = Vector3(.7, 1, .7)
	q.position = p
	q.usado.connect(que)
	add_child(q)
	return q


func _hoja(rotulo: String, p: Vector3, cara: Vector3, ascensor := false, escala := 1.0) -> void:
	var n := Node3D.new()
	n.position = p
	n.rotation.y = atan2(cara.x, cara.z)
	n.scale = Vector3.ONE * escala
	add_child(n)
	var marco := Recursos.color(Color(.1, .1, .11), .4)
	var hoja := Recursos.color(Color(.62, .64, .67), .32) if ascensor else Recursos.color(Color(.12, .3, .22), .55)
	var piezas := [[Vector3(0, 1.08, .02), Vector3(1.24, 2.16, .1), marco]]
	if ascensor:
		piezas += [[Vector3(-.265, 1.03, .07), Vector3(.52, 2.06, .05), hoja], [Vector3(.265, 1.03, .07), Vector3(.52, 2.06, .05), hoja], [Vector3(.78, 1.15, .03), Vector3(.13, .24, .05), marco], [Vector3(.78, 1.18, .06), Vector3(.05, .05, .03), Recursos.brillo(Color(1, .75, .25), 1.5)]]
	else:
		piezas += [[Vector3(0, 1.03, .07), Vector3(1.04, 2.06, .05), hoja], [Vector3(0, 1.02, .13), Vector3(.84, .07, .06), Recursos.color(Color(.7, .1, .08), .5)]]
	for k: Array in piezas:
		var m := MeshInstance3D.new()
		m.mesh = Recursos.malla_caja(k[1], k[2])
		m.position = k[0]
		n.add_child(m)
	_rotulo(rotulo, p + Vector3(0, 2.36 * escala, 0) + cara * .02, cara, escala)


func _rotulo(texto: String, p: Vector3, cara: Vector3, escala := 1.0) -> void:
	var m := MeshInstance3D.new()
	m.mesh = Recursos.malla_caja(Vector3(1.4, .32, .08), Recursos.brillo(Color(.02, .42, .2), .9))
	m.position = p + cara * .04
	m.rotation.y = atan2(cara.x, cara.z)
	m.scale = Vector3.ONE * escala
	add_child(m)
	var l := Label3D.new()
	l.text = texto
	l.font_size = 64
	l.pixel_size = .0034
	l.outline_size = 0
	l.position.z = .05
	m.add_child(l)


func _mostrador(c: Vector3, largo: float, mat: Material, de_lado := false) -> void:
	var t := Vector3(.62, 1.0, largo) if de_lado else Vector3(largo, 1.0, .62)
	_pared(c + Vector3(0, .5, 0), t, mat, trastos)
	_caja(c + Vector3(0, 1.03, 0), Vector3(t.x + .1, .06, t.z + .1), Recursos.tex(Color(.16, .15, .14), "losa", 1.0))


## Cobra si puedes pagarlo.
func _pagar(precio: int) -> bool:
	if Juego.dinero < precio:
		UI.aviso("No te llega el dinero.", true)
		return false
	Juego.dinero -= precio
	Sonido.tocar("caja", -6.0)      # se guarda con el resto al acabar la fase: «Continuar» la repite entera
	return true


func _vender() -> void:
	var clase: String = dato.clase
	var j := nivel.jugador
	var quien := "Tendera" if dependiente.figura.mujer else "Tendero"
	await UI.decir(quien, {"cafeteria": "¿Qué le pongo?", "bar": "Aquí se bebe y se calla. ¿Qué va a ser?", "ropa": "Mire lo que quiera. Lo oscuro se vende mucho últimamente.", "ferreteria": "Tengo de todo. Y no pregunto para qué.", "super": "Hoy la fruta está buena. El resto, como siempre.", "nautica": "Con viento de tierra, el velero vuela. Con prisa, la lancha."}[clase])
	while is_inside_tree():
		var ops := ["Nada más"]
		var que := [["", 0]]
		match clase:
			"cafeteria":
				_oferta(ops, que, "Café (3 €): recuperas el aliento y corres más un rato", "cafe", 3)
				_oferta(ops, que, "Menú del día (12 €): te recupera de los golpes", "comida", 12)
				_llevar(ops, que)
			"bar":
				_oferta(ops, que, "Invitar a una ronda (15 €): a ver qué se cuenta", "ronda", 15)
				_oferta(ops, que, "Bocadillo (6 €): te recupera un poco", "bocata", 6)
			"super":
				_oferta(ops, que, "Algo de comer (5 €): te recupera un poco", "bocata", 5)
				_oferta(ops, que, "Lejía y guantes (20 €): esta noche, sin restos", "limpieza", 20)
				_llevar(ops, que)
			"ropa":
				_oferta(ops, que, "Abrigo oscuro (30 €): esta noche te ven desde menos lejos", "ropa", 30)
				_oferta(ops, que, "Tirar la chaqueta de anoche y estrenar otra (45 €): menos testigos seguros", "cambio", 45)
			"ferreteria":
				_oferta(ops, que, "Piezas para un inhibidor (35 €): esta noche las cámaras alcanzan menos", "inhibidor", 35)
				_oferta(ops, que, "Lona y cal (20 €): esta noche, sin restos", "limpieza", 20)
			"nautica":
				for b: String in BARCOS:
					if b not in Juego.barcos:
						_oferta(ops, que, "%s (%d €): te espera en el pantalán de Nueva Almudena" % [{"lancha": "Lancha", "velero": "Velero", "yate": "Yate"}[b], BARCOS[b]], b, BARCOS[b])
		var i := await UI.elegir("%s · tienes %d €" % [dato.nombre, Juego.dinero], ops)
		if i <= 0 or not _pagar(que[i][1]):
			return
		if (que[i][0] as String).begins_with("+"):
			Objetos.dar((que[i][0] as String).substr(1))
			UI.aviso("Guardado en tus objetos.")
			continue
		match que[i][0]:
			"cafe":
				j.aguante = 1.0
				j.brio = 90.0
				UI.aviso("Café solo. Durante un rato no te cansas.")
			"comida":
				j.salud = 1.0
				UI.aviso("Como nuevo.")
			"bocata":
				j.salud = minf(1.0, j.salud + .5)
				UI.aviso("Mejor.")
			"ronda":
				await _ronda(quien)
			"cambio":
				Juego.pruebas["testigos"] = maxi(0, int(Juego.pruebas.get("testigos", 0)) - 5)
				UI.aviso("Quien te describa hablará de otro hombre.")
			"lancha", "velero", "yate":
				Juego.barcos.append(que[i][0])
				nivel.amarrar(que[i][0])
				UI.aviso("Es tuyo. Está amarrado junto al puente, en el pantalán de Nueva Almudena.")
			_:
				Juego.mochila.append(que[i][0])
				Juego.sumar_prueba("compras", 2)
				UI.aviso("Lo tendrás esta noche." if not nivel.noche else "Lo tendrás para la próxima noche.")


## Lo que se compra para guardar y usar cuando haga falta.
func _llevar(ops: Array, que: Array) -> void:
	for o: Array in Objetos.TIENDAS[dato.clase]:
		var k := int(Juego.objetos.get(o[0], 0))
		if k < Objetos.TOPE:
			_oferta(ops, que, "%s (%d €): te lo guardas. Llevas %d" % [Objetos.QUE[o[0]][0], o[1], k], "+" + o[0], o[1])


func _oferta(ops: Array, que: Array, texto: String, id: String, precio: int) -> void:
	if id in Juego.mochila:
		return
	ops.append(texto)
	que.append([id, precio])


func _ronda(quien: String) -> void:
	var libres: Array = range(Noche.EXPEDIENTES.size()).filter(func(i: int) -> bool: return Noche.disponible(i) and i not in Juego.soplos)
	Juego.fiarse(Ciudad.barrio(global_position), 1)
	if libres.is_empty() or Juego.soplos.size() >= 4:
		await UI.decir(quien, "Poca cosa. La gente tiene miedo hasta de los bares.")
		return
	var i: int = libres.pick_random()
	Juego.soplos.append(i)
	await UI.decir(quien, "Se sienta siempre al fondo. Paga con billetes grandes y nunca mira a la cara.")
	UI.aviso("Soplo: ya sabes cómo se mueve %s." % Noche.EXPEDIENTES[i][0])


func al_raso() -> bool:
	return sitio in ["azotea", "helipuerto"]


## Altura de la azotea de este edificio.
static func cubierta(d: Dictionary) -> float:
	return float(AZOTEA[d.tipo]) * float(d.alto)


func _azotea() -> void:
	var h := cubierta(dato)
	position = Vector3(dato.q.x, h, dato.q.z)
	rotation.y = dato.giro
	dato.forma.disabled = true
	for k in 4:
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(15, 1.6, .3)
		c.shape = b
		c.position = Vector3(0, .8, -7.15).rotated(Vector3.UP, k * PI / 2)
		c.rotation.y = k * PI / 2
		trastos.add_child(c)
	_pared(Vector3(-3.6, 1.3, 3.6), Vector3(2.7, 2.6, 2.7))
	if dato.tipo in ["edificio_a", "edificio_b", "edificio_f"]:
		_pared(Vector3(4, 1.6, -4), Vector3(2.6, 3.2, 2.6), null, trastos)
	_pared(Vector3(3, .9, 2), Vector3(2.4, 1.8, 2.4), null, trastos)
	_pared(Vector3(-4, .7, -3.6), Vector3(1.6, 1.4, 1.6), null, trastos)
	_pared(Vector3(5.5, .9, -5.3), Vector3(.3, 1.8, .9), null, trastos)
	var tubo := CollisionShape3D.new()      # la tubería entre las dos máquinas: se salta
	var bt := BoxShape3D.new()
	bt.size = Vector3(7.4, .68, .36)
	tubo.shape = bt
	tubo.position = Vector3(-1, .34, -.65)
	tubo.rotation.y = -atan2(4.3, 6.0)
	trastos.add_child(tubo)
	var torre: bool = dato.tipo == "edificio_e"      # aquí la caseta queda dentro del remate: las puertas van en su cara
	if torre:
		_pared(Vector3(0, 4, 0), Vector3(9, 8, 9))
	var pa := Vector3(-1.0, 0, 4.52) if torre else Vector3(-2.04, 0, 2.85)
	var pe := Vector3(1.0, 0, 4.52) if torre else Vector3(-2.04, 0, 4.4)
	var cara := Vector3(0, 0, 1) if torre else Vector3(1, 0, 0)
	_salida("ASCENSOR", "Ascensor", pa, cara, _ascensor, true)
	_salida("ESCALERAS", "Escaleras", pe, cara, _escaleras)
	if torre:
		var chapa := Recursos.color(Color(.55, .56, .58), .4)
		for x: float in [3.12, 3.68]:
			_caja(Vector3(x, 4.1, 4.66), Vector3(.06, 8.2, .06), chapa)
		for k in 24:
			_caja(Vector3(3.4, .3 + k * .33, 4.66), Vector3(.5, .04, .04), chapa)
		_punto_salida("Subir al helipuerto", Vector3(3.4, 0, 5.4), _a_pie.bind("helipuerto"))
	_mueble("prismaticos", Vector3(0, 1.0, -6.95), 0.0, Vector3.ZERO, 1.4)
	var mira := Punto.crear("Otear la ciudad", 1.8, 0.0, Color.TRANSPARENT)
	mira.position = Vector3(0, 0, -6.2)
	mira.usado.connect(_otear)
	add_child(mira)
	var j := nivel.jugador
	j.trasladar(to_global((pe if andando else pa) + cara * 1.3), h, rotation.y + (PI if torre else -PI / 2))
	j.camara.far = 900.0 if Clima.calidad() > 0 else 500.0
	Sonido.tocar("ascensor", -6.0)


## Lo más alto de los rascacielos: aquí se posa el helicóptero y se baja a la azotea por una escala.
func _helipuerto() -> void:
	var h: float = cubierta(dato) + REMATE * dato.alto
	position = Vector3(dato.q.x, h, dato.q.z)
	rotation.y = dato.giro
	_limite = 4.2
	for k in 4:
		_pared(Vector3(0, .65, -4.35).rotated(Vector3.UP, k * PI / 2), Vector3(9, 1.3, .3) if k % 2 == 0 else Vector3(.3, 1.3, 9), null, trastos)
	_pared(Vector3(3.95, 2, -3.95), Vector3(.6, 4, .6), null, trastos)
	var chapa := Recursos.color(Color(.9, .62, .08), .5)
	_caja(Vector3(3.4, .03, 3.55), Vector3(.95, .06, .95), chapa)
	_caja(Vector3(3.4, .065, 3.55), Vector3(.75, .02, .75), Recursos.color(Color(.04, .04, .045), .9))
	for x: float in [2.98, 3.82]:      # los largueros de la escala asoman por la trampilla y sujetan el cartel
		_caja(Vector3(x, 1.2, 4.05), Vector3(.07, 2.4, .07), chapa)
	for k in 4:
		_caja(Vector3(3.4, .28 + k * .3, 4.05), Vector3(.8, .05, .05), chapa)
	_rotulo("ESCALERA", Vector3(3.4, 2.3, 4.0), Vector3(0, 0, -1))
	_punto_salida("Escalera", Vector3(3.2, 0, 3.0), _bajar_del_helipuerto)
	var j := nivel.jugador
	j.trasladar(to_global(Vector3(2.5, 0, 2.5)), h, rotation.y)
	j.camara.far = 900.0 if Clima.calidad() > 0 else 500.0


func _bajar_del_helipuerto() -> void:
	var r := await UI.elegir("Escalera", ["Bajar a la azotea", "Bajar a la calle", "Quedarse"])
	if not is_inside_tree() or r == 2:
		return
	_a_pie("azotea" if r == 0 else "")


var _limite := 7.0              ## Del centro a la cara de dentro del pretil.


## Hacia dónde se saltaría al vacío yendo hacia [param dir]; cero si el borde no está a mano.
func vacio(dir: Vector3) -> Vector3:
	if not al_raso() or dir.length() < .1:
		return Vector3.ZERO
	var p := to_local(nivel.jugador.global_position)
	for l: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var d := (global_basis * l).normalized()
		if p.dot(l) > _limite - 1.1 and d.dot(dir.normalized()) > .6:
			return d
	return Vector3.ZERO


## Por encima del pretil. Desde el helipuerto hay que librar además la azotea de abajo.
func tirarse(dir: Vector3) -> void:
	nivel.jugador.precipitarse(dir, 5.9 if sitio == "helipuerto" else 2.5)


## El pretil llega a la cintura: andando o agachado no pasa nada, trotando contra él se pierde el equilibrio y corriendo se salta por encima.
func _physics_process(dt: float) -> void:
	if sitio == "atico" and is_instance_valid(nivel.jugador):
		_peldanos()
	if not al_raso() or not is_instance_valid(nivel.jugador):
		return
	var j := nivel.jugador
	if j.cae or Juego.bloqueado:
		return
	var p := to_local(j.global_position)
	var fuera_l := Vector3(signf(p.x), 0, 0) if absf(p.x) > absf(p.z) else Vector3(0, 0, signf(p.z))
	var borde := maxf(absf(p.x), absf(p.z)) > _limite - .45
	var dir := (global_basis * fuera_l).normalized()
	var e := j.entrada()
	var empuja := Vector3(e.x, 0, e.y).rotated(Vector3.UP, j.guinada).dot(dir)
	var va := j.velocity.dot(dir)
	if borde and empuja > .5 and _llevaba > 5.0:
		tirarse(dir)
		return
	_llevaba = maxf(va, move_toward(_llevaba, 0.0, dt * 30.0))
	if borde and empuja > .55 and not j.agachado and not j.camina:
		_apoyo += dt
		if _apoyo > .2 and not _avisado:
			_avisado = true
			UI.aviso("¡Cuidado, que te caes! Apártate del borde o camina despacio.", true)
			Sonido.tocar("latido")
	else:
		_apoyo = maxf(_apoyo - dt * 2.0, 0.0)
		if _apoyo <= 0.0:
			_avisado = false
	j.figura.vertigo = clampf(_apoyo / .9, 0.0, 1.0)
	if _apoyo > .9:
		tirarse(dir)


## Desde arriba se ve quién vigila: el mapa se abre y marca a todo el mundo.
func _otear() -> void:
	var j := nivel.jugador
	UI.minimapa.alcance = 230.0
	if nivel.noche:
		UI.aviso("Desde aquí se ven todas las rondas. Recuérdalas: el mapa queda abierto mientras estés arriba.")
	else:
		UI.aviso("Nueva Almudena, el puente, Puerto Claro y, al oeste, el valle.")
	var t := create_tween()
	t.tween_property(j.camara, "fov", 24.0, .8).set_trans(Tween.TRANS_SINE)
	t.tween_interval(5.0)
	t.tween_property(j.camara, "fov", 68.0, .8).set_trans(Tween.TRANS_SINE)


func _ascensor() -> void:
	var ops := ["Calle", "Último piso" if sitio == "azotea" else "Azotea", "Quedarse"]
	var r := await UI.elegir("Ascensor", ops)
	if not is_inside_tree() or r == 2:
		return
	Sonido.tocar("ascensor", -6.0)
	salir("" if r == 0 else ("atico" if sitio == "azotea" else "azotea"))


func _escaleras() -> void:
	var r := await UI.elegir("Escaleras", ["Bajar al último piso", "Bajar a la calle", "Quedarse"])
	if not is_inside_tree() or r == 2:
		return
	_a_pie("atico" if r == 0 else "")


func _a_pie(otro: String) -> void:
	var t := nivel.create_tween()
	for k in 4:
		t.tween_callback(Sonido.tocar.bind("paso", -4.0, .9 + .1 * (k % 2)))
		t.tween_interval(.16)
	salir(otro, true)


const PIE := 5.0                ## La escalera del último piso arranca aquí, junto al ventanal…
const ALTA := 1.0               ## …y llega aquí al rellano de la puerta de la azotea.
const SUBE := 2.3
var _hacia := Vector3.ONE
var _otra_vez := 0


func _altura_escalera(p: Vector3) -> float:
	var u := p.x * _hacia.x
	if -p.z * _hacia.z < 5.3 or u < -.2:
		return 0.0
	return clampf((PIE - u) / (PIE - ALTA), 0.0, 1.0) * SUBE


## La altura del jugador sigue los peldaños; al llegar a la puerta de arriba, sale a la azotea.
func _peldanos() -> void:
	var j := nivel.jugador
	if Juego.bloqueado or j.cae or is_nan(j.piso):
		return
	var p := to_local(j.global_position)
	j.piso = position.y + _altura_escalera(p)
	if j.piso > position.y + SUBE - .01 and p.x * _hacia.x < .45 and Time.get_ticks_msec() > _otra_vez:
		_otra_vez = Time.get_ticks_msec() + 2500      # si lo están viendo no sale, y se le repetiría el aviso sin parar
		_a_pie("azotea")


func _escalera(blanco: Material) -> void:
	var s := _hacia.x
	var z := -_hacia.z
	var madera := Recursos.tex(Color(.3, .2, .13), "madera", 1.5)
	var hierro := Recursos.color(Color(.08, .08, .09), .4)
	for k in 14:
		var alto := SUBE * (k + 1) / 15.0
		_caja(Vector3(s * (PIE - (k + .5) * (PIE - ALTA) / 14.0), alto / 2, z * 6.15), Vector3((PIE - ALTA) / 14.0, alto, 1.6), madera)
	_caja(Vector3(s * .45, SUBE / 2, z * 6.15), Vector3(1.1, SUBE, 1.6), madera)
	_pared(Vector3(s * 2.3, 1.6, z * 5.3), Vector3(4.8, 3.2, .1), null, trastos)
	_pared(Vector3(s * -.15, 2.14, z * 6.15), Vector3(.1, 4.28, 1.8), blanco)
	# barandilla
	var largo := Vector2(PIE - ALTA, SUBE).length()
	var b := _caja(Vector3(s * (PIE + ALTA) / 2, SUBE / 2 + .95, z * 5.36), Vector3(largo, .06, .06), hierro)
	b.rotation.z = -s * atan2(SUBE, PIE - ALTA)
	for k in 7:
		var u := PIE - .15 - k * .62
		_caja(Vector3(s * u, (PIE - u) / (PIE - ALTA) * SUBE + .47, z * 5.36), Vector3(.03, .95, .03), hierro)
	# el hueco del techo
	_pared(Vector3(0, 3.3, -z * .95), Vector3(14.2, .2, 12.3), blanco)
	_pared(Vector3(s * 5.35, 3.3, z * 6.15), Vector3(3.5, .2, 1.9), blanco)
	_pared(Vector3(s * -3.65, 3.3, z * 6.15), Vector3(6.9, .2, 1.9), blanco)
	_pared(Vector3(s * 1.75, 3.79, z * 5.15), Vector3(3.9, 1.0, .1), blanco)
	_pared(Vector3(s * 1.75, 3.74, z * 7.0), Vector3(3.9, 1.1, .2), blanco)
	_pared(Vector3(s * 3.65, 3.79, z * 6.15), Vector3(.1, 1.0, 1.9), blanco)
	_pared(Vector3(s * 1.75, 4.27, z * 6.15), Vector3(3.9, .05, 1.9), blanco)
	_hoja("AZOTEA", Vector3(s * -.09, SUBE, z * 6.15), Vector3(s, 0, 0), false, .76)
	_luz(Vector3(s * 1.4, 4.0, z * 6.15), Color(1, .9, .74), 1.0, 5.0)
	_rotulo("AZOTEA", Vector3(s * (PIE + .9), 2.36, z * 6.88), Vector3(0, 0, -z))
	_punto_salida("Subir a la azotea", Vector3(s * (PIE + .9), 0, z * 6.1), _a_pie.bind("azotea"))


## Último piso, a su altura real: por los ventanales se ve la ciudad.
func _atico() -> void:
	var h := cubierta(dato) - 4.3
	position = Vector3(dato.q.x, h, dato.q.z)
	dato.forma.disabled = true
	var hacia := Vector3(signf(dato.q.x - dato.c.x), 0, signf(dato.q.z - dato.c.z))
	var blanco := Recursos.tex(Color(.72, .69, .63), "revoco", 2.0)
	_pared(Vector3(0, -.1, 0), Vector3(14.2, .2, 14.2), Recursos.tex(Color(.34, .23, .15), "tarima", 2.0))
	_hacia = hacia
	_escalera(blanco)
	_pared(Vector3(-hacia.x * 7.0, 1.6, 0), Vector3(.2, 3.2, 14.2), blanco)
	_pared(Vector3(0, 1.6, -hacia.z * 7.0), Vector3(14.2, 3.2, .2), blanco)
	var marco := Recursos.color(Color(.06, .06, .065), .4)
	for eje in 2:
		var v := Vector3(hacia.x, 0, 0) if eje == 0 else Vector3(0, 0, hacia.z)
		var l := v.cross(Vector3.UP)
		_pared(v * 7.0 + Vector3(0, 1.6, 0), v.abs() * .1 + l.abs() * 14.2 + Vector3(0, 3.2, 0))
		for k in 6:
			_caja(v * 6.95 + l * (-7.0 + k * 2.8) + Vector3(0, 1.6, 0), Vector3(.08, 3.2, .08), marco)
		_caja(v * 6.95 + Vector3(0, .05, 0), v.abs() * .1 + l.abs() * 14.0 + Vector3(0, .1, 0), marco)
	var a := -hacia
	_mueble("sofa", Vector3(a.x * 1.0, 0, a.z * 3.2), 0.0 if hacia.z < 0 else PI, Vector3(1.8, .8, .8))
	_mueble("mesita", Vector3(a.x * 1.0, 0, a.z * 1.6), PI / 2, Vector3(.6, .4, 1.2))
	_mueble("butaca", Vector3(a.x * 3.3, 0, a.z * 1.4), PI / 2 * hacia.x * -1.0, Vector3(.8, .9, .9))
	_mueble("libreria", Vector3(a.x * 6.5, 0, a.z * 3.6), -a.x * PI / 2, Vector3(1.4, 2.0, .6))
	_mueble("libreria", Vector3(a.x * 6.5, 0, a.z * 2.1), -a.x * PI / 2, Vector3(1.4, 2.0, .6))
	_mueble("tele", Vector3(a.x * 6.3, .8, a.z * -.4), -a.x * PI / 2)
	_pared(Vector3(a.x * 6.4, .4, a.z * -.4), Vector3(.6, .8, 1.4), Recursos.tex(Color(.26, .16, .09), "madera", 1.5), trastos)
	_cuadro(Vector3(a.x * 2.2, 1.3, a.z * 6.86), 0.0 if a.z < 0 else PI)
	_mueble("maceta", Vector3(hacia.x * 5.8, 0, hacia.z * 5.8), 0.0, Vector3(.5, 1, .5))
	_mueble("mesa", Vector3(hacia.x * 3.6, 0, a.z * 2.6), 0.0, Vector3(1.2, 1, 1.2))
	for g: float in [0.3, 2.3, 4.4]:
		_mueble("silla", Vector3(hacia.x * 3.6, 0, a.z * 2.6) + Vector3(0, 0, 1.15).rotated(Vector3.UP, g), g, Vector3(.42, .9, .42))
	_mueble("lampara_casa", Vector3(0, 3.2 - .3, a.z * 2.0))
	_luz(Vector3(a.x * 2.0, 2.7, a.z * 2.5), Color(1, .84, .62), 1.8 if nivel.noche else .8, 10.0)
	_salida("ASCENSOR", "Ascensor", Vector3(a.x * 6.88, 0, a.z * 5.7), hacia * Vector3(1, 0, 0), _ascensor, true)
	_salida("ESCALERAS", "Bajar a la calle por las escaleras", Vector3(a.x * 4.3, 0, a.z * 6.88), hacia * Vector3(0, 0, 1), _a_pie.bind(""))
	var j := nivel.jugador
	if andando:
		j.trasladar(global_position + Vector3(hacia.x * ALTA, 0, a.z * 6.15), h + SUBE, -hacia.x * PI / 2)
	else:
		j.trasladar(global_position + Vector3(a.x * 5.4, 0, a.z * 5.2), h, atan2(-hacia.x, -hacia.z))
	j.camara.far = 900.0 if Clima.calidad() > 0 else 500.0
	if nivel.noche:
		var q := Punto.crear("Registrar los cajones", 1.9, 3.5, Color(1, .6, .2))
		q.ilegal = true
		q.position = Vector3(a.x * 5.6, 0, a.z * -.4)
		q.condicion = func() -> bool: return not dato.get("registrado", false)
		q.usado.connect(func() -> void:
			dato["registrado"] = true
			var d := randi_range(20, 70)
			Juego.dinero += d
			if randf() < .25:
				Juego.sumar_prueba("testigos", 2)
				UI.aviso("%d €. Alguien ha encendido la luz del pasillo." % d, true)
			else:
				UI.aviso("%d € en un cajón. No hay nadie en casa." % d))
		add_child(q)
	else:
		_persona("calle", Vector3(hacia.x * 2.0, 0, hacia.z * 2.0), atan2(-hacia.x, -hacia.z), 30 + absi(hash(dato.q)) % 60)
	Sonido.tocar("ascensor", -6.0)

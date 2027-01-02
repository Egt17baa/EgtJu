# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Terminal extends Interior
## La terminal del aeropuerto por dentro. No está bajo tierra como los comercios: ocupa su sitio de verdad,
## así que por los ventanales se ve la pista, y el panel de salidas dice lo que hace el avión que hay fuera.

const CENTRO := Vector3(0, .1, 308.6)
const LARGO := 82.0
const HOJA := 14.8               ## Fondo del vestíbulo.
const TECHO := 7.0
const ACCESOS := [-24.0, 24.0]   ## Las dos entradas desde la calle.
const PASO_Z := 1.2              ## Línea de los arcos de seguridad.
const ARCOS := [-2.6, 0.0, 2.6]
const DESTINOS := ["Lisboa", "París", "Roma", "Londres", "Ámsterdam", "Atenas", "Casablanca", "Nueva York"]
const AVISOS := [
	["Megafonía", "Pasajeros del vuelo con destino Lisboa, embarquen por la puerta uno."],
	["Megafonía", "Último aviso para los pasajeros con destino París. La puerta tres está a punto de cerrar."],
	["Megafonía", "Por su seguridad, no pierdan de vista su equipaje en ningún momento."],
	["Megafonía", "El vuelo procedente de Roma ha aterrizado."],
	["Megafonía", "Atención. El vuelo con destino Atenas sale con retraso. Disculpen las molestias."],
	["Megafonía", "Se ruega al propietario de una maleta verde que pase por el mostrador de información."],
	["Megafonía", "Quedan plazas para el vuelo panorámico sobre la bahía. Embarque por la puerta dos."],
]
static var llega := "calle"      ## Por dónde se aparece: calle, o puerta al bajar de un vuelo.

var panel: Array[Label3D] = []
var gente: Array[Npc] = []
var azafata: Npc
var _reloj := 0.0
var _aviso := 6.0
var _dicho := -1
var _pitado := false
var _altavoz := AudioStreamPlayer3D.new()


## El edificio que se ve desde fuera se quita mientras se está dentro.
func _fuera(ver: bool) -> void:
	if is_instance_valid(nivel) and is_instance_valid(nivel.aeropuerto):
		nivel.aeropuerto.mostrar_terminal(ver)


func _exit_tree() -> void:
	super()
	_fuera(true)


func _montar() -> void:
	muros.collision_layer = 1
	trastos.collision_layer = 8
	add_child(muros)
	add_child(trastos)
	_lejos = nivel.jugador.camara.far
	position = CENTRO
	_fuera(false)
	var ent := nivel.entorno.duplicate() as Environment
	ent.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ent.ambient_light_color = Color(.95, .97, 1)
	ent.ambient_light_energy = .5 if not nivel.noche else .34
	ent.fog_enabled = false
	nivel.jugador.camara.environment = ent
	nivel.jugador.camara.far = 420.0
	_casco()
	_publico()
	_embarque()
	_panel()
	_pasajeros()
	for x: float in ACCESOS:
		_punto_salida("Salir a la calle", Vector3(x, 0, -HOJA / 2 + .9), _a_la_calle.bind(x))
	_altavoz.unit_size = 30.0
	_altavoz.max_distance = 90.0
	_altavoz.position = Vector3(0, TECHO - .5, 0)
	_altavoz.bus = "Voz"
	add_child(_altavoz)
	var j := nivel.jugador
	if llega == "puerta":
		j.trasladar(to_global(Vector3(-3.85, 0, HOJA / 2 - 2.2)), CENTRO.y, 0.0)
	else:
		var x: float = ACCESOS[0] if fuera.x < 0.0 else ACCESOS[1]
		j.trasladar(to_global(Vector3(x, 0, -HOJA / 2 + 1.4)), CENTRO.y, PI)
	llega = "calle"


func _a_la_calle(x: float) -> void:
	fuera = to_global(Vector3(x, 0, -HOJA / 2 - 4.0))
	salir()


func al_raso() -> bool:
	return false


func _casco() -> void:
	var suelo := Recursos.tex(Color(.60, .60, .58), "baldosa", 2.4, .35)
	var claro := Recursos.tex(Color(.72, .72, .70), "revoco", 3.0)
	var acero := Recursos.color(Color(.16, .17, .19), .4)
	var vidrio := StandardMaterial3D.new()
	vidrio.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vidrio.albedo_color = Color(.62, .78, .86, .10)
	vidrio.roughness = .05
	vidrio.metallic_specular = .8
	var l := LARGO / 2
	var f := HOJA / 2
	_pared(Vector3(0, -.1, 0), Vector3(LARGO, .2, HOJA), suelo)
	_pared(Vector3(0, TECHO + .15, 0), Vector3(LARGO, .3, HOJA), claro)
	for s: float in [-1.0, 1.0]:
		_pared(Vector3(s * (l + .15), TECHO / 2, 0), Vector3(.3, TECHO, HOJA), claro)
		# ventanales de suelo a techo, con sus montantes
		_pared(Vector3(0, TECHO / 2, s * (f + .05)), Vector3(LARGO, TECHO, .1), null)
		_caja(Vector3(0, TECHO / 2, s * (f + .05)), Vector3(LARGO, TECHO, .04), vidrio).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var t: Array[Transform3D] = []
		for k in 29:
			t.append(Transform3D(Basis().scaled(Vector3(.12, TECHO, .2)), Vector3(-l + k * LARGO / 28.0, TECHO / 2, s * (f + .02))))
		for y: float in [.12, 2.7, 5.0, TECHO - .1]:
			t.append(Transform3D(Basis().scaled(Vector3(LARGO, .12, .2)), Vector3(0, y, s * (f + .02))))
		_vigas(t, acero)
	var techo: Array[Transform3D] = []
	var luces: Array[Transform3D] = []
	for k in 13:
		techo.append(Transform3D(Basis().scaled(Vector3(.22, .45, HOJA)), Vector3(-36.0 + k * 6.0, TECHO - .22, 0)))
	for k in 12:
		for z: float in [-4.6, -.6, 3.4]:
			luces.append(Transform3D(Basis().scaled(Vector3(3.4, .06, .26)), Vector3(-33.0 + k * 6.0, TECHO - .05, z)))
	_vigas(techo, acero)
	_vigas(luces, Recursos.brillo(Color(1, .98, .93), 2.4))
	for x: float in [-30.0, -10.0, 10.0, 30.0]:
		_luz(Vector3(x, 5.2, 0), Color(1, .96, .88), 2.2 if not nivel.noche else 3.2, 16.0)
	for k in 6:      # pilares redondos entre las dos zonas
		var x := -35.0 + k * 14.0
		var c := MeshInstance3D.new()
		var m := CylinderMesh.new()
		m.top_radius = .32
		m.bottom_radius = .32
		m.height = TECHO
		m.radial_segments = 20
		m.material = claro
		c.mesh = m
		c.position = Vector3(x, TECHO / 2, PASO_Z)
		add_child(c)
		_pared(Vector3(x, TECHO / 2, PASO_Z), Vector3(.64, TECHO, .64))
	# mampara baja entre lo público y el embarque, con los arcos en medio
	for s: float in [-1.0, 1.0]:
		_pared(Vector3(s * (l + 4.2) / 2, .6, PASO_Z), Vector3(l - 4.2, 1.2, .08), null, trastos)
		_caja(Vector3(s * (l + 4.2) / 2, .6, PASO_Z), Vector3(l - 4.2, 1.1, .03), vidrio).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_caja(Vector3(s * (l + 4.2) / 2, 1.2, PASO_Z), Vector3(l - 4.2, .05, .07), acero)
	for x: float in ACCESOS:
		_hoja("SALIDA", Vector3(x, 0, -f + .03), Vector3(0, 0, 1))
		_cartel("LLEGADAS" if x > 0 else "SALIDAS", Vector3(x, 3.5, -f + .25), 0.0, .42)


func _vigas(t: Array[Transform3D], mat: Material) -> void:
	var b := BoxMesh.new()
	b.material = mat
	Recursos.multiplicar(self, b, t).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Cartel colgado: letras amarillas sobre negro, como en cualquier aeropuerto.
func _cartel(texto: String, p: Vector3, giro: float, alto := .34) -> Label3D:
	var ancho := texto.length() * alto * .66 + .5
	var m := _caja(p, Vector3(ancho, alto * 1.9, .1), Recursos.color(Color(.03, .03, .035), .5))
	m.rotation.y = giro
	var l := Label3D.new()
	l.text = texto
	l.font_size = 96
	l.pixel_size = alto / 96.0
	l.outline_size = 0
	l.modulate = Color(1, .8, .15)
	l.double_sided = false
	l.position.z = .06
	m.add_child(l)
	return l


func _publico() -> void:
	var azul := Recursos.color(Color(.05, .13, .25), .45)
	# facturación
	for k in 4:
		var x := 11.0 + k * 5.2
		_mostrador(Vector3(x, 0, -1.3), 2.4, azul)
		_pared(Vector3(x + 1.9, .2, -1.1), Vector3(1.0, .4, 1.8), Recursos.color(Color(.09, .09, .1), .7), trastos)
		_cartel("FACTURACIÓN %d" % (k + 1), Vector3(x, 2.9, -1.0), PI, .26)
		if k != 2:
			var n := _persona("civil" if k else "calle", Vector3(x, 0, -.35), 0.0, [123, 97, 0, 131][k])
			n.rotation.y = 0.0
	var venta := Punto.crear("Preguntar por los vuelos", 2.0, 0.0, Color.TRANSPARENT)
	venta.position = Vector3(11, 0, -2.3)
	venta.prioridad = 1
	venta.usado.connect(_informar)
	add_child(venta)
	# cafetería
	var madera := Recursos.tex(Color(.26, .16, .09), "madera", 1.5)
	_mostrador(Vector3(-30, 0, -.9), 5.0, madera)
	_mueble("caja_cobro", Vector3(-28.2, 1.06, -.9), PI)
	_mueble("cafetera", Vector3(-31.2, 1.06, -.75), PI, Vector3.ZERO, .6)
	_mueble("expositor", Vector3(-33.6, 0, -.6), PI, Vector3(1.55, 1.1, .4))
	_cartel("CAFÉ PISTA SUR", Vector3(-30, 3.0, -.5), PI, .34)
	dependiente = _persona("calle", Vector3(-29.4, 0, -.05), 0.0, 66)
	for q: Vector3 in [Vector3(-34.5, 0, -4.2), Vector3(-30.5, 0, -4.6), Vector3(-18.0, 0, -4.4)]:
		_mueble("mesa", q, 0.0, Vector3(1.1, 1.0, 1.1), .82)
		for g: float in [.7, 2.9]:
			_mueble("silla", q + Vector3(0, 0, .95).rotated(Vector3.UP, g), g, Vector3(.42, .9, .42))
	var barra := Punto.crear("Pedir algo", 2.0, 0.0, Color.TRANSPARENT)
	barra.position = Vector3(-29.4, 0, -1.9)
	barra.prioridad = 2
	barra.condicion = func() -> bool: return is_instance_valid(dependiente) and dependiente.ko <= 0.0 and not dependiente.pelea and not dependiente.mente.ocupado()
	barra.usado.connect(_vender)
	add_child(barra)
	# equipaje y plantas
	var tonos := [Color(.45, .06, .05), Color(.05, .05, .06), Color(.08, .2, .35), Color(.5, .38, .1), Color(.16, .3, .2)]
	for k in 9:
		var p: Vector3 = [Vector3(13.2, 0, -2.9), Vector3(13.8, 0, -3.0), Vector3(18.0, 0, -3.1), Vector3(-15.8, 0, -3.5), Vector3(7.0, 0, 4.4), Vector3(-21.0, 0, 4.5), Vector3(28.8, 0, 4.4), Vector3(23.0, 0, -3.0), Vector3(-33.6, 0, -5.2)][k]
		_maleta(p, tonos[k % 5], k * .9)
	for x: float in [-39.5, -13.0, 7.5, 36.0]:
		_mueble("maceta", Vector3(x, 0, -6.4), 0.0, Vector3(.5, 1, .5), 1.3)
	for x: float in [-9.0, 33.5]:
		_mueble("papelera", Vector3(x, 0, -6.3), 0.0, Vector3(.4, .9, .4))
	# arcos
	var gris := Recursos.color(Color(.75, .77, .8), .4)
	for x: float in ARCOS:
		for s: float in [-1.0, 1.0]:
			_pared(Vector3(x + s * .62, 1.1, PASO_Z), Vector3(.16, 2.2, .6), gris)
		_caja(Vector3(x, 2.28, PASO_Z), Vector3(1.4, .18, .6), gris)
		_caja(Vector3(x, 2.28, PASO_Z - .31), Vector3(.3, .07, .02), Recursos.brillo(Color(.1, 1, .3), 2.5))
	for k in 2:
		var g := _persona("guardia", Vector3(-3.9 + k * 7.8, 0, PASO_Z + 1.5), PI, 30 + k)
		g.rotation.y = 0.0
		g.policial = false
	_pared(Vector3(4.0, .45, PASO_Z + .2), Vector3(.7, .9, 2.6), Recursos.color(Color(.12, .12, .13), .6), trastos)


func _maleta(p: Vector3, c: Color, giro := 0.0) -> Node3D:
	var n := Node3D.new()
	n.position = p
	n.rotation.y = giro
	add_child(n)
	for q: Array in [[Vector3(0, .38, 0), Vector3(.44, .62, .24), c, .45], [Vector3(-.12, .86, 0), Vector3(.02, .36, .02), Color(.3, .3, .3), .3], [Vector3(.12, .86, 0), Vector3(.02, .36, .02), Color(.3, .3, .3), .3], [Vector3(0, 1.04, 0), Vector3(.27, .035, .035), Color(.03, .03, .03), .6], [Vector3(0, .035, 0), Vector3(.38, .07, .2), Color(.02, .02, .02), .8]]:
		var m := MeshInstance3D.new()
		m.mesh = Recursos.malla_caja(q[1], Recursos.color(q[2], q[3]))
		m.position = q[0]
		n.add_child(m)
	return n


func _embarque() -> void:
	var azul := Recursos.color(Color(.05, .13, .25), .45)
	for k in 3:
		var x: float = Aeropuerto.PUERTAS[k] * .8 - 3.85 * (1.0 if k == 1 else 0.0)
		_mostrador(Vector3(x + 2.4, 0, HOJA / 2 - 2.0), 1.7, azul)
		_cartel("PUERTA %d · %s" % [k + 1, ["LISBOA", "VUELO PANORÁMICO", "PARÍS"][k]], Vector3(x, 3.1, HOJA / 2 - .35), PI, .3)
		_hoja("EMBARQUE", Vector3(x, 0, HOJA / 2 - .06), Vector3(0, 0, -1))
		var n := _persona("civil", Vector3(x + 2.4, 0, HOJA / 2 - 1.1), 0.0, [97, 123, 131][k])
		if k == 1:
			azafata = n
	var sube := Punto.crear("Subir al vuelo panorámico (25 €)", 1.9, 0.0, Color(.4, .75, 1))
	sube.position = Vector3(-3.85, 0, HOJA / 2 - 1.3)
	sube.prioridad = 2
	sube.usado.connect(_embarcar)
	add_child(sube)
	# bancos mirando a la pista
	for x: float in [-27.0, -20.0, -12.0, 9.0, 16.0, 25.0, 32.0]:
		for z: float in [3.6]:
			_mueble("banco", Vector3(x, 0, z), PI, Vector3(1.9, .9, .7))


func _panel() -> void:
	var negro := Recursos.color(Color(.015, .015, .02), .35)
	_caja(Vector3(0, 4.75, PASO_Z + .2), Vector3(13.4, 3.5, .25), negro)
	for s: float in [-1.0, 1.0]:
		_caja(Vector3(s * 5.0, 6.75, PASO_Z + .2), Vector3(.08, .6, .08), negro)
	for lado: float in [-1.0, 1.0]:      # se lee desde las dos zonas
		for c: Array in [["SALIDAS", -6.35], ["", -5.0], ["", -1.2], ["", 1.0], ["", 2.9]]:
			var l := Label3D.new()
			l.font_size = 64
			l.pixel_size = .0045
			l.double_sided = false
			l.outline_size = 0
			l.line_spacing = 6.0
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
			l.modulate = Color(1, .8, .2)
			l.rotation.y = PI if lado < 0.0 else 0.0
			l.position = Vector3((-c[1] if lado < 0.0 else c[1]), 6.35, PASO_Z + .2 + lado * .14)
			add_child(l)
			panel.append(l)
	_escribir()


## Lo que está haciendo ahora mismo el avión de línea que se ve fuera.
static func estado_linea(a: AvionLinea) -> String:
	if not is_instance_valid(a):
		return "PROGRAMADO"
	return {AvionLinea.ESPERA: "EMBARCADO", AvionLinea.ENTRA: "EN PISTA", AvionLinea.CARRERA: "DESPEGANDO", AvionLinea.SUBE: "EN VUELO", AvionLinea.LEJOS: "EN VUELO",
		AvionLinea.APROXIMA: "ATERRIZANDO", AvionLinea.FRENA: "EN TIERRA", AvionLinea.SALE: "EN TIERRA"}.get(a.fase, "PROGRAMADO")


## Los vuelos de las próximas horas: [hora, destino, vuelo, puerta, estado].
static func vuelos(hora: float, dia: int, cuantos := 6) -> Array:
	var r := []
	var k := int(hora * 60.0) / 35 + dia * 41
	var base := (int(hora * 60.0) / 35) * 35
	var i := 0
	while r.size() < cuantos:
		i += 1
		var sale := base + i * 35 + hash(k + i) % 4 * 5 - 5      # minutos
		var falta := sale - hora * 60.0
		if falta <= 0.0:
			continue
		var tarde := hash((k + i) * 31) % 7 == 0
		var que := "RETRASADO" if tarde and falta > 40.0 else ("ÚLTIMA LLAMADA" if falta < 12.0 else ("EMBARQUE" if falta < 40.0 else "EN HORA"))
		r.append([sale, DESTINOS[(k + i) * 3 % DESTINOS.size()], "AL %d" % (200 + hash((k + i) * 7) % 700), "1" if (k + i) % 2 else "3", que])
	return r


func _escribir() -> void:
	var c := ["HORA\n", "DESTINO\n", "VUELO\n", "PUERTA\n", "ESTADO\n"]
	var fila := func(a: Array) -> void:
		for k in 5:
			c[k] += str(a[k]) + "\n"
	fila.call([Juego.reloj(), "ALMUDENA", "AL 101", "PISTA", estado_linea(nivel.aeropuerto.linea)])
	for v: Array in vuelos(Juego.hora, Juego.dia):
		fila.call(["%02d:%02d" % [int(v[0]) / 60 % 24, int(v[0]) % 60], (v[1] as String).to_upper(), v[2], v[3], v[4]])
	for k in panel.size():
		panel[k].text = c[k % 5]


func _pasajeros() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = Juego.dia * 17 + 5
	var f := func(p: Vector3, giro: float, sem: int) -> Npc:
		var n := _persona("calle", p, giro, sem)
		gente.append(n)
		return n
	for q: Array in [[Vector3(11.3, 0, -3.0), PI], [Vector3(16.2, 0, -3.1), PI], [Vector3(-9.0, 0, 5.6), PI], [Vector3(21.5, 0, 5.7), PI], [Vector3(-29.0, 0, -2.6), PI]]:
		f.call(q[0], q[1], 110 + r.randi() % 80)
	var paseos := [[Vector3(-22, 0, -5.4), Vector3(4, 0, -5.0), Vector3(-6, 0, -3.0)], [Vector3(24, 0, -5.6), Vector3(0, 0, -2.2), Vector3(0, 0, 3.0), Vector3(14, 0, 5.4)], [Vector3(-34, 0, 5.6), Vector3(-6, 0, 2.9), Vector3(20, 0, 5.8)]]
	for k in paseos.size() if Clima.calidad() > 0 else 1:
		var n: Npc = f.call(paseos[k][0], 0.0, 150 + k * 11)
		n.quieto = false
		n.ruta.assign(paseos[k].map(func(p: Vector3) -> Vector3: return to_global(p)))
		n.i_ruta = 1
		n.vel = 1.2
		n.pausa_ruta = 4.0 + k


func _process(dt: float) -> void:
	_reloj -= dt
	if _reloj <= 0.0:
		_reloj = 1.0
		_escribir()
	if Juego.bloqueado:
		return
	_aviso -= dt
	if _aviso <= 0.0 and not _altavoz.playing:
		_aviso = randf_range(24.0, 40.0)
		_dicho = (_dicho + 1 + randi() % (AVISOS.size() - 1)) % AVISOS.size()
		Sonido.voz_en(_altavoz, AVISOS[_dicho][0], AVISOS[_dicho][1])
	# un cuchillo no pasa por el arco sin que se entere nadie
	var j := nivel.jugador
	if is_instance_valid(j) and not _pitado and Juego.objetos.get("cuchillo", 0) > 0 and absf(j.global_position.z - CENTRO.z - PASO_Z) < .5:
		_pitado = true
		Sonido.tocar("alerta", -12.0, 1.4)
		if nivel.noche:
			Juego.sumar_prueba("camaras", 2)
			UI.aviso("El arco pita. Un guardia te mira un segundo de más: +2 de investigación.", true)
		else:
			UI.aviso("El arco pita. Enseñas la placa y te dejan pasar.")


func _informar() -> void:
	var l := estado_linea(nivel.aeropuerto.linea)
	await UI.decir("Azafata", "Buenos días. ¿En qué puedo ayudarle?" if not nivel.noche else "Buenas noches. Ya queda poca gente. ¿Qué necesita?")
	if not is_inside_tree():
		return
	var ops := ["Nada, gracias"]
	for v: Array in vuelos(Juego.hora, Juego.dia, 4):
		ops.append("%02d:%02d · %s · %s · puerta %s · %s" % [int(v[0]) / 60 % 24, int(v[0]) % 60, v[1], v[2], v[3], (v[4] as String).to_lower()])
	ops.append("El avión que hay en la pista · " + l.to_lower())
	var i := await UI.elegir("Próximos vuelos", ops, "Los vuelos regulares están completos. El panorámico sale cuando quieras, por la puerta 2.")
	if i > 0 and is_inside_tree():
		UI.aviso("Completo. Para volar hoy: el panorámico, puerta 2, o el aeroclub.")


func _embarcar() -> void:
	if nivel.perseguido() or nivel.jugador.carga:
		UI.aviso("Ahora no puedes.", true)
		return
	if await UI.elegir("Vuelo panorámico · tienes %d €" % Juego.dinero, ["Ahora no", "Subir (25 €)"], "Una vuelta a la ciudad, el valle y Puerto Claro en asiento de ventanilla. Cerca de un minuto.") != 1 or not is_inside_tree() or not _pagar(25):
		return
	VueloPanoramico.salir(nivel, dato)

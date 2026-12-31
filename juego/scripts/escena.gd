# SPDX-License-Identifier: AGPL-3.0-or-later
extends Nivel
## Escenas narradas con decorado: traición, interrogatorio y juicio, y epílogo del mal final.

var cam := Camera3D.new()
var deriva := Vector3.ZERO
var mira := Vector3.ZERO
var globo: Node3D
var decorado := Node3D.new()
var sirenas: Array[OmniLight3D] = []
var t := 0.0


func _ready() -> void:
	add_child(cam)
	add_child(decorado)
	cam.fov = 50
	cam.make_current()
	ambientar(true, 0.01)
	Sonido.poner_ambiente("ambiente_noche")
	match Juego.fase:
		"traicion": _traicion.call_deferred()
		"error": _error.call_deferred()
		"fin_malo": _fin_malo.call_deferred()


func _process(dt: float) -> void:
	super(dt)
	t += dt
	cam.position += deriva * dt
	if cam.position.distance_to(mira) > 0.1:
		cam.look_at(mira)
	if globo:
		globo.rotate_y(dt * 0.12)
	for k in sirenas.size():
		sirenas[k].light_energy = 6.0 if (int(t * 5) + k) % 2 else 0.0
	for f: Figura in decorado.find_children("*", "Figura", true, false):
		f.animar(dt, 0.0)


func _plano(desde: Vector3, a: Vector3, mov := Vector3.ZERO) -> void:
	cam.position = desde
	mira = a
	deriva = mov
	cam.look_at(a)


func _actor(ropa: String, p: Vector3, giro: float, semilla := 0) -> Figura:
	var f := Figura.new()
	f.vestir(ropa, semilla)
	f.position = p
	f.rotation.y = giro
	decorado.add_child(f)
	return f


func _luz(p: Vector3, c: Color, e: float, r := 12.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = c
	l.light_energy = e
	l.omni_range = r
	decorado.add_child(l)
	return l


func _limpiar() -> void:
	for h in decorado.get_children():
		h.free()
	if clima:
		clima.free()
		clima = null
	sirenas.clear()


func _calle() -> void:
	caja(Vector3(0, -.1, 0), Vector3(80, .2, 80), Recursos.suelo("asfalto", Color(.13, .135, .145), {"girar": 1.0, "roto": .2}, "asfalto2"), decorado)
	if clima == null:
		Clima.crear(self, "lluvia").fijo = true
	for x in [-16, 0, 16]:
		var e := Recursos.modelo("edificio_a" if x else "edificio_d")
		e.position = Vector3(x, 0, -14)
		decorado.add_child(e)
	for k in 2:
		var c := Recursos.modelo("coche", {"carroceria": Color(.8, .82, .85, 0)})
		c.position = Vector3(-5 + 10 * k, 0, -2.5)
		c.rotation.y = .7 - 1.4 * k + PI
		decorado.add_child(c)
		for q in 2:
			var l := _luz(Vector3(-5 + 10 * k, 2.2, -2.5), Color(.15, .3, 1) if (q + k) % 2 else Color(1, .1, .1), 5, 15)
			sirenas.append(l)
	_luz(Vector3(0, 6, 5), Color(1, .7, .4), 3, 16)


func _sala(largo: float, col: Color) -> void:
	caja(Vector3(0, -.1, 0), Vector3(largo, .2, 12), Recursos.tex(Color(.16, .14, .12), "losa", 2.4, .6), decorado)
	caja(Vector3(0, 3, -6), Vector3(largo, 6, .2), Recursos.tex(col, "revoco", 3.0), decorado)
	caja(Vector3(-largo / 2, 3, 0), Vector3(.2, 6, 12), Recursos.tex(col, "revoco", 3.0), decorado)
	caja(Vector3(largo / 2, 3, 0), Vector3(.2, 6, 12), Recursos.tex(col, "revoco", 3.0), decorado)


func _mesa(p: Vector3, tam: Vector3) -> void:
	caja(p + Vector3(0, tam.y / 2, 0), tam, Recursos.tex(Color(.22, .12, .06), "madera", 1.2, .5), decorado)


func _traicion() -> void:
	_calle()
	_actor("asesino", Vector3(0, 0, 3.4), 0)
	_actor("policia", Vector3(.4, 0, -.2), PI, 0)
	_actor("policia", Vector3(-3.4, 0, .4), PI - .5, 4)
	_actor("policia", Vector3(3.8, 0, .4), PI + .5, 5)
	_plano(Vector3(3.4, 1.9, 7.4), Vector3(0, 1.3, 0), Vector3(-.12, 0, -.1))
	await UI.conversar([
		["", "No quedan excusas, ni callejones, ni vidas. Pero no te han encontrado ellos."],
		["Marcos", "Los he llamado yo."],
		["Tú", "Marcos..."],
		["Marcos", "Encontré la capucha en tu taquilla hace un mes. Me dije que habría una explicación. Hoy he dejado de buscarla."],
		["Tú", "Tú sabes a quiénes he matado. Sabes lo que hicieron."]])
	_plano(Vector3(-1.4, 1.7, 2.4), Vector3(.4, 1.6, -.2), Vector3(.04, 0, -.05))
	await UI.conversar([
		["Marcos", "Y sé que ya no parabas por ellos. Te estabas pasando. Te gustaba."],
		["Comisario Salcedo", "Quitadle la placa. Rivas, Duarte: esposadlo."],
		["Tú", "(Rivas. Duarte. Salcedo. Marcos. Cuatro nombres. Tengo mucho tiempo para aprendérmelos.)"]])
	Juego.ir("prision")


func _error() -> void:
	var cat := Juego.prueba_principal()
	var fallo: String = {
		"camaras": "una cámara de un cajero que nunca viste. Once segundos de tu cara sin capucha",
		"cuerpo": "un botón de tu uniforme junto a unos restos",
		"testigos": "una testigo que reconoció tu voz por la radio de la patrulla",
		"compras": "un recibo: plástico, guantes y gasolina, pagados con tu tarjeta la noche de un crimen",
		"coartada": "tu propia coartada. Tres versiones distintas de la misma noche",
		"patron": "un mapa. Todos los crímenes ocurrieron donde no había patrulla, y solo tú hacías los turnos",
	}[cat]
	_sala(10, Color(.13, .17, .17))
	_mesa(Vector3(0, 0, 0), Vector3(2.4, .8, 1.1))
	_actor("policia", Vector3(-1.3, 0, -1.3), PI, 0)
	_actor("traje", Vector3(1.0, 0, -1.6), PI + .3, 4)
	_actor("detenido", Vector3(0, 0, 1.3), 0, 0)
	_luz(Vector3(0, 3.2, 0), Color(.85, 1, .95), 4, 9)
	_plano(Vector3(2.6, 2.0, 4.2), Vector3(-.2, 1.2, -.6), Vector3(-.08, 0, 0))
	await UI.conversar([
		["", "Meses de doble vida. Turnos de doce horas, noches sin dormir. Y al final, un solo error: %s." % fallo],
		["Inspectora Duarte", "No está detenido. Solo queremos aclarar un par de cosas."],
		["Marcos", "Díselo. Diles que es un error. Por favor."]])
	var r := await UI.elegir("Interrogatorio: ¿qué dices?", ["«Quiero un abogado.»", "«Fui yo.»", "«Marcos, mírame. ¿Tú qué crees?»"])
	await UI.conversar([[
		["Inspectora Duarte", "Está en su derecho. No cambiará lo que hay en esta mesa."],
		["Inspectora Duarte", "...Apague la grabadora un segundo. No. Déjela. Que quede todo."],
		["Marcos", "Creo que llevo años desayunando con alguien a quien no conozco."]][r]])
	await UI.fundir(1.0)
	_limpiar()
	_sala(16, Color(.3, .22, .14))
	_mesa(Vector3(0, 0, -4), Vector3(5, 1.7, 1.2))
	_mesa(Vector3(-3, 0, .5), Vector3(2.6, .9, .9))
	_mesa(Vector3(3, 0, .5), Vector3(2.6, .9, .9))
	_actor("traje", Vector3(0, .8, -5), PI, 5)
	_actor("acusado", Vector3(-3, 0, 1.6), 0, 0)
	_actor("traje", Vector3(3, 0, 1.6), 0, 2)
	for k in 7:
		_actor("civil" if k % 3 else "policia", Vector3(-4.5 + k * 1.5, 0, 4.2), 0, 11 + k)
	_luz(Vector3(0, 5, 1), Color(1, .85, .6), 5, 14)
	_plano(Vector3(-4.6, 2.4, 4.0), Vector3(0, 1.5, -3), Vector3(.1, 0, 0))
	UI.fundir(0.0)
	await UI.decir("Fiscal", "Señoría, estas son las pruebas:")
	for k in Juego.pruebas:
		if int(Juego.pruebas[k]) > 0:
			await UI.decir("Fiscal", "%s. Peso en el expediente: %d puntos." % [Juego.CATEGORIAS[k], Juego.pruebas[k]], [Juego.CATEGORIAS[k] + "."])
	await UI.conversar([
		["Jueza", "¿Algo que decir antes de la sentencia?"],
		["Tú", "Que ellos nunca se sentaron en esta silla."],
		["Jueza", "Y usted sí. En eso consiste la justicia. Prisión permanente."]])
	Juego.ir("prision")


func _fin_malo() -> void:
	entorno.background_mode = Environment.BG_COLOR
	entorno.background_color = Color(.005, .006, .012)
	entorno.fog_enabled = false
	globo = Node3D.new()
	decorado.add_child(globo)
	var m := MeshInstance3D.new()
	var e := SphereMesh.new()
	e.radius = 3
	e.height = 6
	e.radial_segments = 48
	e.rings = 24
	e.material = Recursos.color(Color(.05, .09, .16), .6)
	m.mesh = e
	globo.add_child(m)
	var r := RandomNumberGenerator.new()
	r.seed = 12
	for k in 90:
		var d := Vector3(r.randfn(), r.randfn() * .7, r.randfn()).normalized()
		var p := MeshInstance3D.new()
		var b := SphereMesh.new()
		b.radius = .035
		b.height = .07
		b.radial_segments = 8
		b.rings = 4
		b.material = Recursos.brillo(Color(1, .15, .08))
		p.mesh = b
		p.position = d * 3.01
		globo.add_child(p)
	_luz(Vector3(7, 4, 7), Color(.6, .7, 1), 9, 20)
	_plano(Vector3(0, .8, 9.5), Vector3(0, -.8, 0), Vector3(0, 0, -.05))
	await UI.conversar([
		["", "Los cuatro nombres estaban tachados. Esperaste sentir algo. No llegó nada."],
		["Tú", "(No eran ellos cuatro. Es el uniforme. Todos los uniformes.)"],
		["", "Lisboa. Marsella. Nápoles. Un pasaporte distinto en cada frontera, la misma sombra en cada comisaría."],
		["Noticias", "Las policías de treinta países coordinan la mayor búsqueda de la historia. El sospechoso fue uno de los suyos."],
		["", "Empezaste matando a quien escapaba de la ley. Terminaste matando a quien la llevaba puesta. En el espejo ya no queda nadie a quien hacer justicia."],
		["", "Nunca hay un último nombre.\n\nFINAL MALO: LA LISTA INFINITA"]])
	Juego.terminar()

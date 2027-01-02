# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Sucesos extends Node
## Lo que pasa en la calle sin que nadie te lo encargue. De uno en uno, cerca de ti y solo si vas a pie y desocupado.
## Se puede pasar de largo. Quien estaba allí es un vecino del padrón: se acuerda de lo que hiciste y lo cuenta.

const TIPOS := ["tiron", "desmayo", "cartera", "discusion"]
const MAREO := [["Vecina", "¿Me he caído? Qué vergüenza. Desde que matan gente no ceno, y luego pasa esto."], ["Tendera", "Catorce horas de pie en la tienda. El cuerpo me ha pasado la factura, y sin descuento."],
	["Estudiante", "Tres noches sin dormir. No por los exámenes. Por lo que se oye en el portal."], ["Conductor", "Ha sido el calor. Bueno, y las dos tortillas. No se lo diga a mi mujer."]]
const MONEDERO := [["Vecina", "¡Mi cartera! Lo de dentro me da igual. Bueno, no. Pero la foto es lo único que no se puede volver a sacar."], ["Tendera", "¿Y está todo? No, no, si me fío. Es que no estoy acostumbrada."],
	["Estudiante", "Ya la daba por perdida. Estaba pensando en a quién echarle la culpa."], ["Conductor", "Un policía que devuelve dinero. Voy a comprar lotería."]]

var n: Ciudad
var azar := RandomNumberGenerator.new()
var falta := 60.0
var ahora := ""                 ## El que está pasando.
var hechos: Array[String] = []
var permitido := Callable()     ## Cuándo no estorba.


static func poner(c: Ciudad, cuando: Callable) -> Sucesos:
	var s := Sucesos.new()
	s.n = c
	s.permitido = cuando
	s.azar.randomize()
	s.falta = s.azar.randf_range(35.0, 70.0)
	c.add_child(s)
	return s


func _process(dt: float) -> void:
	if ahora != "" or UI.automatico or Juego.bloqueado or not _vale():
		return
	falta -= dt
	if falta <= 0.0:
		lanzar(elegir())


func _vale() -> bool:
	var j := n.jugador
	return j != null and j.coche == null and n.dentro == null and not j.cae and not n.perseguido() and absf(j.global_position.x) < Ciudad.MEDIO and absf(j.global_position.z) < Ciudad.MEDIO and permitido.call()


## Qué viene a cuento: con calor la gente se marea, de madrugada hay miedo, y si anoche pasó algo se discute sobre ello.
func elegir() -> String:
	var p := {"tiron": 1.0, "desmayo": 1.0, "cartera": 1.0, "discusion": .6}
	if Juego.hora > 16.0:
		p.tiron += .8
	if absf(Juego.hora - 14.0) < 2.5 and not n.lluvia:
		p.desmayo += 1.0
	if not Cronica.sonado([], 1).is_empty():
		p.discusion += 1.4
	if n.lluvia:
		p.cartera = .4
	var total := 0.0
	for k: String in p:
		if k in hechos:      # en un mismo día no se repite si queda otra cosa
			p[k] *= .1
		total += p[k]
	var x := azar.randf() * total
	for k: String in p:
		x -= p[k]
		if x <= 0.0:
			return k
	return "cartera"


func lanzar(que: String) -> void:
	ahora = que
	hechos.append(que)
	await call("_" + que)
	ahora = ""
	falta = azar.randf_range(80.0, 150.0)


## Sitio libre de acera a la vista o, si no lo hay, a la vuelta de la esquina. Recorre las aceras de alrededor: si existe, lo encuentra.
func _cerca(minimo: float, maximo: float) -> Vector3:
	var aqui := n.jugador.global_position
	var l: Array[Vector3] = []
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var r := n.acera(Ciudad.ajustar(Ciudad.manzana(aqui) + Vector2i(dx, dz)), 19.2)
			for i in 4:
				var a: Vector3 = r[i]
				var b: Vector3 = r[(i + 1) % 4]
				for k in range(1, int(a.distance_to(b) / 2.5)):
					var p := a.move_toward(b, k * 2.5)
					var d := p.distance_to(aqui)
					if d > minimo and d < maximo:
						l.append(p)
	for k in range(l.size() - 1, 0, -1):
		var o := azar.randi() % (k + 1)
		var x := l[k]
		l[k] = l[o]
		l[o] = x
	var mejor := Vector3.INF
	for p in l:
		if n.libre(p):
			if n.paso_directo(aqui, p):
				return p
			if mejor == Vector3.INF:
				mejor = p
	return mejor


## Un vecino del padrón que no esté ya en la calle. [param vale] recibe su ficha.
static func vecino(c: Ciudad, p: Vector3, vale := Callable()) -> Npc:
	var fuera := {}
	for o in c.peatones:
		if is_instance_valid(o) and o.vecino >= 0:
			fuera[o.vecino] = true
	var l := Padron.todos()
	var desde := randi() % l.size()
	for paso in 2:      # primero, a quien le toca estar por aquí a esta hora
		for k in l.size():
			var v := l[(desde + k) % l.size()]
			if fuera.has(v.id) or vale.is_valid() and not vale.call(v):
				continue
			var s := Padron.sitio(v, Juego.hora)
			var m := Ciudad.manzana(p)
			if paso == 1 or s[2] and maxi(absi(s[1].x - m.x), absi(s[1].y - m.y)) <= 1:
				var x := Npc.crear(c, "calle", p, v.look)
				x.look = v.look
				x.mente = Mente.new(x, v.id)
				x.quieto = true
				Padron.encarnar(x, v.id)
				c.peatones.append(x)
				return x
	return null


## Vuelve a su rutina; la ciudad ya lo mueve como a los demás.
static func soltar(c: Ciudad, x: Npc) -> void:
	if is_instance_valid(x):
		x.quieto = false
		x.ruta = c.acera(Ciudad.ajustar(Ciudad.manzana(x.global_position)), 19.2)
		x.i_ruta = 0
		x.fuera_de_ruta = true
		x.sobra = true


static func suya(x: Npc) -> int:
	return (0 if x.figura.mujer else 2) + x.voz


func _nombre(x: Npc) -> String:
	return Padron.todos()[x.vecino].nombre


## Espera a [param hecho][0] mientras [param sigue] y quede tiempo.
func _esperar(hecho: Array, seg: float, sigue: Callable) -> bool:
	while not hecho[0] and seg > 0.0:
		await n.tick
		if not Juego.bloqueado:
			seg -= get_process_delta_time()
		if not sigue.call():
			return false
	return hecho[0]


func _tiron() -> void:
	var p := _cerca(16.0, 30.0)
	if p == Vector3.INF:
		return
	var v := vecino(n, p, func(f: Dictionary) -> bool: return f.mujer)
	if v == null:
		return
	var s := p + (n.jugador.global_position - p).normalized().rotated(Vector3.UP, PI / 2) * 1.4
	if not n.libre(s):      # al otro lado de ella, o pegado: nunca dentro de un banco o de un árbol
		s = p * 2.0 - s if n.libre(p * 2.0 - s) else p
	var l := Npc.crear(n, "civil", s, 6)
	l.huye = true
	l.vel_carrera = 5.2
	n._cansar(l)
	n.suceso("alboroto", p, 16.0)
	UI.aviso("«¡Mi bolso! ¡Que se lleva mi bolso!» Un hombre echa a correr.")
	var hecho := [false]
	var q := Punto.crear("Agarrarlo", 2.4, 0.0, Color.TRANSPARENT)
	q.prioridad = 2
	l.add_child(q)
	l.add_to_group("historias")
	q.usado.connect(func() -> void: hecho[0] = true)
	var bien := await _esperar(hecho, 75.0, func() -> bool: return is_instance_valid(l) and (l.global_position.distance_to(n.jugador.global_position) < 75.0))
	if not is_instance_valid(l) or not is_instance_valid(v):
		return
	l.remove_from_group("historias")
	if not bien:
		q.queue_free()
		Padron.relacion(v, -1)
		UI.aviso("El del bolso se ha escapado. %s se acordará de quién miraba." % _nombre(v))
		soltar(n, v)
		n._dispersar(l)
		return
	q.queue_free()
	l.huye = false
	l.quieto = true
	await UI.conversar([["Ladrón", "Vale, tenga. Si dentro solo hay caramelos y una estampita. Hasta para robar tengo mala suerte."]])
	Padron.relacion(v, 2)
	v.mente.recuerdo["hablado"] = true
	Padron.presentar(v)
	Cronica.anotar("servicio", Ciudad.barrio(p), {"s": "tiron"})
	UI.aviso("Le devuelves el bolso a %s. En %s lo han visto." % [_nombre(v), Ciudad.barrio(p)])
	Sonido.tocar("exito", -6.0)
	soltar(n, v)
	n._dispersar(l)


func _desmayo() -> void:
	var p := _cerca(12.0, 28.0)
	if p == Vector3.INF:
		return
	var v := vecino(n, p)
	if v == null:
		return
	v._caer(false)
	v.ko = 9999.0
	n.suceso("alboroto", p, 12.0)
	UI.aviso("Alguien se ha desplomado en la acera.")
	var hecho := [false]
	var q := Punto.crear("Atenderlo" if not v.figura.mujer else "Atenderla", 2.4, 3.5).hacer("reanimar")
	v.add_child(q)
	v.add_to_group("historias")
	q.usado.connect(func() -> void: hecho[0] = true)
	var bien := await _esperar(hecho, 90.0, func() -> bool: return is_instance_valid(v) and not v.muerto)
	if not is_instance_valid(v) or v.muerto:
		return
	v.remove_from_group("historias")
	q.queue_free()
	v.ko = 0.0
	v.vida = 1.0
	v.figura.levantar()
	if bien:
		v.mirar_a(n.jugador.global_position, 1.0)
		await UI.conversar([MAREO[suya(v)]])
		Padron.relacion(v, 3)
		v.mente.recuerdo["hablado"] = true
		Padron.presentar(v)
		Cronica.anotar("servicio", Ciudad.barrio(p), {"s": "desmayo"})
		UI.aviso("%s no se va a olvidar de ti." % _nombre(v))
	else:
		UI.aviso("Otros vecinos han ayudado a %s. Ya está en pie." % _nombre(v))
	soltar(n, v)


func _cartera() -> void:
	var p := _cerca(7.0, 18.0)
	if p == Vector3.INF:
		return
	var q := Punto.crear("Recoger la cartera", 1.9, 1.1).hacer("recoger")
	n.poner_punto(q, p)
	var c := n.caja(Vector3(0, .05, 0), Vector3(.13, .03, .10), Recursos.color(Color(.28, .13, .06), .6), q)
	c.position.y = n.altura(p) + .02
	var hecho := [false]
	q.usado.connect(func() -> void: hecho[0] = true)
	var bien := await _esperar(hecho, 110.0, func() -> bool: return q.global_position.distance_to(n.jugador.global_position) < 90.0)
	q.queue_free()
	if not bien:
		return
	var lejos := _cerca(30.0, 62.0)
	var v: Npc = vecino(n, lejos) if lejos != Vector3.INF else null
	if v == null:
		return
	var quien := _nombre(v)
	match await UI.elegir("Una cartera con 60 € y el carné de %s" % quien, ["Buscar a %s y dársela" % quien, "Dejarla en objetos perdidos", "Quedarte el dinero"], "No hay nadie mirando. O eso parece."):
		0:
			var dado := [false]
			var d := Punto.crear("Devolver la cartera", 2.4)
			d.prioridad = 2
			v.add_child(d)
			v.add_to_group("historias")
			d.usado.connect(func() -> void: dado[0] = true)
			UI.aviso("%s anda cerca: búscale en el minimapa, es el rombo violeta." % quien)
			var si := await _esperar(dado, 180.0, func() -> bool: return is_instance_valid(v) and not v.muerto)
			if not is_instance_valid(v):
				return
			v.remove_from_group("historias")
			d.queue_free()
			if si:
				v.mirar_a(n.jugador.global_position, 1.0)
				await UI.conversar([MONEDERO[suya(v)]])
				Padron.relacion(v, 3)
				v.mente.recuerdo["hablado"] = true
				Padron.presentar(v)
				Cronica.anotar("servicio", Ciudad.barrio(v.global_position), {"s": "cartera"})
				UI.aviso("%s lo contará. Con pelos y señales." % quien)
			else:
				UI.aviso("Dejas la cartera en comisaría. Ya la recogerá.")
		1:
			Padron.relacion(v, 1)
			UI.aviso("%s la recogerá mañana. No sabrá quién la encontró." % quien)
		_:
			Juego.dinero += 60
			Padron.relacion(v, -2)
			Juego.fiarse(Ciudad.barrio(p), -1)
			UI.aviso("+60 €. Alguien te ha visto desde una ventana.", true)
	soltar(n, v)


## Dos que se conocen no se ponen de acuerdo sobre el Justiciero. Las frases son las que dirían al preguntarles.
func _discusion() -> void:
	var p := _cerca(14.0, 30.0)
	if p == Vector3.INF:
		return
	var a := vecino(n, p, func(f: Dictionary) -> bool: return not f.lazos.is_empty())
	if a == null:
		return
	var suyos: Array = Padron.todos()[a.vecino].lazos.map(func(l: Array) -> int: return l[0])
	var b := vecino(n, p + Vector3(1.15, 0, 0), func(f: Dictionary) -> bool: return f.id in suyos)
	if b == null:
		b = vecino(n, p + Vector3(1.15, 0, 0))
	if b == null:
		soltar(n, a)
		return
	if suya(a) == suya(b):
		b.voz = 1 - b.voz
	a.mirar_a(b.global_position, 1.0)
	b.mirar_a(a.global_position, 1.0)
	var hecho := [false]
	var q := Punto.crear("Meterte en la discusión", 2.8)
	q.prioridad = 2
	a.add_child(q)
	a.add_to_group("historias")
	q.usado.connect(func() -> void: hecho[0] = true)
	UI.aviso("%s y %s discuten a voces. Hablan del Justiciero." % [_nombre(a), _nombre(b)])
	var bien := await _esperar(hecho, 80.0, func() -> bool: return is_instance_valid(a) and is_instance_valid(b) and not a.muerto and not b.muerto)
	if not is_instance_valid(a) or not is_instance_valid(b):
		return
	a.remove_from_group("historias")
	q.queue_free()
	if bien:
		var va: Dictionary = Padron.todos()[a.vecino]
		var vb: Dictionary = Padron.todos()[b.vecino]
		await UI.conversar([Vecinos.JUSTICIA[suya(a)], Vecinos.DENUNCIA[suya(b)]])
		var r := await UI.elegir("Los dos te miran. Llevas uniforme.", ["Nadie debería decidir quién muere.", "La ley a veces llega tarde.", "Dejen de gritarse. Se conocen de toda la vida."])
		if is_instance_valid(a) and is_instance_valid(b):
			match r:
				0:
					Padron.relacion(a, 1)
					Padron.relacion(b, 1)
					await UI.conversar([Vecinos.CONTRA[suya(a)]])
				1:
					Padron.relacion(a, -1)
					Padron.relacion(b, -1)
					Juego.sumar_prueba("testigos", 2)
					await UI.conversar([Vecinos.FAVOR[suya(b)]])
					UI.aviso("No es lo que esperaban oír de un policía.", true)
				_:
					Padron.relacion(a, 2)
					Padron.relacion(b, 2)
					Juego.fiarse(Ciudad.barrio(p), 1)
					UI.aviso("%s y %s se callan. Luego se ríen." % [va.nombre, vb.nombre])
			for x: Npc in [a, b]:
				if is_instance_valid(x):
					x.mente.recuerdo["hablado"] = true
					Padron.presentar(x)
	soltar(n, a)
	soltar(n, b)

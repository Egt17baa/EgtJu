# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Mente extends RefCounted
## Cabeza de un peatón: carácter, costumbres, lo que percibe y cómo reacciona.
## El cuerpo (moverse, animarse, buscar camino) sigue siendo de Npc.

const CARACTERES := ["miedoso", "curioso", "valiente", "despistado", "curioso", "miedoso"]
const LLAMADA := {"miedoso": 7.0, "curioso": 6.0, "valiente": 4.5, "despistado": 9.0}

var n: Npc
var caracter := "curioso"
var que := ""                  ## Qué hace ahora; vacío = pasear.
var t := 0.0
var prox := 0.0
var reloj := 0.0
var foco := Vector3.ZERO       ## Lo que mira o de lo que huye.
var sitio := Vector3.ZERO
var otro: Npc
var sabe := ""                 ## Lo que ha visto y va a contar.
var con_paraguas := false
var saludo := 0.0
var colgar: Punto
var callado := false           ## Le obligaron a colgar: ya no llamará a nadie.
var _vistos := {}              ## Cuerpos de los que ya sabe.
var replica := 0.0             ## Cuándo le toca contestar en una charla.
var recuerdo := {}             ## Lo que ha vivido contigo: si habéis hablado, de qué, si le has empujado.
var charla: Punto


func _init(npc: Npc, semilla: int) -> void:
	n = npc
	caracter = CARACTERES[semilla % CARACTERES.size()]
	con_paraguas = semilla % 5 < 2
	prox = 4.0 + fposmod(semilla * 3.7, 16.0)
	charla = Punto.crear("Hablar", 2.0, 0.0, Color.TRANSPARENT)
	charla.prioridad = -2
	charla.condicion = func() -> bool: return Vecinos.disponible(n)
	charla.usado.connect(func() -> void: Vecinos.hablar(n))
	n.add_child(charla)


## Está en algo que no debe interrumpirse (ni recolocarlo lejos de la vista).
func ocupado() -> bool:
	return que in ["escapar", "llamar"]


## Al recolocarlo lejos de la vista pasa a ser otra persona.
func renovar() -> void:
	olvidar()
	callado = false
	_vistos.clear()
	recuerdo = {}      # no se vacía: puede ser la memoria de un vecino del padrón
	n.vecino = -1
	charla.texto = "Hablar"
	n.fuera_de_ruta = false


func olvidar() -> void:
	if otro and is_instance_valid(otro) and otro.mente and otro.mente.otro == n:
		otro.mente.otro = null
		otro.mente.que = ""
	otro = null
	que = ""
	sabe = ""
	_soltar_telefono()


func paso(dt: float, jug: Jugador, d: float) -> bool:
	reloj -= dt
	saludo -= dt
	if reloj <= 0.0:
		reloj = .35
		_percibir(jug, d)
	var c := n.nivel.clima
	n.figura.paraguas = con_paraguas and not (n.fijo and n.nivel is Ciudad and n.nivel.dentro) and c != null and c.lloviendo() and que not in ["escapar", "llamar"]
	t -= dt
	match que:
		"escapar":
			if n.i_camino >= n.camino.size():
				n.camino = n.nivel.camino(n.global_position, n.nivel.punto_lejano(foco))
				n.i_camino = 0
			n._seguir(n.vel_carrera, dt)
			if t <= 0.0:
				if sabe != "":
					_llamar()
				else:
					que = ""
		"llamar":
			n.mirar_a(foco, dt)
			n.aviso.text = "LLAMANDO %d" % ceili(maxf(t, 0.0))
			n.aviso.modulate = Color(.5, .85, 1)
			if t <= 0.0:
				var que_vio := sabe
				olvidar()
				sabe = ""
				prox = 30.0
				if que_vio == "cuerpo":
					for m: Npc in n.get_tree().get_nodes_in_group("cadaveres"):
						if m.global_position.distance_to(foco) < 3.0:
							m.set_meta("denunciado", true)
				n.nivel.denuncia(n, que_vio, foco)
		"curiosear":
			if n.global_position.distance_to(foco) > 6.0 and t > 6.0:
				n._ir_a(foco, 2.0, dt, 1.0)
			else:
				n.mirar_a(foco, dt)
			if t <= 0.0:
				que = ""
		"charla":
			if otro == null or not is_instance_valid(otro) or otro.muerto or t <= 0.0:
				olvidar()
			else:
				n.mirar_a(otro.global_position, dt)
				if replica > 0.0:
					replica -= dt
					if replica <= 0.0:
						n.gritar("replica", true)
				if n.global_position.distance_to(otro.global_position) > 1.15:
					n._hacia(otro.global_position, 1.2, dt)
		"refugio":
			if n.global_position.distance_to(sitio) > .4:
				n._hacia(sitio, 3.0, dt)
			else:
				n.mirar_a(sitio + foco, dt)
			if c == null or not c.lloviendo():
				que = ""
		"esperar":
			if n.global_position.distance_to(sitio) > .4:
				n._hacia(sitio, n.vel, dt)
			else:
				n.mirar_a(foco, dt)
				var f := (n.nivel as Ciudad).fase(_cruce, _eje_x)
				if f > 13.0 and f < 17.5:
					que = "cruzar"
					t = 20.0
			if t <= 0.0:
				que = ""
		"cruzar":
			if n._hacia(foco, maxf(n.vel, 1.6), dt) or t <= 0.0:
				que = ""
				var r := (n.nivel as Ciudad).acera(Ciudad.manzana(foco), randf_range(18.4, 20.0))
				if randf() < .5:
					r.reverse()
				var mejor := 0
				for k in 4:
					if r[k].distance_squared_to(foco) < r[mejor].distance_squared_to(foco):
						mejor = k
				n.ruta = r
				n.i_ruta = mejor
		"ir":
			n._ir_a(sitio, n.vel * 1.15, dt, 6.0)
			if n.global_position.distance_to(sitio) < 1.6 or t <= 0.0:
				que = ""
				n.fuera_de_ruta = t <= 0.0
				if t > 0.0:
					n.ruta = (n.nivel as Ciudad).acera(Ciudad.manzana(sitio), 19.3)
					n.i_ruta = 0
					for k in 4:
						if n.ruta[k].distance_squared_to(sitio) < n.ruta[n.i_ruta].distance_squared_to(sitio):
							n.i_ruta = k
		"mirar", "movil":
			n.mirar_a(foco, dt)
			n.figura.telefono = que == "movil"
			if t <= 0.0:
				n.figura.telefono = false
				que = ""
		_:
			prox -= dt
			if prox <= 0.0:
				_costumbre(c)
	return que != ""


## Algo que hacer además de caminar, según el carácter y el tiempo que haga.
func _costumbre(c: Clima) -> void:
	if n.quieto:      # está en una escena: no se marcha
		prox = 5.0
		return
	prox = randf_range(12.0, 34.0)
	var p := n.global_position
	if _cambia_de_sitio():
		return
	if c and c.lloviendo():
		if not con_paraguas and c.a.lluvia > .5 and not n.ruta.is_empty():
			# se arrima a la fachada más cercana hasta que escampe
			var b := Ciudad.centro(Ciudad.manzana(p))
			var dif := p - b
			foco = Vector3(signf(dif.x), 0, 0) if absf(dif.x) > absf(dif.z) else Vector3(0, 0, signf(dif.z))
			sitio = p - foco * maxf(0.0, absf(dif.dot(foco)) - 17.75)
			if absf(dif.x) < 24.0 and absf(dif.z) < 24.0 and not n.fijo and n.nivel.paso_directo(p, sitio):
				que = "refugio"
				n.gritar("lluvia")
		return
	var r := randf()
	if r < .38 and caracter != "despistado" and not n.fijo:
		var cerca := n.nivel.get_tree().get_nodes_in_group("npcs").filter(func(o: Npc) -> bool: return o != n and o.global_position.distance_to(p) < 7.0)
		cerca.sort_custom(func(a: Npc, b: Npc) -> bool: return Padron.lazo(n, a) and not Padron.lazo(n, b))      # primero, los suyos
		for o: Npc in cerca:
			if o.mente and not o.fijo and not o.quieto and o.mente.que == "" and not o.muerto and not o.huye and n.nivel.paso_directo(p, o.global_position):
				que = "charla"
				otro = o
				t = randf_range(8.0, 15.0)
				o.mente.que = "charla"
				o.mente.otro = n
				o.mente.t = t
				n.gritar("charla")
				o.mente.replica = 3.8
				return
	if r < .7:
		que = "movil"
		t = randf_range(4.0, 9.0) * (1.6 if caracter == "despistado" else 1.0)
		foco = p + n.frente() * 3.0
	else:
		que = "mirar"          # un escaparate
		t = randf_range(3.0, 7.0)
		foco = Ciudad.centro(Ciudad.manzana(p))


## Ha cambiado la hora: del trabajo a casa, o a donde queda con los suyos. Si está a la vuelta, va andando y se le ve ir.
func _cambia_de_sitio() -> bool:
	if n.vecino < 0 or n.fijo or not n.nivel is Ciudad:
		return false
	var b: Vector2i = Padron.sitio(Padron.todos()[n.vecino], Juego.hora)[1]
	var d := b - Ciudad.manzana(n.global_position)
	if maxi(absi(d.x), absi(d.y)) not in [1, 2]:
		return false
	que = "ir"
	t = 90.0
	var r := (n.nivel as Ciudad).acera(b, 19.3)
	sitio = r[0]
	for q in r:
		if q.distance_squared_to(n.global_position) < sitio.distance_squared_to(n.global_position):
			sitio = q
	n.fuera_de_ruta = true
	return true


var _cruce := Vector2i.ZERO
var _eje_x := false


## Al llegar a una esquina a veces cruza a la manzana de enfrente, con su semáforo.
func esquina() -> void:
	if randf() > .4 or not n.nivel is Ciudad or n.solo_cerca:
		return
	var b := Ciudad.manzana(n.global_position)
	var c := Ciudad.centro(b)
	var s := Vector2i(1 if n.global_position.x > c.x else -1, 1 if n.global_position.z > c.z else -1)
	_eje_x = randf() < .5         # ¿la calle que cruza va de este a oeste?
	var v := Vector2i(0, s.y) if _eje_x else Vector2i(s.x, 0)
	var a := b + v
	if not Ciudad.existe(a):
		return
	_cruce = Vector2i(b.x + (1 if s.x > 0 else 0), b.y + (1 if s.y > 0 else 0))
	sitio = c + (Vector3(s.x * 19.9, 0, s.y * 21.5) if _eje_x else Vector3(s.x * 21.5, 0, s.y * 19.9))
	foco = c + (Vector3(s.x * 19.9, 0, s.y * 34.6) if _eje_x else Vector3(s.x * 34.6, 0, s.y * 19.9))
	que = "esperar"
	t = 32.0


func empujado(jug: Jugador) -> void:
	if ocupado() or recuerdo.get("empujado") or n.muerto:
		return
	if que == "charla":
		olvidar()
	recuerdo["empujado"] = true
	if not n.nivel.noche:
		Padron.relacion(n, -1)
	que = "mirar"
	t = 2.0
	foco = jug.global_position
	n.gritar("empujon", true)


func _percibir(jug: Jugador, d: float) -> void:
	if ocupado() or n.muerto:
		return
	var v := n.nivel.clima.vision() if n.nivel.clima else 1.0
	for m: Npc in n.nivel.get_tree().get_nodes_in_group("cadaveres"):
		if callado or m.has_meta("denunciado") or _vistos.has(m.get_instance_id()):
			continue
		if m.a_la_vista_de(n, 13.0 * v, 1.0):
			_vistos[m.get_instance_id()] = true
			percibe("cuerpo", m.global_position)
			return
	var cargado := n.nivel.noche and jug.carga != null
	if not callado and jug.coche == null and d < 9.0 * v and (jug.ilegal or cargado) and n.frente().angle_to(jug.global_position - n.global_position) < 1.1 and n.nivel.paso_directo(n.global_position, jug.global_position):
		percibe("carga" if cargado else "raro", jug.global_position)
	elif not n.nivel.noche and d < 3.4 and saludo <= 0.0 and que == "" and jug.coche == null:
		saludo = randf_range(25.0, 60.0)
		var rel := Padron.relacion(n)
		if rel >= 0 and randf() < (.9 if rel > 0 else .5):
			que = "mirar"
			t = 1.8
			foco = jug.global_position
			n.gritar("saluda")


## Un suceso cerca. Lo grave acaba en llamada a la policía; lo demás, según cómo sea cada uno.
func percibe(tipo: String, pos: Vector3) -> void:
	if ocupado() or n.muerto:
		return
	if que == "charla":
		olvidar()
	n.figura.telefono = false
	foco = pos
	n.recalcular = 0.0      # lo de antes ya no vale: camino nuevo
	if n.fijo:      # en un local o a bordo no hay calle por la que huir
		que = "mirar"
		t = 4.0
		if tipo != "trueno" and not otro_golpe():
			n.gritar("mirones" if tipo == "rina" else "susto", true)
		return
	match tipo:
		"ataque", "cuerpo", "raro", "carga", "robo":
			if tipo == "raro" and caracter == "despistado":
				return
			sabe = "" if callado else tipo
			que = "escapar"
			t = {"miedoso": 8.0, "curioso": 3.5, "valiente": 2.0, "despistado": 5.0}[caracter]
			n.camino = PackedVector3Array()
			n.i_camino = 0
			n.fuera_de_ruta = true
			n.gritar("susto", true)
		"choque", "alboroto":
			n.fuera_de_ruta = true
			if caracter == "miedoso":
				que = "escapar"
				t = 3.5
				n.camino = PackedVector3Array()
				n.i_camino = 0
			elif caracter == "despistado":
				que = "mirar"
				t = 3.0
			else:
				que = "curiosear"
				t = randf_range(9.0, 15.0)
		"rina":
			if otro_golpe():
				return
			n.fuera_de_ruta = true
			n.gritar("mirones", true)
			if caracter == "miedoso":
				sabe = "" if callado else "raro"
				que = "escapar"
				t = 5.0
				n.camino = PackedVector3Array()
				n.i_camino = 0
			else:
				que = "curiosear"
				t = randf_range(6.0, 11.0)
		"trueno":
			if caracter == "miedoso" and que == "":
				n.fuera_de_ruta = true
				que = "escapar"
				t = 1.6


## Quien está en la pelea no la mira desde fuera.
func otro_golpe() -> bool:
	return n.pelea or n.ko > 0.0 or n.vida < 1.0 or que == "curiosear"


func _llamar() -> void:
	que = "llamar"
	# en los barrios donde se fían de ti dudan más antes de llamar
	# y donde hay miedo, menos
	var b := Ciudad.barrio(n.global_position)
	t = LLAMADA[caracter] * (1.0 + .15 * int(Juego.confianza.get(b, 0))) * (1.0 - .3 * Cronica.miedo(b))
	n.figura.telefono = true
	n.gritar("telefono", true)
	colgar = Punto.crear("Obligarle a colgar", 2.4, .9, Color.TRANSPARENT).hacer("amenaza")
	n.add_child(colgar)
	colgar.usado.connect(func() -> void:
		olvidar()
		callado = true
		que = "escapar"
		t = 9.0
		n.gritar("calla", true)
		n.nivel.callado(n))


func _soltar_telefono() -> void:
	n.figura.telefono = false
	n.aviso.text = ""
	if colgar and is_instance_valid(colgar):
		colgar.queue_free()
	colgar = null

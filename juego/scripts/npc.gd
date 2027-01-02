# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Npc extends Node3D
## Personaje no jugable: pasea, vigila, persigue o huye. Se guía por la rejilla del nivel y, cerca del jugador, ocupa sitio:
## ni atraviesa a otros ni a las cosas.

const CUERPO := .26            ## Radio con el que choca.
const HUECO := .56             ## Distancia mínima entre dos personas.

var nivel: Nivel
var nombre := ""
var figura := Figura.new()
var ruta: Array[Vector3] = []
var i_ruta := 0
var vel := 1.4
var vel_carrera := 5.3
var espera := 0.0
var pausa_ruta := 0.0          ## Segundos parado en cada punto de la ruta.

var vigila := false
var alcance := 14.0
var angulo := 0.6
var alerta := 0.0
var rapidez := 1.0             ## Velocidad a la que se llena la alerta.
var persigue := false
var huye := false
var investiga := Vector3.INF
var t_investiga := 0.0
var sin_ver := 0.0
var muerto := false
var quieto := false

var mente: Mente               ## Solo los peatones.
var policial := false
var solo_cerca := false         ## Paseante del campo o la playa: lejos del jugador no gasta nada.
var fijo := false               ## Está en un interior o a bordo: no se asienta en la calle.
var recinto := Rect2()          ## Si está fijo y tiene uno (x, z vistos desde [member base]), no sale de él.
var base := Transform3D()
var vida := 1.0
var ko := 0.0                  ## Segundos que le quedan en el suelo.
var pelea := false
var suelta := Callable()       ## Qué pasa si lo dejas fuera de combate.
var _t_pega := 0.0
var _pega_en := 0.0
var _aturdido := 0.0
var _t_pelea := 0.0
var timbre := 0                ## 1: lo dice otra persona, con otra voz.
var voz := 0                   ## Cuál de las dos voces de su sexo tiene.
var _rodeo := 0.0              ## Hacia qué lado esquiva a quien tiene delante.
var _reloj_rodeo := randf() * .3
var puntos_busca: Array[Vector3] = []   ## Sitios que aún quiere registrar.
var _reloj_cuerpos := 0.0
var sobra := false                ## Vino por un suceso: al alejarse se quita.
var look := -1                  ## Cuál de los aspectos de civil lleva.
var vecino := -1                ## Su número en el [Padron]; -1, alguien de paso.
var fuera_de_ruta := false     ## Salió corriendo: vuelve por la calle, no a través de las casas.
var seguir_a: Node3D           ## Acompaña a alguien.
var seguir_vel := 1.75
var seguir_dist := 2.4
var seguir_guarda := false     ## Va detrás y mira hacia atrás.

var camino := PackedVector3Array()
var i_camino := 0
var recalcular := 0.0
var cono: Cono
var aviso := Label3D.new()
var velocidad_real := 0.0
var globo: Label3D
var garganta: AudioStreamPlayer3D
static var _ultimo_grito := -99.0
var _quiere := Vector3.ZERO    ## Hacia dónde intenta ir en este paso, en m/s.
var _lado := 0.0               ## Por qué lado rodea el obstáculo que toca.
var _atasco := 0.0
static var _cuadro := -1
static var _cerca := {}        ## Casilla de 1 m -> personajes, rehecho en cada paso de física.
static var _tacto: PhysicsShapeQueryParameters3D

const FRASES := {
	"ocupado": [["Vecina", "Ahora no, que estoy pendiente de otra cosa."], ["Tendera", "Luego hablamos, ¿sí?"], ["Estudiante", "Un segundo, que ando liado."], ["Conductor", "No es buen momento, de verdad."],
		["Vecina", "Ya he contado todo lo que sabía."], ["Tendera", "Haga lo suyo, que yo hago lo mío."], ["Estudiante", "Todo bien. Más o menos."], ["Conductor", "¿Sigue usted aquí? Menos mal."]],
	"companero": [["Policía", "Sin novedad por aquí. Y que dure."], ["Agente", "¿Te queda mucho de turno? A mí, una vida."], ["Patrullera", "Ojo esta semana. Duarte está revisando todos los partes."],
		["Policía", "Anoche otra vez doblando turno. Mi mujer ya me presenta como su primo."], ["Agente", "Si ves a Marcos, dile que me debe un café."], ["Patrullera", "Tú también tienes cara de no haber dormido."]],
	"saluda": [["Vecina", "Buenos días, agente."], ["Tendera", "Con usted aquí me quedo más tranquila."], ["Estudiante", "Eh, agente. ¿Todo bien por el barrio?"], ["Conductor", "Buenas. Mucho trabajo, ¿no?"],
		["Vecina", "¿Ya ha desayunado, agente? Tiene mala cara."], ["Tendera", "A ver si duerme más, hombre de Dios."], ["Estudiante", "Bonita placa. ¿Pesa mucho?"], ["Conductor", "Oiga, el semáforo de la esquina lleva tres días en rojo."]],
	"lluvia": [["Vecina", "¡Vaya manera de llover!"], ["Tendera", "Ay, la colada."], ["Estudiante", "Genial. Me voy a empapar."], ["Conductor", "Esto no para en toda la noche."]],
	"charla": [["Vecina", "Dicen que es uno solo. Que lo hace por justicia."], ["Tendera", "Mi hijo ya no sale de noche."], ["Estudiante", "Pues a mí me dan más miedo los otros."], ["Conductor", "La policía no tiene ni idea."],
		["Vecina", "¿Y si un día se equivoca de hombre?"], ["Tendera", "A mí me da que lo conocemos todos."], ["Estudiante", "Si sabemos que son culpables, ¿por qué estaban libres?"], ["Conductor", "Siempre actúa cuando cambian el turno. Piénsalo."],
		["Vecina", "He vuelto a dejar la luz del portal encendida."], ["Tendera", "Ayer conté siete coches patrulla. Antes no pasaba ni uno."], ["Estudiante", "El miedo vende más periódicos que la verdad."], ["Conductor", "Ahora todos miran hacia atrás al caminar. ¿Te has fijado?"],
		["Vecina", "El domingo crucé el puente solo por ver el mar."], ["Tendera", "Han subido el café otra vez. Eso sí que es un crimen."], ["Estudiante", "En el Salto del Ciervo no hay cobertura. Es lo mejor que tiene."], ["Conductor", "Anoche vi luces en un barco, en mitad del estrecho."], ["Vecina", "Mi hermana vive en Puerto Claro y dice que allí se duerme."], ["Tendera", "Las chicas de Malasombra saben más que toda la comisaría."], ["Estudiante", "Dicen que el asesino es alguien a quien saludamos todos los días."], ["Conductor", "Yo ya no recojo a nadie con capucha."]],
	"replica": [["Vecina", "No digas esas cosas en la calle."], ["Tendera", "Calla, calla. Que las paredes oyen."], ["Estudiante", "Puede. Pero eso no lo hace justo."], ["Conductor", "Yo solo quiero llegar vivo a casa."],
		["Vecina", "Alguien tendrá que hacer algo, digo yo."], ["Tendera", "Pues a mí esa idea no me deja dormir."], ["Estudiante", "¿Y qué harías tú en su lugar?"], ["Conductor", "Eso mismo le dije yo a mi mujer."],
		["Vecina", "Pues a mí eso me quita el sueño."], ["Tendera", "Anda, anda. Siempre dices lo mismo."], ["Estudiante", "Alguien tendría que escribir sobre esto."], ["Conductor", "Con este tiempo, lo que apetece es un bar."]],
	"empujon": [["Vecina", "¡Oiga! ¿Es que no mira?"], ["Tendera", "¡Cuidado, hombre!"], ["Estudiante", "¡Eh! Que estoy aquí."], ["Conductor", "¿Qué prisa llevas?"]],
	"susto": [["Vecina", "¡Ay, Dios mío!"], ["Tendera", "¡Policía!"], ["Estudiante", "¡Corre, corre!"], ["Conductor", "¡Socorro!"]],
	"telefono": [["Vecina", "¿Policía? Acabo de ver algo horrible. Vengan, rápido."], ["Tendera", "Hay un hombre en el suelo. No se mueve."], ["Estudiante", "Oiga, manden a alguien ya. Han atacado a una persona."], ["Conductor", "¿Emergencias? Aquí pasa algo muy raro."]],
	"calla": [["Vecina", "No diré nada. Se lo juro."], ["Tendera", "Tengo nietos. Por favor."], ["Estudiante", "Vale, vale. Yo no he visto nada."], ["Conductor", "Tranquilo. Ya cuelgo."]],
	"golpeado": [["Vecina", "¡Me ha pegado! ¡Este hombre me ha pegado!"], ["Tendera", "¡Ay! ¡Socorro, que me matan!"], ["Estudiante", "¡Pero qué haces! ¿Estás loco?"], ["Conductor", "¡Mi cara! ¡Llamad a alguien!"]],
	"pelea": [["Vecina", "¿A mí? Yo he criado a cuatro chicos, majo."], ["Tendera", "Ven aquí, que te vas a enterar."], ["Estudiante", "¿Quieres bronca? Pues la vas a tener."], ["Conductor", "Te has equivocado de hombre, amigo."],
		["Vecina", "A mi edad ya no me asusta nadie."], ["Tendera", "¡Con la escoba te daba yo!"], ["Estudiante", "Hice dos años de boxeo. Avisado quedas."], ["Conductor", "Llevo todo el día conduciendo. Me vienes de perlas."]],
	"rendicion": [["Vecina", "Vale, vale. Ya está. Ya está."], ["Tendera", "Déjeme en paz, por lo que más quiera."], ["Estudiante", "¡Para! Me rindo. Para ya."], ["Conductor", "Suficiente. Tú ganas."]],
	"levanta": [["Vecina", "Ay, la cabeza. Esto lo va a saber todo el barrio."], ["Tendera", "¿Dónde estoy? Ay, Señor."], ["Estudiante", "Estás enfermo, tío."], ["Conductor", "Me acordaré de tu cara."]],
	"mirones": [["Vecina", "¡Que se matan! ¡Separadlos!"], ["Tendera", "¡Basta ya, que hay niños!"], ["Estudiante", "¡Dale! No, espera. ¡Parad!"], ["Conductor", "Yo no me meto. Pero lo estoy viendo."]],
	"atropello": [["Vecina", "¡Que me mata!"], ["Tendera", "¡Animal!"], ["Estudiante", "¡Eh! ¡Casi me atropellas!"], ["Conductor", "¡Mira por dónde vas!"]],
	"sospecha": [["Policía", "¿Quién anda ahí?"], ["Agente", "He oído algo."], ["Patrullera", "Voy a echar un vistazo."]],
	"persigue": [["Policía", "¡Se escapa! ¡Cortadle el paso!"], ["Agente", "¡Eh, tú! ¡Alto!"], ["Patrullera", "¡Va hacia ti! ¡Rodéalo!"]],
	"pierde": [["Policía", "Lo he perdido. Registrad la zona."], ["Agente", "No puede estar lejos."], ["Patrullera", "Mirad en los callejones."]],
	"nada": [["Policía", "Nada. Habrá sido un gato."], ["Agente", "Aquí no hay nadie."], ["Patrullera", "Falsa alarma. Sigo la ronda."]],
	"cadaver": [["Policía", "¡Aquí hay un cuerpo! ¡Que venga todo el mundo!"], ["Agente", "Dios... Central, tenemos otro."], ["Patrullera", "¡Un cuerpo! ¡Acordonad la calle!"]],
}


static func crear(n: Nivel, ropa: String, pos: Vector3, semilla: int) -> Npc:
	var x := Npc.new()
	x.nivel = n
	x.add_child(x.figura)
	x.figura.vestir(ropa, semilla)
	x.voz = semilla / 2 % 2
	x.timbre = semilla / 4 % 2
	x.policial = ropa in ["policia", "guardia"]
	x.position = pos
	x.aviso.position.y = 2.25
	x.aviso.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	x.aviso.font_size = 96
	x.aviso.outline_size = 20
	x.aviso.pixel_size = 0.006
	x.aviso.no_depth_test = true
	x.add_child(x.aviso)
	x.add_to_group("npcs")
	n.add_child(x)
	if n is Ciudad:
		x._responder_a_todos()
	return x


## Nadie se queda mudo: quien no tiene conversación propia (agentes, gente de un servicio) suelta al menos una frase.
func _responder_a_todos() -> void:
	var q := Punto.crear("Saludar", 2.0, 0.0, Color.TRANSPARENT)
	q.prioridad = -3
	q.condicion = func() -> bool: return mente == null and ko <= 0.0 and not muerto and not pelea and not huye and not figura.desplome and velocidad_real < 2.5 and not nivel.perseguido() and not (nivel.noche and (policial or nivel.get("objetivo_npc") == self)) and (Vecinos.en_pruebas or not UI.automatico)
	q.usado.connect(func() -> void:
		mirar_a(nivel.jugador.global_position, 1.0)
		_ultimo_grito = -99.0
		gritar("companero" if policial else "ocupado"))
	add_child(q)


## Recibe un puñetazo del jugador.
func encajar(d: float, jug: Jugador) -> void:
	if muerto or ko > 0.0:
		return
	var primera: bool = vida >= 1.0 and not pelea
	vida -= d
	_aturdido = .32
	_pega_en = 0.0
	figura.impacto = 1.0
	Sonido.tocar("punetazo", -3.0, randf_range(.9, 1.12))
	var atras := (global_position - jug.global_position).slide(Vector3.UP).normalized() * .22
	golpe = atras * 13.0 + Vector3.UP * .5
	if fijo or nivel.libre(global_position + atras):
		global_position += atras if not fijo else Vector3.ZERO
	if mente:
		mente.olvidar()
		# de noche no sabe que eras tú
		var k := "asaltado" if nivel.noche else "golpeado"
		if int(mente.recuerdo.get(k, -1)) != Juego.dia:
			mente.recuerdo[k] = Juego.dia
			if not nivel.noche:
				Padron.relacion(self, -3)
	if primera and not has_meta("rival"):
		nivel.agresion(self)
	nivel.suceso("rina", global_position, 13.0, true)
	if vida <= 0.0:
		_caer()
		return
	if vigila and persigue == false and not fijo:
		alerta = 1.0
		nivel.alertado(self)
		return
	if not mente:
		return
	if primera and not pelea:
		var c := mente.caracter
		if c == "valiente" or (c != "miedoso" and randf() < .5):
			retar()
		else:
			gritar("golpeado", true)
			if not fijo:
				mente.percibe("raro", jug.global_position)
	elif pelea and vida < .34 and not has_meta("rival") and randf() < .6:
		_rendirse(jug)


## Planta cara: levanta los puños y va a por ti.
func retar() -> void:
	if pelea or muerto or ko > 0.0:
		return
	pelea = true
	_t_pelea = 0.0
	recalcular = 0.0
	_t_pega = randf_range(.5, 1.0)
	add_to_group("pelean")
	gritar("pelea", true)


func _dejar_pelea() -> void:
	pelea = false
	_pega_en = 0.0
	figura.guardia = 0.0
	remove_from_group("pelean")


func _rendirse(jug: Jugador) -> void:
	_dejar_pelea()
	gritar("rendicion", true)
	nivel.vencido(self, false)
	if not fijo:
		mente.percibe("raro", jug.global_position)


var golpe := Vector3.ZERO        ## Hacia dónde lo tira lo último que le ha dado.


func _caer(a_golpes := true) -> void:
	_dejar_pelea()
	ko = 26.0
	figura.impacto = 0.0
	figura.guardia = 0.0
	figura.animar(0.0, 0.0)
	_desplomar(.92 if a_golpes else .35)
	aviso.text = ""
	if a_golpes or nivel.coordinados:
		nivel.vencido(self, true)
	if suelta.is_valid():
		suelta.call()


## Lo tumba el golpe recibido; sin golpe, las piernas ceden y se va de bruces.
func _desplomar(arriba: float) -> void:
	figura.desplomar(self, nivel, golpe if golpe != Vector3.ZERO else frente() * 1.3, arriba)
	golpe = Vector3.ZERO


func _en_el_suelo(dt: float) -> void:
	ko -= dt
	if ko < 1.3 and figura.cerrados:
		figura.incorporar()
	if not figura.cerrados:
		figura.animar(dt, 0.0)
	if ko > 0.0:
		return
	ko = 0.0
	vida = .6
	if figura.cerrados or figura.desplome:
		figura.levantar()
	gritar("levanta", true)
	if mente and not fijo:
		mente.percibe("raro", nivel.jugador.global_position)


func _pelear(dt: float, jug: Jugador, d: float) -> void:
	_t_pelea += dt
	if d > 13.0 or jug.coche or _t_pelea > 60.0:
		_dejar_pelea()
		if mente and not fijo and not has_meta("rival"):
			mente.percibe("raro", jug.global_position)
		return
	figura.guardia = move_toward(figura.guardia, .7, dt * 4.0)
	mirar_a(jug.global_position, dt * 2.0)
	if _aturdido > 0.0:
		_aturdido -= dt
		return
	if d > 1.25:
		if fijo:
			if d < 3.5:
				global_position = global_position.move_toward(Vector3(jug.global_position.x, global_position.y, jug.global_position.z), dt * 1.6)
		else:
			_ir_a(jug.global_position, 3.4 if d > 3.0 else 2.0, dt, .4)
	if _pega_en > 0.0:       # el golpe se ve venir: da tiempo a cubrirse o apartarse
		_pega_en -= dt
		if _pega_en <= 0.0:
			if d < 1.75:
				jug.encajar(.13, global_position)
			else:
				Sonido.tocar("paso", -14.0, 1.7)
		return
	_t_pega -= dt
	if _t_pega <= 0.0 and d < 1.6:
		_t_pega = randf_range(.9, 1.9)
		_pega_en = .2
		figura.pegar("R" if randf() < .6 else "L", randf() < .3)


func vigilar(alc: float, ang: float, rap: float) -> Npc:
	vigila = true
	alcance = alc
	angulo = ang
	rapidez = rap
	cono = Cono.new()
	add_child(cono)
	add_to_group("vigilantes")
	return self


## Deja de contar como vigilante: ni cono, ni sospechas pendientes.
func dejar_de_vigilar() -> void:
	vigila = false
	alerta = 0.0
	investiga = Vector3.INF
	aviso.text = ""
	remove_from_group("vigilantes")
	if cono:
		cono.queue_free()
		cono = null


func frente() -> Vector3:
	return -global_basis.z


func morir() -> void:
	muerto = true
	persigue = false
	figura.visible = true
	aviso.text = ""
	if pelea:
		_dejar_pelea()
	var ya := ko > 0.0 and figura.desplome != null      # ya estaba en el suelo: ahí se queda
	ko = 0.0
	if not ya:
		figura.levantar()
	figura.guardia = 0.0
	if cono:
		cono.queue_free()
		cono = null
	remove_from_group("vigilantes")
	if not ya:
		figura.animar(0.0, 0.0)
		_desplomar(.8)
	add_to_group("cadaveres")
	if mente:
		mente.olvidar()


func agachar(si := true) -> void:
	figura.agachado = 1.0 if si else 0.0


func mirar_a(p: Vector3, dt: float) -> void:
	var dif := p - global_position
	if absf(dif.x) + absf(dif.z) > .05:
		rotation.y = lerp_angle(rotation.y, atan2(-dif.x, -dif.z), minf(dt * 5.0, 1.0))


## Este cuerpo tirado, ¿lo ve [param otro]?
func a_la_vista_de(otro: Npc, alc: float, ang: float) -> bool:
	if not muerto or not visible or get_parent() != nivel:
		return false
	var dif := global_position - otro.global_position
	dif.y = 0.0
	return dif.length() < alc and otro.frente().angle_to(dif) < ang and nivel.paso_directo(otro.global_position, global_position)


## Voz y rótulo sobre la cabeza. Las frases corrientes se espacian para que la calle no sea un gallinero.
func gritar(tipo: String, urgente := false) -> void:
	var ahora := Time.get_ticks_msec() / 1000.0
	var j := nivel.jugador
	if j == null or global_position.distance_to(j.global_position) > (34.0 if urgente else 18.0) or ahora - _ultimo_grito < (.8 if urgente else 5.0):
		return
	var ops: Array = FRASES[tipo]
	var agentes: bool = ops[0][0] == "Policía"
	var f: Array = ops[randi() % (ops.size() / 3) * 3 + (2 if figura.mujer else voz)] if agentes else ops[randi() % (ops.size() / 4) * 4 + (0 if figura.mujer else 2) + voz]
	if not agentes and timbre == 1:
		f = [Vecinos.OTRA_VOZ[f[0]], f[1]]
	_ultimo_grito = ahora
	if tipo in ["susto", "cadaver", "golpeado", "atropello"]:
		nivel.sobresalto(global_position)
	if globo == null:
		globo = Label3D.new()
		globo.position.y = 2.05
		globo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		globo.font_size = 40
		globo.outline_size = 12
		globo.pixel_size = 0.0045
		globo.width = 620
		globo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		globo.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		globo.modulate = Color(1, .97, .88)
		add_child(globo)
		garganta = AudioStreamPlayer3D.new()
		garganta.position.y = 1.6
		garganta.unit_size = 5.0
		garganta.max_distance = 45.0
		add_child(garganta)
	globo.text = f[1]
	Sonido.voz_en(garganta, f[0], f[1], figura)
	get_tree().create_timer(3.2, false).timeout.connect(func() -> void:
		if globo.text == f[1]:
			globo.text = "")


## Va a mirar varios sitios alrededor de donde se vio algo por última vez.
func registrar(pos: Vector3, cuantos := 3) -> void:
	puntos_busca = nivel.puntos_de_busca(pos, cuantos)
	investigar(pos)
	t_investiga = -global_position.distance_to(pos) / 3.0      # el plazo cuenta desde que llega


func investigar(pos: Vector3) -> void:
	if not muerto and not persigue:
		if investiga == Vector3.INF:
			t_investiga = 0.0
			recalcular = 0.0
			espera = 0.0
		investiga = pos


var _sobra := 0.0
var _paso := randi() % 12        ## Repartidos: no les toca a todos en el mismo fotograma.


func _ritmo(d: float) -> int:
	if d < 28.0 or nivel.jugador.mira:      # con los prismáticos lo lejano se ve de cerca
		return 1
	if persigue or pelea or huye or vigila or investiga != Vector3.INF or d < 60.0:
		return 2
	return 3 if d < 110.0 else 6


func _physics_process(dt: float) -> void:
	if muerto:
		return
	var jug := nivel.jugador
	if Juego.bloqueado or jug == null:
		figura.animar(dt, 0.0)
		return
	var d := global_position.distance_to(jug.global_position)
	if ko > 0.0:
		_en_el_suelo(dt)
		return
	# los lejanos piensan y se mueven a menos pasos, con el tiempo acumulado: a esa distancia no se aprecia
	_sobra += dt
	_paso += 1
	if _paso % _ritmo(d) != 0:
		return
	dt = _sobra
	_sobra = 0.0
	if solo_cerca and d > 150.0:
		figura.visible = false
		return
	if vigila:
		_mirar(dt, jug, d)
	if vigila and nivel.coordinados and not persigue:
		_buscar_cuerpos(dt)
	var antes := global_position
	_quiere = Vector3.ZERO
	if persigue:
		# de noche, quien te pierde va a donde alguien te vio por última vez, no a donde estás
		var a_ciegas := nivel.coordinados and sin_ver > 1.2 and nivel.visto_en != Vector3.INF
		_ir_a(nivel.visto_en if a_ciegas else jug.global_position, vel_carrera, dt, 0.35)
		if d < 1.5 and (jug.coche == null or absf(jug.coche.rapidez) < 3.0):
			nivel.pillado(self)
	elif pelea:
		_pelear(dt, jug, d)
	elif mente and mente.paso(dt, jug, d):
		pass
	elif huye:
		if i_camino >= camino.size():
			camino = nivel.camino(global_position, nivel.punto_lejano(jug.global_position))
			i_camino = 0
		_seguir(vel_carrera, dt)
	elif investiga != Vector3.INF:
		var parado := espera > 0.0
		if parado:       # se para a mirar entre un sitio y otro
			espera -= dt
			rotate_y(sin(espera * 5.0) * dt * 2.4)
		else:
			_ir_a(investiga, 3.2, dt, 1.0)
		t_investiga += dt
		var sin_paso := not parado and i_camino >= camino.size() and not nivel.paso_directo(global_position, investiga)
		if global_position.distance_to(investiga) < 2.0 or t_investiga > 14.0 or sin_paso:
			investiga = Vector3.INF
			recalcular = 0.0
			espera = 2.5
			if not puntos_busca.is_empty():
				espera = 1.1
				t_investiga = 0.0
				investiga = puntos_busca.pop_front()
			elif policial:
				gritar("nada")
	elif is_instance_valid(seguir_a):
		var p := seguir_a.global_position
		if seguir_guarda:
			p += seguir_a.global_basis.z * 1.5
		if global_position.distance_to(p) > seguir_dist:
			_ir_a(p, seguir_vel, dt, .6)
		elif seguir_guarda:
			mirar_a(global_position + seguir_a.global_basis.z, dt)
	elif espera > 0.0:
		espera -= dt
		if vigila:
			rotate_y(sin(espera * 2.0) * dt * 0.9)
	elif not ruta.is_empty() and not quieto:
		var vel := vel * (1.45 if mente and not figura.paraguas and nivel.clima and nivel.clima.lloviendo() else 1.0)
		# un vigilante que se ha salido de su ronda vuelve por la calle, no a través de los edificios
		if (vigila or fuera_de_ruta) and not nivel.paso_directo(global_position, ruta[i_ruta]):
			_ir_a(ruta[i_ruta], vel, dt, 1.0)
		elif _hacia(ruta[i_ruta], vel, dt):
			i_ruta = (i_ruta + 1) % ruta.size()
			espera = pausa_ruta
			fuera_de_ruta = false
			if mente:
				mente.esquina()
	_separarse(jug, d)
	if fijo:
		if pelea or investiga != Vector3.INF:
			_solidez(dt)
		if recinto.has_area():
			var l := base.affine_inverse() * global_position
			global_position = base * Vector3(clampf(l.x, recinto.position.x, recinto.end.x), l.y, clampf(l.z, recinto.position.y, recinto.end.y))
	else:
		if d < 45.0:
			_solidez(dt, d < 14.0 or _paso % 2 == 0)
			if ko > 0.0:
				return
		_apartarse(jug, dt)
		global_position.y = maxf(nivel.suelo(global_position), -.9)
	velocidad_real = lerpf(velocidad_real, antes.distance_to(global_position) / maxf(dt, 0.001), 0.3)
	figura.visible = d < 110.0
	if d < 6.0:
		# quien se pone entre la cámara y el protagonista deja de dibujarse
		if jug.camara.global_position.distance_to(global_position + Vector3(0, 1.45, 0)) < 1.05:
			figura.visible = false
		var l := to_local(jug.global_position)
		figura.mirada = atan2(-l.x, -l.z) if l.z < .6 and jug.coche == null and (mente or persigue) and not huye else 0.0
	else:
		figura.mirada = 0.0
	if figura.visible:
		figura.position.y = move_toward(figura.position.y, 0.0 if fijo else nivel.altura(global_position), dt * .6)
		figura.animar(dt, velocidad_real)
	if cono:
		cono.visible = d < 45.0
		if cono.visible:
			cono.actualizar(dt, global_position, frente(), alcance * nivel.vision_clima(), angulo, 1.0 if persigue else alerta)


func _buscar_cuerpos(dt: float) -> void:
	_reloj_cuerpos -= dt
	if _reloj_cuerpos > 0.0:
		return
	_reloj_cuerpos = .4
	for m: Npc in get_tree().get_nodes_in_group("cadaveres"):
		if m.a_la_vista_de(self, alcance * (nivel.clima.vision() if nivel.clima else 1.0), maxf(.9, angulo)):
			nivel.cuerpo_hallado(self, m)


func _mirar(dt: float, jug: Jugador, d: float) -> void:
	var visto := 0.0
	if d < alcance + 1.0 and nivel.es_sospechoso(self):
		visto = nivel.visibilidad(global_position + Vector3.UP * 1.6, frente(), alcance, angulo)
		if visto == 0.0 and d < jug.ruido * (nivel.clima.oido() if nivel.clima else 1.0):
			visto = 0.6
	if persigue:
		if visto > 0.0 or (d < 10.0 and nivel.linea_libre(global_position + Vector3.UP * 1.5)):
			sin_ver = 0.0
			nivel.visto_en = jug.global_position + jug.velocity.limit_length(4.0)
		else:
			sin_ver += dt
			if sin_ver > nivel.segundos_despiste:
				persigue = false
				alerta = 0.5
				espera = 2.0
				recalcular = 0.0
				investiga = Vector3.INF
				if policial:
					gritar("pierde", true)
				if nivel.coordinados:
					espera = 0.0
					registrar(nivel.visto_en if nivel.visto_en != Vector3.INF else global_position, 4)
	elif visto > 0.0:
		alerta = minf(alerta + visto * rapidez * dt, 1.0)
		if alerta > 0.45 and not huye and not quieto:
			if policial and investiga == Vector3.INF:
				gritar("sospecha")
			investigar(jug.global_position)
		if alerta >= 1.0:
			nivel.visto_en = jug.global_position
			nivel.alertado(self)
			if persigue and policial:
				gritar("persigue", true)
	else:
		alerta = maxf(alerta - dt * 0.22, 0.0)
	if mente:
		return
	aviso.text = "!" if persigue or alerta >= 1.0 else ("?" if alerta > 0.12 else "")
	aviso.modulate = Color(1, .2, .15) if persigue else Color(1, .85, .3).lerp(Color(1, .3, .1), alerta)


func _ir_a(destino: Vector3, v: float, dt: float, cada: float) -> void:
	if fijo:      # la rejilla es la de las calles: en una azotea o a bordo no sirve
		_hacia(destino, v, dt)
		return
	recalcular -= dt
	if recalcular <= 0.0:
		recalcular = cada
		camino = nivel.camino(global_position, destino)
		i_camino = 1 if camino.size() > 1 else 0
	if global_position.distance_to(destino) < 3.5 and nivel.paso_directo(global_position, destino):
		_hacia(destino, v, dt)
	else:
		_seguir(v, dt)


func _seguir(v: float, dt: float) -> void:
	if i_camino < camino.size() and _hacia(camino[i_camino], v, dt):
		i_camino += 1


func _hacia(p: Vector3, v: float, dt: float) -> bool:
	var dif := p - global_position
	dif.y = 0.0
	var l := dif.length()
	if l < 0.25:
		return true
	var dir := dif / l
	if not persigue and l > 1.2:
		_reloj_rodeo -= dt
		if _reloj_rodeo <= 0.0:
			_reloj_rodeo = .25
			_rodeo = _estorbo(dir)
		if _rodeo != 0.0:
			dir = (dir + dir.cross(Vector3.UP) * _rodeo).normalized()
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(dt * 8.0, 1.0))
	_quiere = dir * v
	global_position += dir * minf(v * dt, l)
	return false


## ¿Hay alguien justo delante? Devuelve el lado por el que rodearlo.
func _estorbo(dir: Vector3) -> float:
	var j := nivel.jugador
	if j.global_position.distance_squared_to(global_position) > 2500.0:
		return 0.0
	var gente: Array = get_tree().get_nodes_in_group("npcs")
	if j.coche == null:
		gente.append(j)
	for o: Node3D in gente:
		if o == self or (o is Npc and (o as Npc).muerto) or o == seguir_a:
			continue
		var q := o.global_position - global_position
		var a := q.dot(dir)
		if a > 0.0 and a < 1.7:
			var b := q.dot(dir.cross(Vector3.UP))
			if absf(b) < .6:
				var s := -1.0 if b > 0.0 else 1.0
				if not nivel.libre(global_position + dir + dir.cross(Vector3.UP) * s):
					s = -s
				return s * .7
	return 0.0


## Dos cuerpos no caben en el mismo sitio: cede el que puede moverse.
func _separarse(jug: Jugador, d: float) -> void:
	if d > .62 or d < .01 or jug.coche:
		return
	var dir := global_position - jug.global_position
	dir.y = 0.0
	dir = dir.normalized()
	var p := global_position + dir * (.62 - d)
	if quieto or fijo or not nivel.libre(p):
		jug.move_and_collide(-dir * (.62 - d))
		jug.position.y = nivel.suelo(jug.position) if is_nan(jug.piso) else jug.piso
	else:
		global_position = p
	if mente and jug.velocity.length() > 3.0:
		mente.empujado(jug)


## Peso: entre dos personas ceden las dos, o la que pueda moverse; contra un objeto, resbala y lo rodea.
func _solidez(dt: float, objetos := true) -> void:
	if Engine.get_physics_frames() != _cuadro:
		_cuadro = Engine.get_physics_frames()
		_cerca.clear()
		for n: Npc in get_tree().get_nodes_in_group("npcs"):
			if not n.muerto and n.ko <= 0.0 and n.visible:
				var k := Vector2i(floori(n.global_position.x), floori(n.global_position.z))
				if _cerca.has(k):
					_cerca[k].append(n)
				else:
					_cerca[k] = [n]
	if not quieto:
		var c := Vector2i(floori(global_position.x), floori(global_position.z))
		for x in range(-1, 2):
			for z in range(-1, 2):
				for o: Npc in _cerca.get(c + Vector2i(x, z), []):
					if o == self or o.muerto or o.ko > 0.0 or absf(o.global_position.y - global_position.y) > 1.2:
						continue
					var dif := (global_position - o.global_position).slide(Vector3.UP)
					var l := dif.length()
					if l < HUECO:
						dif = dif / l if l > .01 else Vector3.RIGHT.rotated(Vector3.UP, get_index())
						global_position += dif * (HUECO - l) * (1.0 if o.quieto or o.fijo else .5)
	if not objetos:
		return
	if _tacto == null:
		_tacto = PhysicsShapeQueryParameters3D.new()
		var f := CapsuleShape3D.new()
		f.radius = CUERPO
		f.height = 1.5
		_tacto.shape = f
		_tacto.collision_mask = 1 | 2 | 8
	var toca := false
	for vez in 2:
		_tacto.transform = Transform3D(Basis(), global_position + Vector3(0, .95, 0))
		var r := get_world_3d().direct_space_state.get_rest_info(_tacto)
		if r.is_empty():
			break
		var o := instance_from_id(r.collider_id)
		var n: Vector3 = (r.normal as Vector3).slide(Vector3.UP)
		if o is Barco or n.length() < .3:      # va a bordo, o lo que toca es el suelo
			break
		n = n.normalized()
		toca = true
		global_position += n * clampf(CUERPO - (global_position - (r.point as Vector3)).dot(n) + .004, 0.0, .3)
		if o is Coche and (o as Coche).velocity.length() > 4.5 and (o as Coche).velocity.dot(global_position - (o as Coche).global_position) > 0.0:
			_atropellado(o)
			return
		if vez == 0 and _quiere.dot(n) < -.6 * _quiere.length() and _quiere != Vector3.ZERO:
			var t := n.cross(Vector3.UP)
			if _lado == 0.0:
				_lado = 1.0 if _quiere.dot(t) >= 0.0 else -1.0
			global_position += t * _lado * _quiere.length() * dt
			_atasco += dt
			if _atasco > 2.5:           # por ese lado no hay salida
				_atasco = 0.0
				_lado = -_lado
	if not toca:
		_atasco = maxf(_atasco - dt, 0.0)
		if _atasco <= 0.0:
			_lado = 0.0


## Un coche le ha dado sin que le diera tiempo a apartarse.
func _atropellado(c: Coche) -> void:
	var v := c.velocity.length()
	global_position += c.velocity / v * .35
	if c.conductor:
		c.rapidez *= .82
		if not has_meta("rival"):
			nivel.agresion(self)
		nivel.suceso("rina", global_position, 16.0, true)
	Sonido.tocar("choque_leve", -4.0, .75)
	golpe = c.velocity * .75 + Vector3.UP * minf(v * .22, 3.2)
	vida = 0.0
	_caer(false)


## Los peatones saltan fuera de la trayectoria de los coches.
func _apartarse(jug: Jugador, dt: float) -> void:
	if jug.coche == null or absf(jug.coche.rapidez) < 2.0:
		return
	var dif := global_position - jug.coche.global_position
	dif.y = 0.0
	if dif.length() < 3.4:
		var lado := jug.coche.global_basis.x * (1.0 if dif.dot(jug.coche.global_basis.x) > 0.0 else -1.0)
		var destino := global_position + lado * 9.0 * dt
		if nivel.libre(destino):
			global_position = destino
		if mente:
			gritar("atropello")

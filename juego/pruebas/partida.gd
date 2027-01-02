# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## Robot que juega partidas completas. Uso:
##   godot --headless --fixed-fps 30 --path juego pruebas/partida.tscn -- bueno
## Modos: bueno, malo, dia (pillado limpiando), prision (capturas), andar (prisión y granja a pie), calle (día y noche a pie).
## Salvo en andar y calle, teletransporta al jugador; las interacciones, reglas y transiciones son las reales.

var modo := "bueno"
var carpeta := ""
var fases: Array[String] = []
var principal: Node
var t := 0.0
var pulsando := 0
var atasco := 0.0
var meta := Vector3.INF
var falta := 0                ## Lo más cerca de la meta que ha llegado, en celdas de camino.
var saltos := 0               ## Los que lleva sin avanzar.
var muro := Vector3.ZERO      ## Hacia dónde empuja lo que le corta el paso.
var adentro := 0.0            ## Segundos en un local, un piso o una azotea.
var intentos_prision := 0
var fallos: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		modo = a[0]
	if a.size() > 1:
		carpeta = a[1]
	Juego.persistir = false
	UI.automatico = true
	UI.responder = func(titulo: String, ops: Array) -> int:
		if titulo.begins_with("¿Qué camino"):      # "cambio": le traicionan, pero elige la granja
			return 0 if Juego.ruta == "malo" and modo != "cambio" else 1
		if titulo == "En su documento pone":      # lo que no cuadra con lo que han dicho
			return 1 if ["1979", "Casablanca", "dentista"].any(func(x: String) -> bool: return x in UI.ultimo_detalle) else 0
		return mini(1, ops.size() - 1) if titulo.begins_with("Equipo") and modo == "bueno" else 0
	Juego.fase_cambiada.connect(func(f: String) -> void: fases.append(f); print("FASE ", f, " dia=", Juego.dia, " vidas=", Juego.vidas, " pruebas=", Juego.pruebas, " pistas=", Juego.pistas, " t=", int(t)))
	if modo == "calle":
		Juego.servicio_forzado = "ladron"
	if modo.begins_with("servicios"):
		Juego.fase_cambiada.connect(_siguiente_servicio)
	principal = load("res://main.tscn").instantiate()
	add_child(principal)
	await get_tree().create_timer(0.5).timeout
	if modo in ["dia", "cambio"]:
		Juego.servicio_forzado = "patrulla"
		Juego.pistas = ["camaras"]
		Juego.dia = 2
		Juego.vidas = 1
		Juego.ir("dia")
	elif modo in ["prision", "andar"]:
		Juego.ruta = "bueno"
		Juego.ir("prision")
	else:
		Juego.nueva()
		# el robot no navega: lo del agua y las alturas lo prueba mundo.gd
		Juego.servicios.append("rescate")
		Juego.servicios.append("granvia")
		Juego.servicios.append("aereo")
		Juego.servicios.append("fugitivo")
		Juego.servicios.append_array(["playa", "contrabando", "tejado", "busqueda", "deriva", "socorro"])
		for i in Noche.EXPEDIENTES.size():
			if Noche.EXPEDIENTES[i][3] in ["yate", "laguna", "aeroclub", "azotea", "playa", "puente", "cascada"]:
				Juego.victimas.append(i)


## servicios1 a servicios9 repasan entre todos los servicios de día y los expedientes de noche.
var hechos: Array[String] = []
var modos_noche: Array[String] = []
func _siguiente_servicio(f: String) -> void:
	var todos := ["patrulla", "ladron", "testigos", "persecucion", "herido", "vigilancia", "atraco", "multas",
			"escena", "negociacion", "accidente", "extraviado", "paquete", "proteccion", "alarma", "control", "convoy", "pelea", "paseo", "incendio",
			"pasaporte", "maleta", "embarque", "pista", "toallas", "tesoro", "averia", "cepos", "fogatas", "musico", "silencio", "desahucio", "impago", "billetes", "cadena"]
	var k := hechos.size() + 4 * (int(modo.right(1)) - 1)
	if (hechos.size() == 4 or k >= todos.size()) and f == "dia":      # el último grupo trae tres
		_fin(true, " ".join(hechos) + " | noches: " + " ".join(modos_noche))
	elif f == "dia":
		Juego.dia = 2 + k % 3
		Juego.pruebas = {"testigos": 20}
		Juego.servicio_forzado = todos[k]
	elif f == "noche":
		# el robot no navega: el yate y la laguna los cubre mundo.gd
		k %= 16
		# solo queda libre el expediente que toca, para que salga seguro
		Juego.victimas = range(Noche.EXPEDIENTES.size()).filter(func(i: int) -> bool: return i != k % Noche.EXPEDIENTES.size())
		modos_noche.append(Noche.EXPEDIENTES[k % Noche.EXPEDIENTES.size()][3])
		hechos.append(Juego.servicio_forzado)


func _physics_process(dt: float) -> void:
	t += dt
	if t > (1400.0 if modo == "calle" else 700.0):
		if is_instance_valid(principal.nivel) and principal.nivel.jugador:
			var jj: Jugador = principal.nivel.jugador
			print("  jugador ", jj.global_position, " bloqueado ", Juego.bloqueado, " interior ", jj.piso, " cae ", jj.cae, " objetivo ", principal.nivel.posicion_objetivo(), " diálogo ", UI.lb_texto.text if "lb_texto" in UI else "")
		_fin(false, "tiempo agotado en " + Juego.fase + " objetivo: " + UI.lb_objetivo.text)
		return
	if fases.size() > 2 and fases[-1] == "titulo":
		var f := " ".join(fases)
		match modo:
			"bueno": _fin("error prision granja titulo" in f and "traicion" not in f, f)
			"cambio": _fin("traicion prision granja titulo" in f, f)
			"andar": _fin("prision granja titulo" in f, f)
			"prision": _fin("prision granja titulo" in f and intentos_prision >= 1, f)
			_: _fin("traicion prision venganza fin_malo titulo" in f, f)
		return
	var n: Nivel = principal.nivel if is_instance_valid(principal.nivel) else null
	if n == null or n.jugador == null or Juego.bloqueado:
		return
	_jugar(n)


func _pulsar(si: bool) -> void:
	# pulsaciones con flanco: 2 pasos sueltos de cada 600
	pulsando = (pulsando + 1) % 600 if si else 0
	if si and pulsando > 2:
		Input.action_press("accion")
	else:
		Input.action_release("accion")


func _jugar(n: Nivel) -> void:
	var j := n.jugador
	# si se ha metido en un edificio sin querer, sale; los dos segundos dejan empezar lo que se hace dentro
	adentro = adentro + 1.0 / 30.0 if n.dentro is Interior and not _en_este_piso(n) else 0.0
	if adentro > 2.0:
		adentro = 0.0
		_pulsar(false)
		Juego.mover = Vector2.ZERO
		(n.dentro as Interior).salir()
		return
	var dejarse: bool = (modo == "malo" and Juego.fase == "noche") or (modo in ["dia", "cambio"] and Juego.fase == "dia" and n.get("limpiando") == true)
	if modo == "prision" and intentos_prision == 0 and n.get("guardias") and n.zona == 1:
		var g: Npc = n.guardias[0]
		if n.intentos > 0:
			intentos_prision = 1
		j.global_position = g.global_position + g.frente() * 3.0
		return
	if dejarse:
		if modo in ["dia", "cambio"]:
			_ir_y_usar(n)
			for v: Npc in get_tree().get_nodes_in_group("vigilantes"):
				v.quieto = true
				v.look_at(Vector3(j.global_position.x, 0, j.global_position.z))
			return
		for v: Npc in get_tree().get_nodes_in_group("vigilantes"):
			if v != n.get("objetivo_npc"):
				if not v.persigue:
					j.global_position = v.global_position + v.frente() * 4.0
				return
		return
	for v: Npc in get_tree().get_nodes_in_group("vigilantes"):
		v.alcance = 0.0
	if n.get("focos"):
		n.focos.clear()
	if modo in ["andar", "calle"]:
		if modo == "calle" and Juego.dia >= 3:
			_fin(true, " ".join(fases))
			return
		_caminar(n)
		return
	if n.get("necesita_coche"):
		_al_volante(n)
		return
	_ir_y_usar(n)


## El objetivo está dentro, en el mismo piso que el jugador.
func _en_este_piso(n: Nivel) -> bool:
	# dentro, posicion_objetivo() no da nada: la flecha del mapa no vale
	return n.dentro is Interior and not n.dentro is Terminal and not is_nan(n.jugador.piso) and absf(_sitio(n).y - n.jugador.piso) < 2.0


func _sitio(n: Nivel) -> Vector3:
	return n.objetivo if n.objetivo is Vector3 else ((n.objetivo as Node3D).global_position if is_instance_valid(n.objetivo) and n.objetivo is Node3D else Vector3.INF)


## Servicios que se hacen conduciendo: sube al patrulla y lo coloca junto al objetivo.
func _al_volante(n: Nivel) -> void:
	var j := n.jugador
	var c: Coche = get_tree().get_first_node_in_group("mio")
	if j.coche == null:
		j.global_position = c.global_position + Vector3(2, 0, 0)
		j._subir_cercano()
		return
	var o := n.posicion_objetivo()
	if o != Vector3.INF and n.objetivo != c:
		# detrás de lo que se mueve, para no cortarle el paso
		var sigue := n.objetivo is Coche and not (n.objetivo as Coche).ruta.is_empty()
		c.global_position = Vector3(o.x, 0, o.z) + ((n.objetivo as Coche).global_basis.z * 6.5 if sigue else Vector3(4, 0, 0))
		j.global_position = c.global_position
		_pulsar(j.objetivo_accion != null)


## Recorre a pie, con el joystick, el camino de la rejilla hasta el objetivo.
func _caminar(n: Nivel) -> void:
	var j := n.jugador
	var o := n.posicion_objetivo()
	if o == Vector3.INF:
		return
	if n.objetivo is Coche and not (n.objetivo as Coche).ruta.is_empty():      # a un coche en marcha no se le alcanza andando: cortarle el paso
		j.global_position = o - (n.objetivo as Coche).global_basis.z * 5.0
		Juego.mover = Vector2.ZERO
		atasco = 0.0
		return
	if n.objetivo is Npc and not (n.objetivo as Npc).muerto:
		(n.objetivo as Npc).quieto = not (n.objetivo as Npc).huye
		o -= (n.objetivo as Npc).frente() * 1.2
	if j.objetivo_accion and (j.objetivo_accion == n.objetivo or j.objetivo_accion.get_parent() == n.objetivo):
		Juego.mover = Vector2.ZERO
		_pulsar(true)
		return
	_pulsar(false)
	j.guinada = 0.0
	var c := n.camino(j.global_position, o)
	var p := c[1] if c.size() > 1 else o
	var d := Vector2(p.x - j.global_position.x, p.z - j.global_position.z)
	if d.length() < 0.6 and c.size() > 2:
		d = Vector2(c[2].x - j.global_position.x, c[2].z - j.global_position.z)
	# los coches no están en la rejilla: si se atasca, sigue su chapa por un lado, luego por el otro y al final pasa a la celda libre siguiente
	d = d.normalized()
	for k in j.get_slide_collision_count():
		var w := j.get_slide_collision(k).get_normal()
		if Vector2(w.x, w.z).length() > .5:
			muro = Vector3(w.x, 0, w.z).normalized()
	if atasco > 9.0:
		for k in range(2, mini(c.size(), 12)):
			if get_tree().get_nodes_in_group("coches").all(func(x: Node3D) -> bool: return x.global_position.distance_to(c[k]) > 3.2):
				print("  salta un coche: de ", j.global_position, " a ", c[k])
				j.trasladar(c[k])
				atasco = 0.0      # y vuelve a intentarlo andando
				muro = Vector3.ZERO
				saltos += 1
				break
	elif atasco > 3.0 and muro != Vector3.ZERO:
		var w := Vector2(muro.x, muro.z)
		var lado := w.orthogonal()
		if lado.dot(d) < 0.0:
			lado = -lado
		d = (lado * (1.0 if atasco < 6.0 else -1.0) + w * .25).normalized()
	elif atasco <= 3.0:
		muro = Vector3.ZERO
	Juego.mover = d
	atasco += 1.0 / 60.0
	# avanzar es que quede menos camino: moverse no basta, que dando vueltas ante un coche también se mueve
	if o.distance_to(meta) > 3.0:
		meta = o
		falta = c.size()
		atasco = 0.0
		saltos = 0
	elif c.size() < falta - 3:
		falta = c.size()
		atasco = 0.0
		saltos = 0
	if atasco > 20.0 or saltos > 4:
		_fin(false, "atascado en %s %s camino a «%s» %s, celdas %s, cerca %s" % [Juego.fase, j.global_position, UI.lb_objetivo.text, o, c.slice(0, 4), j.objetivo_accion.texto if j.objetivo_accion else ""])


func _ir_y_usar(n: Nivel) -> void:
	var j := n.jugador
	if j.coche:
		j.coche.rapidez = 0.0
		j.bajar()
		return
	if j.carga:
		for c: Coche in get_tree().get_nodes_in_group("mio"):
			if c.global_position.distance_to(n.posicion_objetivo()) < 12.0:     # ya lo ha llevado y sacado
				break
			j.global_position = c.global_position + c.global_basis.z * 3.0
			_pulsar(j.objetivo_accion == c.maletero)
			return
	for c: Coche in get_tree().get_nodes_in_group("mio"):
		if c.cuerpo:
			var o := n.posicion_objetivo()
			c.global_position = o + Vector3(-6, 0, 2)
			j.global_position = c.global_position + c.global_basis.z * 3.0
			_pulsar(j.objetivo_accion != null and j.objetivo_accion.gesto == "sacar")
			return
	var o: Vector3 = _sitio(n) if _en_este_piso(n) else n.posicion_objetivo()
	if o == Vector3.INF:
		_pulsar(false)
		return
	if Juego.fase == "noche" and n.objetivo is Coche and not (n.objetivo as Coche).ruta.is_empty():   # objetivo al volante: cortarle el paso
		j.global_position = o - (n.objetivo as Coche).global_basis.z * 5.0
		_pulsar(false)
		return
	var atras := Vector3.ZERO
	if n.objetivo is Npc:
		atras = -(n.objetivo as Npc).frente() * (12.0 if n.get("sospechoso") == n.objetivo else 1.2)
	j.global_position = Vector3(o.x, o.y if n.get("dentro") and o.y < -10.0 else (j.piso if _en_este_piso(n) else (o.y if Costa.en_puente(o) else 0.0)), o.z) + atras      # los locales están bajo tierra
	# al seguir a alguien pasa ante portales y tiendas: ahí no llama
	_pulsar(j.objetivo_accion != null and not (n.objetivo is Npc and j.objetivo_accion in [n.get("p_tienda"), n.get("p_portal")]))


func _fin(ok: bool, txt: String) -> void:
	if not Sonido.sin_voz.is_empty():
		print("  SIN VOZ ", Sonido.sin_voz.keys())
		ok = false
	print("RESULTADO ", modo, " ", "OK" if ok else "FALLO", " t=", int(t), "s | ", txt)
	set_physics_process(false)
	get_tree().quit(0 if ok else 1)

# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## Robot que juega partidas completas. Uso:
##   godot --headless --fixed-fps 30 --path juego pruebas/partida.tscn -- bueno
## Modos: bueno, malo, dia (pillado limpiando), prision (capturas), fotos <carpeta>.
## Teletransporta al jugador, pero usa las mismas interacciones, reglas y transiciones que un humano.

var modo := "bueno"
var carpeta := ""
var fases: Array[String] = []
var principal: Node
var t := 0.0
var pulsando := 0
var caidas := 0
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
		return mini(1, ops.size() - 1) if titulo.begins_with("Equipo") and modo == "bueno" else 0
	Juego.fase_cambiada.connect(func(f: String) -> void: fases.append(f); print("FASE ", f, " dia=", Juego.dia, " vidas=", Juego.vidas, " pruebas=", Juego.pruebas, " pistas=", Juego.pistas))
	principal = load("res://main.tscn").instantiate()
	add_child(principal)
	await get_tree().create_timer(0.5).timeout
	if modo == "dia":
		Juego.pistas = ["camaras"]
		Juego.dia = 2
		Juego.vidas = 1
		Juego.ir("dia")
	elif modo == "prision":
		Juego.ruta = "bueno"
		Juego.ir("prision")
	else:
		Juego.nueva()


func _physics_process(dt: float) -> void:
	t += dt
	if t > 2400.0:
		_fin(false, "tiempo agotado en " + Juego.fase + " objetivo: " + UI.lb_objetivo.text)
		return
	if fases.size() > 2 and fases[-1] == "titulo":
		var f := " ".join(fases)
		match modo:
			"bueno": _fin("error prision granja titulo" in f and "traicion" not in f, f)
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
	var dejarse: bool = (modo == "malo" and Juego.fase == "noche") or (modo == "dia" and Juego.fase == "dia" and n.get("limpiando") == true)
	if modo == "prision" and intentos_prision == 0 and n.get("guardias") and n.zona == 1:
		var g: Npc = n.guardias[0]
		if n.intentos > 0:
			intentos_prision = 1
		j.global_position = g.global_position + g.frente() * 3.0
		return
	if dejarse:
		if modo == "dia":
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
	_ir_y_usar(n)


func _ir_y_usar(n: Nivel) -> void:
	var j := n.jugador
	if j.carga:
		for c: Coche in get_tree().get_nodes_in_group("mio"):
			j.global_position = c.global_position + c.global_basis.z * 3.2
			_pulsar(j.objetivo_accion == c.maletero)
			if c.cuerpo:
				break
		return
	for c: Coche in get_tree().get_nodes_in_group("mio"):
		if c.cuerpo:
			var o := n.posicion_objetivo()
			c.global_position = o + Vector3(3, 0, 0)
	var o := n.posicion_objetivo()
	if o == Vector3.INF:
		_pulsar(false)
		return
	var atras := Vector3.ZERO
	if n.objetivo is Npc:
		atras = -(n.objetivo as Npc).frente() * 1.2
	j.global_position = Vector3(o.x, 0, o.z) + atras
	_pulsar(j.objetivo_accion != null)


func _fin(ok: bool, txt: String) -> void:
	print("RESULTADO ", modo, " ", "OK" if ok else "FALLO", " t=", int(t), "s | ", txt)
	set_physics_process(false)
	get_tree().quit(0 if ok else 1)

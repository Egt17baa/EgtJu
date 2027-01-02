# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node
## La cárcel por dentro: luces por malla en cada zona, muros que paran a la cámara y focos que pillan también agachado.

var mal := 0
var n: Nivel


func _ready() -> void:
	_rodar.call_deferred()


func _ok(que: String, bien: bool, dato: Variant = "") -> void:
	print("  ", "bien " if bien else "FALLO ", que, "" if bien and str(dato) == "" else " (%s)" % dato)
	mal += 0 if bien else 1


func _rodar() -> void:
	UI.automatico = true
	Juego.persistir = false
	for z in 3:
		Juego.nueva()
		Juego.zona_prision = z
		Juego.fase = "prision"
		n = load("res://scripts/prision.gd").new()
		add_child(n)
		for k in 20:
			await get_tree().physics_frame
		_luces(z)
		if z == 0:
			_muros()
		if z == 2:
			await _foco()
		n.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	print("RESULTADO carcel: ", "bien" if mal == 0 else "%d fallos" % mal)
	get_tree().quit(mal)


## El móvil solo atiende ocho luces de cada clase por malla; la novena se pierde.
func _luces(z: int) -> void:
	var ls := n.find_children("*", "OmniLight3D", true, false).filter(func(l: OmniLight3D) -> bool: return l.is_visible_in_tree())
	_ok("zona %d: no más de ocho luces encendidas" % (z + 1), ls.size() <= 8 and ls.size() >= 3, ls.size())
	var vistas: int = [n.casa._partes[0], n.casa._partes[1], n.casa._partes[2]].map(func(p: Array) -> int: return 1 if p.size() > 8 and p.all(func(o: Node3D) -> bool: return o.visible) else 0).reduce(func(a: int, b: int) -> int: return a + b)
	print("  piezas: ", n.casa._partes.map(func(p: Array) -> int: return p.size()))
	_ok("zona %d: se dibujan las partes que tocan" % (z + 1), vistas == z + 1, vistas)


func _muros() -> void:
	var e := n.get_world_3d().direct_space_state
	for k in Carcel.CELDAS + 1:
		var q := PhysicsRayQueryParameters3D.create(Vector3(-34, 4.9, -22.0 + k * 6), Vector3(-34, 4.9, -20.0 + k * 6), 1)
		if e.intersect_ray(q).is_empty():
			_ok("muro alto %d" % k, false)
	_ok("los muros del segundo piso son macizos", true)


func _foco() -> void:
	for g: Npc in n.guardias:
		g.alcance = 0.0
	var f: Dictionary = n.focos[0]
	var visto := 0
	var total := 0
	var peor := 0.0
	for k in 600:
		f = n.focos[0]
		var c: Vector3 = f.disco.global_position
		n.jugador.trasladar(Vector3(c.x, 0, c.z))
		n.jugador.agachado = true
		await get_tree().physics_frame
		peor = maxf(peor, f.alerta)
		if n.reiniciando:      # ya lo han pillado: de vuelta al principio de la zona
			continue
		n.t += .2      # el recorrido entero del haz en pocos segundos
		if n.bloques.any(func(r: Rect2) -> bool: return r.grow(.5).has_point(Vector2(c.x, c.z))):
			continue
		total += 1
		if n.linea_libre(f.origen + (c - f.origen).normalized() * 4.0):
			visto += 1
	_ok("el foco ve a quien está agachado a cielo abierto", visto > total * .85 and total > 300, "%d de %d" % [visto, total])
	_ok("y lo delata", peor > .9 or n.intentos > 0, peor)

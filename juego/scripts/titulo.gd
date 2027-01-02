# SPDX-License-Identifier: AGPL-3.0-or-later
extends Ciudad
## Portada: el protagonista bajo la lluvia. Cada relámpago enseña su otra cara.

var cam := Camera3D.new()
var t := 0.0
var menu: Control
var caras: Array[Figura] = []
var _cara := 0
var _antes := 0.0
const SITIO := Vector3(-36.4, .07, 9.0)


func _ready() -> void:
	Juego.repaso = false      # aquí, con el nivel anterior ya fuera: nada suyo puede pisar la partida
	construir(true, "tormenta")
	clima.fijo = true
	for ropa in ["heroe", "asesino"]:
		var f := Figura.new()
		add_child(f)
		f.vestir(ropa)
		f.position = SITIO
		f.rotation.y = PI + .25
		f.visible = caras.is_empty()
		caras.append(f)
	for q: Array in [[Vector3(-1.6, 2.6, 1.6), Color(1, .72, .42), 3.2], [Vector3(1.5, 2.2, -1.6), Color(.45, .6, 1), 5.0]]:
		var l := OmniLight3D.new()
		l.position = SITIO + q[0]
		l.light_color = q[1]
		l.light_energy = q[2]
		l.omni_range = 5.0
		add_child(l)
	add_child(cam)
	cam.far = 330
	cam.fov = 42
	cam.make_current()
	if Clima.calidad() > 1:
		var a := CameraAttributesPractical.new()
		a.dof_blur_far_enabled = true
		a.dof_blur_far_distance = 9.0
		a.dof_blur_far_transition = 30.0
		a.dof_blur_amount = .05
		cam.attributes = a
	var f2 := farolas.duplicate()
	f2.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(SITIO) < b.distance_squared_to(SITIO))
	for k in luces.size():
		luces[k].global_position = f2[k]
	_menu.call_deferred()


func _process(dt: float) -> void:
	super(dt)
	t += dt
	cam.position = SITIO + Vector3(-.5 + sin(t * .13) * .12, 1.5 + sin(t * .19) * .04, 3.7)
	cam.look_at(SITIO + Vector3(-1.15, 1.28, 0))
	# el cambio ocurre en el fogonazo, cuando no se ve
	if clima.destello > .45 and _antes <= .45:
		_cara = 1 - _cara
		for k in 2:
			caras[k].visible = k == _cara
	_antes = clima.destello
	for f in caras:
		if f.visible:
			f.animar(dt, 0.0)


func _menu() -> void:
	if UI.automatico:
		return
	menu = preload("res://scripts/menu.gd").new()
	UI.poner_portada(menu)
	if not Juego.balance.is_empty():
		menu.abrir.call_deferred("Así queda Gran Vía")
	while true:
		match await menu.hecho:
			"continuar":
				if Juego.continuar():
					break
				menu._botones()
			"nueva":
				Juego.nueva()
				break
			"final_malo":
				Juego.ir_a_final("malo")
				break
			"final_bueno":
				Juego.ir_a_final("bueno")
				break
			"granvia":
				Juego.ir_a_granvia()
				break
			"salir":
				get_tree().quit()
				return
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.process_mode = Node.PROCESS_MODE_DISABLED
	for b: Button in menu.find_children("*", "Button", true, false):
		b.disabled = true

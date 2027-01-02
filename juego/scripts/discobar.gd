# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Discobar extends Interior
## La Sala Neón: barra, pista de baile que late con la música y gente bailando.

const PULSO := 60.0 / 118.0
const LADO := 7.0               ## Medio ancho de la sala.
const HONDURA := 6.0
const TECHO := 4.0
const PISTA := Vector3(1.6, 0, -1.2)

var musica := AudioStreamPlayer3D.new()
var losas: Array[StandardMaterial3D] = []
var focos: Array[SpotLight3D] = []
var haces: Array[Node3D] = []


func al_raso() -> bool:
	return false


func _montar() -> void:
	muros.collision_layer = 1
	trastos.collision_layer = 8
	add_child(muros)
	add_child(trastos)
	_lejos = nivel.jugador.camara.far
	position = Vector3(dato.q.x, HONDO, dato.q.z)
	var ent := Environment.new()
	ent.background_mode = Environment.BG_COLOR
	ent.background_color = Color(.01, .01, .015)
	ent.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ent.ambient_light_color = Color(.55, .45, .9)
	ent.ambient_light_energy = .85
	ent.tonemap_mode = nivel.entorno.tonemap_mode
	ent.tonemap_exposure = nivel.entorno.tonemap_exposure
	ent.ssao_enabled = nivel.entorno.ssao_enabled
	ent.glow_enabled = nivel.entorno.glow_enabled
	nivel.jugador.camara.environment = ent
	nivel.jugador.camara.far = 30.0
	nivel.sol.visible = false
	var negro := Recursos.tex(Color(.20, .17, .25), "revoco", 2.0)
	var suelo := Recursos.tex(Color(.12, .11, .13), "tarima", 2.0, .4)
	_pared(Vector3(0, -.1, 0), Vector3(LADO * 2, .2, HONDURA * 2), suelo)
	_pared(Vector3(0, TECHO + .1, 0), Vector3(LADO * 2, .2, HONDURA * 2), negro)
	for s: float in [-1.0, 1.0]:
		_pared(Vector3(s * (LADO + .1), TECHO / 2, 0), Vector3(.2, TECHO, HONDURA * 2), negro)
		_pared(Vector3(0, TECHO / 2, s * (HONDURA + .1)), Vector3(LADO * 2, TECHO, .2), negro)
		for y: float in [.5, 3.3]:      # tubos de neón a lo largo de las paredes
			_caja(Vector3(s * (LADO - .03), y, 0), Vector3(.04, .05, HONDURA * 1.9), Recursos.brillo(Color(1, .12, .55) if y < 1.0 else Color(.15, .6, 1), 3.0))
	# pista: 8 por 6 losas que cambian con el pulso
	for k in 4:
		var m := Recursos.brillo(Color.from_hsv(.55 + k * .12, .8, 1.0), 1.0).duplicate() as StandardMaterial3D
		losas.append(m)
	for x in 8:
		for z in 6:
			_caja(PISTA + Vector3(-3.15 + x * .9, .012, -2.25 + z * .9), Vector3(.86, .024, .86), losas[(x * 3 + z * 5) % 4])
	# cabina del pinchadiscos
	_pared(Vector3(PISTA.x, .6, -5.0), Vector3(2.6, 1.2, .7), Recursos.color(Color(.03, .03, .04), .4))
	_caja(Vector3(PISTA.x, .65, -4.64), Vector3(2.3, .5, .02), Recursos.brillo(Color(.5, .2, 1), 2.0))
	for s: float in [-1.0, 1.0]:
		_pared(Vector3(PISTA.x + s * 2.3, .9, -5.3), Vector3(.9, 1.8, .7), Recursos.color(Color(.02, .02, .022), .7))
		for y: float in [.5, 1.25]:
			var c := MeshInstance3D.new()
			var cil := CylinderMesh.new()
			cil.top_radius = .29
			cil.bottom_radius = .29
			cil.height = .03
			cil.material = Recursos.color(Color(.09, .09, .1), .35)
			c.mesh = cil
			c.rotation.x = PI / 2
			c.position = Vector3(PISTA.x + s * 2.3, y, -4.94)
			add_child(c)
	var pincha := _persona("leo", Vector3(PISTA.x, 0, -5.55), PI, 4)
	pincha.figura.baile = .5
	# barra a la izquierda
	var madera := Recursos.tex(Color(.13, .07, .05), "madera", 1.5)
	_mostrador(Vector3(-5.1, 0, -1.2), 5.6, madera, true)
	for z: float in [-3.0, -1.2, .6]:
		_mueble("estante", Vector3(-6.7, 0, z), PI / 2, Vector3(1.1, 2.1, .5))
		for y: float in [.62, 1.14, 1.66]:
			_mueble("botellas", Vector3(-6.65, y, z), PI / 2)
	for k in 4:
		_mueble("taburete", Vector3(-4.25, 0, -3.1 + k * 1.25), k * 1.1, Vector3(.4, .7, .4))
	dependiente = _persona("calle", Vector3(-5.95, 0, -1.2), -PI / 2, 62)
	dependiente.rotation.y = -PI / 2
	for q: Vector3 in [Vector3(-2.6, 0, 4.2), Vector3(1.6, 0, 4.5), Vector3(5.4, 0, 3.6)]:
		_mueble("mesa", q, 0.0, Vector3(1.1, 1.0, 1.1), .82)
		for g: float in [.6, 2.8]:
			_mueble("silla", q + Vector3(0, 0, .95).rotated(Vector3.UP, g), g, Vector3(.42, .9, .42))
	# quien baila: pocos, y cada uno a su aire
	for k in ([3, 4, 5, 6][Clima.calidad()] as int):
		var p := PISTA + Vector3(-2.4 + (k % 3) * 2.3, 0, -1.5 + (k / 3) * 2.6 + (k % 2) * .5)
		_persona("calle", p, k * 2.1, 84 + k * 9).figura.baile = 1.0
	_persona("calle", Vector3(-3.7, 0, .9), PI / 2, 141)
	for k in 3:
		var f := SpotLight3D.new()
		f.position = PISTA + Vector3(-2.6 + k * 2.6, TECHO - .2, 0)
		f.light_color = [Color(1, .15, .5), Color(.2, .5, 1), Color(.6, .2, 1)][k]
		f.light_energy = 9.0
		f.spot_range = 8.0
		f.spot_angle = 30.0
		add_child(f)
		focos.append(f)
	_luz(Vector3(-4.2, 2.6, -1.2), Color(1, .62, .32), 3.2, 7.5)
	_luz(Vector3(1.5, 2.4, 4.0), Color(.7, .35, 1), 2.6, 8.0)
	musica.stream = Sonido.pista("musica_sala", true)
	musica.position = Vector3(PISTA.x, 1.4, -5.0)
	musica.unit_size = 9.0
	musica.volume_db = -5.0
	add_child(musica)
	musica.play()
	var barra := Punto.crear("Pedir en la barra (8 €)", 1.9, 0.0, Color.TRANSPARENT)
	barra.position = Vector3(-4.0, 0, -1.2)
	barra.prioridad = 2
	barra.usado.connect(copa)
	add_child(barra)
	var q := Punto.crear("Bailar", 2.6, 0.0, Color.TRANSPARENT)
	q.position = PISTA
	q.prioridad = 1
	q.condicion = func() -> bool: return nivel.jugador.figura.baile <= 0.0
	q.usado.connect(bailar)
	add_child(q)
	_salida("SALIDA", "Salir a la calle", Vector3(-4.6, 0, HONDURA - .03), Vector3(0, 0, -1), salir)
	nivel.jugador.trasladar(global_position + Vector3(-4.6, 0, HONDURA - 1.5), HONDO, 0.0)


func _process(dt: float) -> void:
	var b := (musica.get_playback_position() if musica.playing else 0.0) / PULSO
	Figura.pulsos = b
	var golpe := 1.0 - fposmod(b, 1.0)
	for k in losas.size():
		var on := (int(b) + k) % 4 == 0 or (int(b) + k) % 4 == 2
		losas[k].emission_energy_multiplier = move_toward(losas[k].emission_energy_multiplier, .35 + (1.3 * golpe if on else 0.0), dt * 8.0)
	for k in focos.size():
		focos[k].rotation = Vector3(-PI / 2 + .42 * sin(b * .39 + k * 2.1), 0, .42 * cos(b * .31 + k))
		focos[k].light_energy = 5.0 + 6.0 * golpe * golpe
	var j := nivel.jugador
	if is_instance_valid(j) and j.figura.baile > 0.0 and (j.entrada().length() > .3 or nivel.perseguido()):
		j.figura.baile = 0.0


func _exit_tree() -> void:
	if is_instance_valid(nivel) and is_instance_valid(nivel.jugador):
		nivel.jugador.figura.baile = 0.0
	super()


func bailar() -> void:
	var j := nivel.jugador
	j.figura.baile = 1.0
	UI.aviso("Bailas. Muévete para dejarlo.")


func copa() -> void:
	if not _pagar(8):
		return
	Sonido.tocar("caja", -8.0)
	nivel.jugador.salud = minf(nivel.jugador.salud + .25, 1.0)
	UI.aviso(["Zumo de tomate. Con sal.", "Un refresco con demasiado hielo.", "Una sin alcohol. Nadie pregunta.", "Café solo, a estas horas."].pick_random())

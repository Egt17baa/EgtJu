# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Clima extends Node3D
## Tiempo cambiante: nubes, lluvia, tormenta, niebla y viento. Cambia lo que se ve y también lo que ven y oyen los demás.

const ESTADOS := {
	"despejado": {"nubes": 0.0, "lluvia": 0.0, "niebla": 0.0, "viento": .15},
	"nublado": {"nubes": .8, "lluvia": 0.0, "niebla": .1, "viento": .3},
	"llovizna": {"nubes": .9, "lluvia": .35, "niebla": .06, "viento": .25},
	"lluvia": {"nubes": 1.0, "lluvia": .75, "niebla": .08, "viento": .45},
	"tormenta": {"nubes": 1.0, "lluvia": 1.0, "niebla": .14, "viento": 1.0},
	"niebla": {"nubes": .65, "lluvia": 0.0, "niebla": 1.0, "viento": .04},
	"ventoso": {"nubes": .35, "lluvia": 0.0, "niebla": 0.0, "viento": 1.0},
}
const SIGUE := {
	"despejado": ["nublado", "ventoso", "niebla", "nublado"], "nublado": ["llovizna", "lluvia", "despejado", "ventoso"], "llovizna": ["lluvia", "nublado", "niebla"],
	"lluvia": ["tormenta", "llovizna", "nublado"], "tormenta": ["lluvia"], "niebla": ["nublado", "despejado"], "ventoso": ["nublado", "lluvia", "despejado"],
}
const AVISOS := {
	"llovizna": "Empieza a chispear.", "lluvia": "Llueve: te ven peor y tus pasos se oyen menos.", "tormenta": "Tormenta: los truenos tapan el ruido, pero los rayos te delatan.",
	"niebla": "Se echa la niebla: nadie ve lejos. Tú tampoco.", "ventoso": "Se levanta viento.",
}

## Luz del sol a cada hora: [hora, color, fuerza del sol, tono del cielo]. A mediodía, exactamente la luz de siempre.
const LUZ := [
	[8.0, Color(1, .84, .68), .80, Color(1.04, .97, .92)], [10.0, Color(1, .95, .88), 1.0, Color.WHITE], [16.0, Color(1, .95, .88), 1.0, Color.WHITE],
	[18.5, Color(1, .80, .58), .92, Color(1.06, .94, .84)], [20.0, Color(1, .74, .53), .74, Color(1.05, .88, .78)],
]

static var forzado := ""         ## Fija el tiempo (pruebas y capturas).
static var calidad_forzada := -1

var nivel: Nivel
var estado := "despejado"
var fijo := false                ## No cambia solo.
var racha := 0.0                 ## Viento acumulado: lo que avanzan olas y ramas.
var a := {"nubes": 0.0, "lluvia": 0.0, "niebla": 0.0, "viento": .15}
var mojado := 0.0
var destello := 0.0
var queda := 90.0
var prox_rayo := 6.0
var trueno := -1.0
var trueno_cerca := false
var cielo: ShaderMaterial
var base_niebla := .001
var luz_sol := 1.0
var luz_ambiente := 1.0
var color_niebla := Color.WHITE
var gotas: MultiMeshInstance3D
var salpica: MultiMeshInstance3D
var hojas: MultiMeshInstance3D
var hierba: MultiMeshInstance3D
var sonda: ReflectionProbe
var lente: ColorRect
var capa := CanvasLayer.new()
var _refresco := 0.0
var hora := -1.0                 ## La que enseña la luz; persigue a la del reloj sin dar saltos.
var tono := Color.WHITE
var fuerza := 1.0
var _cielo_puesto := Vector2(-1, -1)
var _nubes_sonda := 0.0


static func calidad() -> int:
	return calidad_forzada if calidad_forzada >= 0 else clampi(int(Juego.ajuste("calidad", _calidad_inicial())), 0, 3)


## Según la memoria del móvil; se cambia en Ajustes.
static func _calidad_inicial() -> int:
	if not OS.has_feature("mobile"):
		return 2
	var ram: int = OS.get_memory_info().get("physical", -1)
	return 2 if ram <= 0 else (1 if ram < 9_000_000_000 else (2 if ram < 10_500_000_000 else 3))


static func sombreador(n: String) -> Shader:
	return load("res://sombreadores/%s.gdshader" % n)


static func crear(n: Nivel, inicial := "") -> Clima:
	var c := Clima.new()
	c.nivel = n
	if forzado:
		inicial = forzado
		c.fijo = true
	if inicial == "":
		var r := RandomNumberGenerator.new()
		r.randomize()
		inicial = "despejado" if Juego.dia <= 1 and not n.noche else ["despejado", "nublado", "lluvia", "niebla", "ventoso", "llovizna", "tormenta"][r.rand_weighted(PackedFloat32Array([3, 3, 3, 1.5, 1.5, 2, 1.5]))]
	c.estado = inicial
	c.a = (ESTADOS[inicial] as Dictionary).duplicate()
	c.mojado = 1.0 if c.a.lluvia > .5 else c.a.lluvia * 1.6
	c.queda = randf_range(60.0, 110.0)
	n.clima = c
	n.add_child(c)
	return c


func _ready() -> void:
	var e := nivel.entorno
	cielo = e.sky.sky_material
	base_niebla = e.fog_density
	luz_sol = nivel.sol.light_energy
	luz_ambiente = e.ambient_light_energy
	color_niebla = e.fog_light_color
	var q := calidad()
	gotas = _nube("gotas", Vector2(.009, .8), [220, 450, 900, 1300][q], Vector3(26, 15, 26))
	salpica = _nube("salpicadura", Vector2(.24, .13), [0, 160, 380, 600][q], Vector3(16, 1, 16))
	hojas = _nube("hojas", Vector2(.09, .13), [0, 30, 60, 90][q], Vector3(30, 1, 30))
	if q > 0 and nivel is Ciudad:
		_sonda()
	capa.layer = 0
	add_child(capa)
	if q > 0:
		lente = _pantalla("lente")
		_pantalla("pelicula")
	_aplicar(true)


func _pantalla(n: String) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = sombreador(n)
	r.material = m
	capa.add_child(r)
	return r


## Copias repartidas en una caja que da vueltas alrededor de la cámara dentro del sombreador.
func _nube(n: String, tam: Vector2, cuantas: int, caja: Vector3) -> MultiMeshInstance3D:
	if cuantas == 0:
		return null
	var m := ShaderMaterial.new()
	m.shader = sombreador(n)
	var q := QuadMesh.new()
	q.size = tam
	q.material = m
	return _repartir(q, cuantas, caja)


func _repartir(malla: Mesh, cuantas: int, caja: Vector3) -> MultiMeshInstance3D:
	var r := RandomNumberGenerator.new()
	r.seed = 7
	var t: Array[Transform3D] = []
	for k in cuantas:
		t.append(Transform3D(Basis(), Vector3(r.randf() * caja.x, r.randf() * caja.y if caja.y > 1.5 else 0.0, r.randf() * caja.z)))
	var mi := Recursos.multiplicar(self, malla, t)
	mi.custom_aabb = AABB(Vector3(-5000, -100, -5000), Vector3(10000, 300, 10000))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Briznas de verdad cerca del jugador. [param verdes]: centros de manzanas con césped; vacío = todo es prado.
func sembrar(verdes: Array, suelo := .07, calvas: Array = []) -> void:
	var q := calidad()
	if q == 0:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 3
	for k in 7:
		var g := r.randf() * TAU
		var o := Vector3(cos(g), 0, sin(g)) * r.randf_range(.0, .13)
		var lado := Vector3(cos(g + 1.3), 0, sin(g + 1.3)) * .007
		var cae := Vector3(cos(g * 3.0), 0, sin(g * 3.0)) * r.randf_range(.02, .09)
		var h := r.randf_range(.09, .2)
		var n := lado.cross(Vector3.UP).normalized()
		var v := [[o - lado, 0.0], [o + lado, 0.0], [o + lado * .7 + cae * .35 + Vector3(0, h * .6, 0), .6], [o - lado * .7 + cae * .35 + Vector3(0, h * .6, 0), .6], [o + cae + Vector3(0, h, 0), 1.0]]
		for i: int in [0, 1, 2, 0, 2, 3, 3, 2, 4]:
			st.set_normal(n)
			st.set_uv(Vector2(0, v[i][1]))
			st.add_vertex(v[i][0])
	var m := ShaderMaterial.new()
	m.shader = sombreador("hierba")
	m.set_shader_parameter("ruido", load("res://texturas/ruido.png"))
	m.set_shader_parameter("suelo", suelo)
	m.set_shader_parameter("usa_verdes", 0.0 if verdes.is_empty() else 1.0)
	var c := PackedVector2Array()
	for i in 8:
		c.append(Vector2(verdes[i].x, verdes[i].z) if i < verdes.size() else Vector2(9999, 9999))
	m.set_shader_parameter("verdes", c)
	var b: Array[Vector4] = []
	for i in 4:
		b.append(calvas[i] if i < calvas.size() else Vector4(9999, 9999, 0, 0))
	m.set_shader_parameter("calvas", b)
	st.set_material(m)
	hierba = _repartir(st.commit(), [0, 4200, 11000, 18000][q], Vector3(36, 1, 36))
	m.set_shader_parameter("lado", 36.0)
	if nivel is Ciudad and (nivel as Ciudad).campo:
		var n := Vector2(Campo.d.nx, Campo.d.nz) * 2.0
		m.set_shader_parameter("campo", Campo.mapa())
		m.set_shader_parameter("campo_en", Vector4(Campo.d.x0 - 1.0, Campo.d.z0 - 1.0, n.x, n.y))


## Reflejos de la calle en charcos y coches: una captura que se renueva cada pocos metros.
func _sonda() -> void:
	sonda = ReflectionProbe.new()
	sonda.size = Vector3(130, 60, 130)
	sonda.max_distance = 110.0
	sonda.update_mode = ReflectionProbe.UPDATE_ONCE
	sonda.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	sonda.enable_shadows = false
	sonda.blend_distance = 10.0
	sonda.intensity = .9
	add_child(sonda)


func _exit_tree() -> void:
	for p in ["mojado", "lluvia", "viento", "racha"]:
		RenderingServer.global_shader_parameter_set(p, 0.0)
	Sonido.clima(0.0, 0.0)


## Cuánto alcanza la vista de los demás.
func vision() -> float:
	return (1.0 - .22 * a.lluvia - .42 * a.niebla) * (1.0 + destello * .8)


## Cuánto se oyen los pasos.
func oido() -> float:
	return (1.0 - .5 * a.lluvia - .2 * a.viento) * (.2 if trueno_sonando() else 1.0)


func trueno_sonando() -> bool:
	return trueno < -1.0 and trueno > -4.0


func lloviendo() -> bool:
	return a.lluvia > .2


func cambiar(nuevo: String, avisar := true) -> void:
	estado = nuevo
	queda = randf_range(70.0, 130.0)
	if avisar and AVISOS.has(nuevo) and not Juego.bloqueado:
		UI.aviso(AVISOS[nuevo])


func _process(dt: float) -> void:
	if not fijo and not Juego.bloqueado:
		queda -= dt
		if queda <= 0.0:
			cambiar((SIGUE[estado] as Array).pick_random())
	var m: Dictionary = ESTADOS[estado]
	for k: String in a:
		a[k] = move_toward(a[k], m[k], dt * {"nubes": .10, "lluvia": .09, "niebla": .06, "viento": .12}[k])
	# el suelo tarda más en secarse que en empaparse
	mojado = move_toward(mojado, 1.0 if a.lluvia > .3 else (.45 if a.lluvia > .05 else 0.0), dt * (.05 + a.lluvia * .08 if a.lluvia > .05 else .012))
	_rayos(dt)
	if nivel is Ciudad and not nivel.noche:
		hora = Juego.hora if hora < 0.0 else move_toward(hora, Juego.hora, dt * .5)
		_a_su_hora()
	_aplicar(false)


func _a_su_hora() -> void:
	var l := luz_a(hora)
	nivel.sol.light_color = l[0]
	fuerza = l[1]
	# tocar el cielo obliga a recalcular sus reflejos: solo cuando se nota
	if absf(l[2].b - tono.b) + absf(l[2].g - tono.g) > .012:
		tono = l[2]
		cielo.set_shader_parameter("tono", Vector3(tono.r, tono.g, tono.b))


static func luz_a(h: float) -> Array:
	for k in range(1, LUZ.size()):
		if h < LUZ[k][0]:
			var x := clampf(inverse_lerp(LUZ[k - 1][0], LUZ[k][0], h), 0.0, 1.0)
			return [(LUZ[k - 1][1] as Color).lerp(LUZ[k][1], x), lerpf(LUZ[k - 1][2], LUZ[k][2], x), (LUZ[k - 1][3] as Color).lerp(LUZ[k][3], x)]
	return LUZ[-1].slice(1)


func _rayos(dt: float) -> void:
	destello = maxf(destello - dt * 5.5, 0.0)
	if trueno > 0.0:
		trueno -= dt
		if trueno <= 0.0:
			Sonido.tocar("trueno" if trueno_cerca else "trueno_lejos", 0.0 if trueno_cerca else -2.0, randf_range(.88, 1.08))
			trueno = -1.01
			if trueno_cerca and nivel.jugador:
				nivel.suceso("trueno", nivel.jugador.global_position, 60.0)
	elif trueno < -1.0:
		trueno -= dt
	if a.lluvia < .9:
		return
	prox_rayo -= dt
	if prox_rayo <= 0.0:
		prox_rayo = randf_range(7.0, 18.0)
		trueno_cerca = randf() < .45
		trueno = randf_range(.25, .7) if trueno_cerca else randf_range(1.4, 3.0)
		destello = 1.0 if trueno_cerca else .5
		get_tree().create_timer(.13, false).timeout.connect(func() -> void: destello = maxf(destello, .85 if trueno_cerca else .35))


func _aplicar(ya: bool) -> void:
	racha += a.viento * get_process_delta_time()
	RenderingServer.global_shader_parameter_set("mojado", mojado)
	RenderingServer.global_shader_parameter_set("lluvia", a.lluvia)
	RenderingServer.global_shader_parameter_set("viento", a.viento)
	RenderingServer.global_shader_parameter_set("racha", racha)
	nivel.lluvia = lloviendo()
	var e := nivel.entorno
	var cub: float = a.nubes
	nivel.sol.light_energy = luz_sol * fuerza * lerpf(1.0, .10, cub) + destello * (2.6 if nivel.noche else 1.6)
	nivel.sol.shadow_opacity = lerpf(1.0, .5, cub)
	e.ambient_light_energy = luz_ambiente * lerpf(1.0, .86 if nivel.noche else 1.0, cub) * (1.0 + destello * 1.8)
	e.fog_density = base_niebla + a.lluvia * .0022 + a.niebla * (.022 if nivel.noche else .026)
	e.fog_sky_affect = lerpf(.15, .95, maxf(a.niebla, a.lluvia * .55))
	e.fog_light_color = color_niebla.lerp(Color(.10, .095, .105) if nivel.noche else Color(.50, .53, .56), maxf(a.niebla, cub * .6)) * (1.0 + destello)
	if e.volumetric_fog_enabled:
		e.volumetric_fog_density = .004 + a.niebla * .03 + a.lluvia * .008
	# el cielo recalcula sus reflejos al cambiar: solo cuando se nota
	_refresco -= get_process_delta_time()
	var v := Vector2(cub, destello)
	if ya or (destello > 0.0 and v != _cielo_puesto) or (_refresco <= 0.0 and v.distance_to(_cielo_puesto) > .004):
		_refresco = .25
		_cielo_puesto = v
		cielo.set_shader_parameter("nubes", cub)
		cielo.set_shader_parameter("rayo", destello)
	gotas.visible = a.lluvia > .01
	(gotas.multimesh.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("rayo", destello)
	if salpica:
		salpica.visible = a.lluvia > .05
	if hojas:
		hojas.visible = a.viento > .38
	if lente:
		var j := nivel.jugador
		lente.visible = a.lluvia > .3 and (j == null or j.coche == null)
		(lente.material as ShaderMaterial).set_shader_parameter("cantidad", a.lluvia)
	if nivel.dentro:      # bajo techo ni llueve ni salpica
		for x: Node3D in [gotas, salpica, hojas]:
			if x:
				x.visible = false
		if lente:
			lente.visible = false
		Sonido.clima(a.lluvia * .3, a.viento * .2)
		if not (nivel.dentro as Interior).al_raso():
			return
		gotas.visible = a.lluvia > .01
	if sonda and nivel.jugador:
		var p := nivel.jugador.global_position + Vector3(0, 2.2, 0)
		var quieta := nivel.jugador.coche != null and OS.has_feature("mobile")     # recapturar a toda velocidad cuesta demasiado
		if ya or (sonda.global_position.distance_to(p) > 14.0 and not quieta) or absf(_nubes_sonda - cub) > .3:
			_nubes_sonda = cub
			sonda.global_position = p
	Sonido.clima(a.lluvia, a.viento)

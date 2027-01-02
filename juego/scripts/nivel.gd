# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Nivel extends Node3D
## Base de todos los niveles jugables: colisiones, rejilla de caminos, visión y objetivo.

signal tick                    ## Un pulso por fotograma; muere con el nivel, así ninguna corrutina sobrevive.

const CELDA := 2.0
var jugador: Jugador
var dentro: Node3D               ## Comercio, piso o azotea en el que está el jugador.
var noche := false
var lluvia := false             ## Lo mantiene al día el clima.
var clima: Clima
var coordinados := false         ## Los vigilantes se avisan, cortan el paso y registran la zona.
var _reloj_apoyo := 0.0
var ocaso := false
var rejilla := AStarGrid2D.new()
var bloques: Array[Rect2] = []   ## Huellas de paredes y edificios (minimapa).
var estatico := StaticBody3D.new()
var borde := StaticBody3D.new()       ## Los límites invisibles del mapa: a los aparatos no les paran.
var mobiliario := StaticBody3D.new()   ## Farolas, bancos, papeleras...: se choca con ellos, pero no tapan la vista.
var objetivo: Variant = null     ## Node3D, Vector3 o null.
var objetivo_texto := ""
var segundos_despiste := 7.0
var visto_en := Vector3.INF     ## Último sitio donde alguien te vio; la radio lo comparte.
var entorno := Environment.new()
var sol := DirectionalLight3D.new()


func _process(dt: float) -> void:
	tick.emit()
	if coordinados and jugador and not Juego.bloqueado:
		_reloj_apoyo -= dt
		if _reloj_apoyo <= 0.0:
			_reloj_apoyo = 1.0
			_cortar_el_paso()


## Si uno persigue, los más cercanos no corren detrás: van a donde el jugador va a estar.
func _cortar_el_paso() -> void:
	var visto := false
	var apoyo: Array[Npc] = []
	for n: Npc in get_tree().get_nodes_in_group("vigilantes"):
		if n.persigue:
			visto = visto or n.sin_ver < 1.0
		elif n.policial and not n.quieto and n.global_position.distance_to(jugador.global_position) < 55.0:
			apoyo.append(n)
	if not visto or apoyo.is_empty():
		return
	var pj := visto_en if visto_en != Vector3.INF else jugador.global_position
	var v := jugador.velocity if jugador.coche == null else jugador.coche.velocity
	var lado := v.normalized().cross(Vector3.UP) * 7.0
	apoyo.sort_custom(func(a: Npc, b: Npc) -> bool: return a.global_position.distance_squared_to(pj) < b.global_position.distance_squared_to(pj))
	for k in mini(1 + Juego.dia / 2, apoyo.size()):
		var p: Vector3 = pj + v * 2.4 + lado * [0.0, 1.0, -1.0, 2.0][k % 4]
		var c := celda_libre(p)
		if rejilla.is_in_boundsv(c):
			apoyo[k].investigar(Vector3(c.x + .5, 0, c.y + .5) * CELDA)


## Rincones transitables alrededor de un punto, los más próximos primero.
func puntos_de_busca(pos: Vector3, cuantos: int) -> Array[Vector3]:
	var r: Array[Vector3] = []
	for k in cuantos * 3:
		var a := randf() * TAU
		var p := pos + Vector3(cos(a), 0, sin(a)) * randf_range(6.0, 17.0)
		if libre(p) and r.size() < cuantos:
			r.append(p)
	return r


## Los [param cuantos] vigilantes más cercanos acuden y registran la zona. Si no hay nadie cerca, vienen dos de más lejos.
func dar_alarma(pos: Vector3, radio := 70.0, cuantos := 4) -> int:
	var v: Array[Npc] = []
	for n: Npc in get_tree().get_nodes_in_group("vigilantes"):
		if n.policial and not n.persigue:
			v.append(n)
	v.sort_custom(func(a: Npc, b: Npc) -> bool: return a.global_position.distance_squared_to(pos) < b.global_position.distance_squared_to(pos))
	var van := 0
	for n in v:
		if van < cuantos and (van < 2 or n.global_position.distance_to(pos) < radio):
			n.registrar(pos)
			van += 1
	return van


## Se ha oído un grito de verdad: la ciudad puede reaccionar (las terrazas se callan).
func sobresalto(_p: Vector3) -> void:
	pass


## Algo que oye y ve la gente de alrededor. Devuelve cuántos se han enterado.
func suceso(tipo: String, pos: Vector3, radio: float, con_vista := false) -> int:
	var c := 0
	for n: Npc in get_tree().get_nodes_in_group("npcs"):
		if n.mente and not n.muerto and n.global_position.distance_to(pos) < radio and (not con_vista or paso_directo(n.global_position, pos)):
			n.mente.percibe(tipo, pos)
			c += 1
	return c


## [param hasta_x]: borde este, si el nivel no es simétrico.
func preparar(medio_x: float, medio_z: float, hasta_x := 0.0, sur := 0.0) -> void:
	var este := hasta_x if hasta_x > 0.0 else medio_x
	estatico.collision_layer = 1
	add_child(estatico)
	add_child(borde)
	mobiliario.collision_layer = 8
	add_child(mobiliario)
	rejilla.region = Rect2i(int(-medio_x / CELDA), int(-medio_z / CELDA), int((medio_x + este) / CELDA), int((medio_z + maxf(sur, medio_z)) / CELDA))
	rejilla.cell_size = Vector2(CELDA, CELDA)
	rejilla.offset = Vector2(CELDA / 2, CELDA / 2)
	rejilla.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	rejilla.update()
	if sur > medio_z:      # la ciudad: el valle acaba en medio_z y el mar y el aeropuerto siguen hasta sur
		var z := (sur - medio_z) / 2
		rejilla.fill_solid_region(Rect2i(rejilla.region.position.x, int(medio_z / CELDA), int((medio_x - 256.0) / CELDA), int((sur - medio_z) / CELDA)), true)
		for q: Array in [[Vector3((este - medio_x) / 2, 6, -medio_z - .5), Vector3(medio_x + este, 12, 1)], [Vector3(-(medio_x + 257.0) / 2, 6, medio_z + .5), Vector3(medio_x - 257.0, 12, 1)],
				[Vector3(-medio_x - .5, 6, 0), Vector3(1, 12, medio_z * 2)], [Vector3(este + .5, 6, z), Vector3(1, 12, medio_z + sur)], [Vector3((este - 257.0) / 2, 6, sur + .5), Vector3(este + 257.0, 12, 1)], [Vector3(-257.0, 6, medio_z + z), Vector3(1, 12, sur - medio_z)]]:
			colision(q[0], q[1], borde)
		return
	for s in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var t := Vector3(1, 12, medio_z * 2) if s.x != 0 else Vector3(medio_x + este, 12, 1)
		colision(Vector3((este - medio_x) / 2 if s.x == 0.0 else (este + .5 if s.x > 0.0 else -medio_x - .5), 6, s.z * (medio_z + .5)), t, borde)


func colision(centro: Vector3, tam: Vector3, en: StaticBody3D = estatico) -> CollisionShape3D:
	var f := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = tam
	f.shape = b
	f.position = centro
	en.add_child(f)
	return f


## Objeto de la calle con el que se choca. Solo ocupa la casilla en la que está.
func mueble(pos: Vector3, tam: Vector3, giro := 0.0) -> void:
	var f := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = tam
	f.shape = b
	f.position = pos + Vector3(0, tam.y / 2, 0)
	f.rotation.y = giro
	mobiliario.add_child(f)
	marcar(pos, .1, .1, true, 0.0)


## Marca una huella como intransitable y añade su colisión.
func obstaculo(centro: Vector3, ancho: float, fondo: float, alto: float, en_mapa := true, margen := 0.35) -> CollisionShape3D:
	marcar(centro, ancho, fondo, true, margen)
	if en_mapa:
		bloques.append(Rect2(centro.x - ancho / 2, centro.z - fondo / 2, ancho, fondo))
	return colision(Vector3(centro.x, alto / 2, centro.z), Vector3(ancho, alto, fondo))


func marcar(centro: Vector3, ancho: float, fondo: float, solido: bool, m := 0.35) -> void:
	for x in range(floori((centro.x - ancho / 2 - m) / CELDA), ceili((centro.x + ancho / 2 + m) / CELDA)):
		for z in range(floori((centro.z - fondo / 2 - m) / CELDA), ceili((centro.z + fondo / 2 + m) / CELDA)):
			if rejilla.is_in_boundsv(Vector2i(x, z)):
				rejilla.set_point_solid(Vector2i(x, z), solido)


func celda(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELDA), floori(p.z / CELDA))


func libre(p: Vector3) -> bool:
	var c := celda(p)
	return rejilla.is_in_boundsv(c) and not rejilla.is_point_solid(c)


func celda_libre(p: Vector3, lejos := 6) -> Vector2i:
	var c := celda(p)
	for r in lejos:
		for x in range(-r, r + 1):
			for z in range(-r, r + 1):
				var q := c + Vector2i(x, z)
				if maxi(absi(x), absi(z)) == r and rejilla.is_in_boundsv(q) and not rejilla.is_point_solid(q):
					return q
	return c


func camino(a: Vector3, b: Vector3) -> PackedVector3Array:
	var r := PackedVector3Array()
	var ca := celda_libre(a)
	var cb := celda_libre(b)
	if not rejilla.is_in_boundsv(ca) or not rejilla.is_in_boundsv(cb):
		return r
	for p in rejilla.get_point_path(ca, cb):
		r.append(Vector3(p.x, maxf(suelo(Vector3(p.x, 99, p.y)), -1.5), p.y))
	return r


func paso_directo(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a + Vector3.UP, b + Vector3.UP, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func linea_libre(ojo: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(ojo, jugador.global_position + Vector3.UP * (0.7 if jugador.agachado else 1.4), 1 | 128)
	q.hit_from_inside = true   # nadie ve desde dentro de una pared
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## 0 si no ve al jugador; si lo ve, más cuanto más cerca esté.
func visibilidad(ojo: Vector3, frente: Vector3, alcance: float, angulo: float) -> float:
	var dif := jugador.global_position - ojo
	if absf(dif.y + 1.6) > 4.0:      # ni a quien está en un tejado ni a quien pasa por debajo del puente
		return 0.0
	dif.y = 0.0
	var d := dif.length()
	var a := alcance * (1.35 if jugador.linterna and noche else 1.0) * (0.68 if jugador.agachado and jugador.carga == null else 1.0) * (clima.vision() if clima else 1.0)
	var desvio := frente.angle_to(dif / d) if d > 0.8 else 0.0
	if d > a or desvio > angulo:
		return 0.0
	if not linea_libre(ojo):
		return 0.0
	# por el rabillo del ojo se ve igual de lejos, pero cuesta más darse cuenta
	return lerpf(1.8, 0.45, d / a) * (1.0 if desvio < .65 else remap(desvio, .65, maxf(angulo, .66), 1.0, .5))


func punto_lejano(de: Vector3) -> Vector3:
	return -de


func alerta_maxima() -> float:
	var m := 0.0
	for n: Npc in get_tree().get_nodes_in_group("vigilantes"):
		m = maxf(m, 1.0 if n.persigue else n.alerta)
	return m


func perseguido() -> bool:
	for n: Npc in get_tree().get_nodes_in_group("vigilantes"):
		if n.persigue:
			return true
	for c: Coche in get_tree().get_nodes_in_group("coches"):
		if c.persigue:
			return true
	return false


func fijar_objetivo(texto: String, donde: Variant = null) -> void:
	objetivo_texto = texto
	objetivo = donde
	UI.objetivo(texto)


func posicion_objetivo() -> Vector3:
	if dentro and not dentro is Terminal:      # la terminal está en su sitio: allí el mapa sigue valiendo
		return Vector3.INF
	if objetivo is Vector3:
		return objetivo
	if is_instance_valid(objetivo) and objetivo is Node3D and objetivo.is_inside_tree():
		return objetivo.global_position
	return Vector3.INF


func poner_punto(q: Punto, pos: Vector3) -> Punto:
	q.position = pos
	add_child(q)
	return q


# --- Reglas que cada nivel redefine ---
func es_sospechoso(_n: Npc) -> bool:
	return false


func alertado(_n: Npc) -> void:
	pass


func pillado(_por: Node3D) -> void:
	pass


func grabado_por(_c: CamaraSeg) -> void:
	pass


## El jugador ha pegado a alguien que no buscaba pelea.
func agresion(_n: Npc) -> void:
	pass


## Alguien se rinde o acaba en el suelo.
func vencido(_n: Npc, _en_el_suelo: bool) -> void:
	pass


## El jugador pierde una pelea.
func noqueado() -> void:
	jugador.salud = .5


## El jugador se ha caído de una azotea de [param _metros].
func estrellado(_metros: float) -> void:
	noqueado()


## Se ha estrellado a los mandos de un aparato.
func accidentado(_a: Coche, metros: float) -> void:
	estrellado(metros)


func cuerpo_soltado() -> void:
	pass


## Un testigo ha terminado de llamar a la policía.
func denuncia(_n: Npc, _que: String, pos: Vector3) -> void:
	dar_alarma(pos)


## Un testigo ha colgado por las malas.
func callado(_n: Npc) -> void:
	pass


func cuerpo_hallado(_n: Npc, _cuerpo: Npc) -> void:
	pass


## Lo que el tiempo deja ver, sin contar los relámpagos.
func vision_clima() -> float:
	return minf(clima.vision(), 1.0) if clima else 1.0


func puede_subir(c: Coche) -> bool:
	if c.cerrado:
		UI.aviso(c.cerrado)
	return c.cerrado == ""


## Quien conducía se baja porque el jugador se queda el coche.
func desalojar(_c: Coche) -> void:
	pass


## Un cuerpo echado al agua mar adentro.
func cuerpo_al_mar(c: Coche) -> void:
	c.cuerpo.queue_free()
	c.cuerpo = null
	Sonido.tocar("chapuzon")


func sacar_del_maletero(c: Coche) -> void:
	var n := c.cuerpo
	c.cuerpo = null
	jugador.coger(n)


# --- Fosa: mientras se cava, el suelo deja de dibujarse en ese hueco ---
var suelos: Array[ShaderMaterial] = []
var _con_fosa := false
static var _suelo_abierto: Shader


func abrir_fosa(pos: Vector3, giro: float, medio: Vector2) -> void:
	RenderingServer.global_shader_parameter_set("fosa", Vector4(pos.x, pos.z, medio.x, medio.y))
	RenderingServer.global_shader_parameter_set("fosa_giro", giro)
	if _con_fosa:
		return
	_con_fosa = true
	if _suelo_abierto == null:
		_suelo_abierto = Shader.new()
		_suelo_abierto.code = Clima.sombreador("suelo").code.replace("\"clima.gdshaderinc\"", "\"res://sombreadores/clima.gdshaderinc\"").replace("//FOSA", "if (en_fosa(w.xz, 1.0) < 1.0) discard;")
	for m in suelos:
		m.shader = _suelo_abierto


func _exit_tree() -> void:
	cerrar_fosa()


func cerrar_fosa() -> void:
	if not _con_fosa:
		return
	_con_fosa = false
	RenderingServer.global_shader_parameter_set("fosa", Vector4(0, -9999, .01, .01))
	for m in suelos:
		m.shader = Clima.sombreador("suelo")


func meter_en_maletero(c: Coche) -> void:
	var n := jugador.quitar_carga()
	c.cuerpo = n
	c.ruta.clear()
	c.rapidez = 0.0
	n.reparent(c, false)
	n.visible = false
	UI.aviso("Está en el maletero. Conduce con calma.")


# --- Ayudas de construcción ---
## Cuadro eléctrico o grabador con la puerta abierta, a la altura de las manos. [param cara]: hacia dónde mira.
func cuadro(en: Vector3, cara: Vector3, poste := false) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(en.x, altura(en), en.z)
	n.rotation.y = atan2(cara.x, cara.z)
	var m := Recursos.modelo("cuadro")
	m.position.y = 1.32
	n.add_child(m)
	if poste:
		caja(Vector3(0, .8, -.14), Vector3(.09, 1.6, .09), Recursos.color(Color(.16, .165, .17), .5), n)
	else:
		caja(Vector3(.1, 2.6, -.06), Vector3(.03, 2.1, .03), Recursos.color(Color(.16, .165, .17), .5), n)
	add_child(n)
	return n


func caja(centro: Vector3, tam: Vector3, mat: Material, padre: Node3D = self) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Recursos.malla_caja(tam, mat)
	m.position = centro
	padre.add_child(m)
	return m


func muro(centro: Vector3, ancho: float, fondo: float, alto: float, mat: Material) -> Array:
	return [caja(Vector3(centro.x, alto / 2, centro.z), Vector3(ancho, alto, fondo), mat), obstaculo(centro, ancho, fondo, alto)]


## Altura real del terreno bajo [param p]: puentes, playas, fondo del mar.
func suelo(_p: Vector3) -> float:
	return 0.0


## Quita a [param v] lo que iría contra una pendiente mayor que [param tope], mirando [param d] metros por delante.
func ladera(p: Vector3, v: Vector3, d: float, tope: float) -> Vector3:
	var h := suelo(p)
	if absf(suelo(p + v.normalized() * d) - h) < tope * d or h < -.9:
		return v
	var g := Vector3(suelo(p + Vector3(.4, 0, 0)) - suelo(p - Vector3(.4, 0, 0)), 0, suelo(p + Vector3(0, 0, .4)) - suelo(p - Vector3(0, 0, .4)))
	if g.length() < .01:
		return Vector3.ZERO
	v = v.slide(g.normalized())
	return v if absf(suelo(p + v.normalized() * d) - h) < tope * d else Vector3.ZERO


## Altura visual del suelo (la acera está unos centímetros por encima de la calzada).
func altura(_p: Vector3) -> float:
	return 0.0


const CIELO := """
shader_type sky;
uniform float noche = 0.0;
uniform float nubes = 0.0;
uniform float rayo = 0.0;
uniform float energia = 1.0;
uniform float energia2 = 1.0;
uniform vec3 tono = vec3(1.0);
uniform sampler2D foto : filter_linear, repeat_enable, source_color;
uniform sampler2D foto2 : filter_linear, repeat_enable, source_color;
void sky(){
	vec3 c = min(texture(foto, SKY_COORDS).rgb, vec3(12.0)) * energia;
	vec3 n = texture(foto2, vec2(SKY_COORDS.x, min(SKY_COORDS.y, 0.40))).rgb;   // sin el horizonte de la foto
	float g = dot(n, vec3(0.33));
	n = mix(vec3(g), n, 0.6) * energia2 * mix(vec3(1.0), vec3(0.86, 0.72, 0.66), noche);   // de noche las nubes devuelven la luz naranja de la ciudad
	c = mix(c, n, smoothstep(0.0, 0.95, nubes));
	c += noche * vec3(0.115, 0.080, 0.062) * exp(-max(EYEDIR.y, 0.0) * 6.0) * 0.5 + noche * vec3(0.006, 0.008, 0.016);
	COLOR = c * tono + rayo * vec3(0.55, 0.62, 0.85) * (0.25 + smoothstep(0.1, 1.0, g));
}"""
## Dirección hacia el sol medida en cada fotografía del cielo.
const SOLES := {"dia": Vector3(-.375, .743, .554), "ocaso": Vector3(-.55, .3, .76), "noche": Vector3(-.45, .75, .48)}


func ambientar(de_noche: bool, niebla := 0.0035) -> void:
	noche = de_noche
	Recursos.poner_noche(de_noche)
	var momento := "noche" if de_noche else ("ocaso" if ocaso else "dia")
	var bueno := RenderingServer.get_current_rendering_method() == "forward_plus"
	var movil := OS.has_feature("mobile")
	var q := Clima.calidad()
	var sh := Shader.new()
	sh.code = CIELO
	var cielo := ShaderMaterial.new()
	cielo.shader = sh
	cielo.set_shader_parameter("noche", 1.0 if de_noche else 0.0)
	cielo.set_shader_parameter("energia", {"dia": 1.0, "ocaso": .8, "noche": .06}[momento])
	cielo.set_shader_parameter("energia2", .035 if de_noche else .62)
	cielo.set_shader_parameter("foto", load("res://texturas/cielo_%s.hdr" % momento))
	cielo.set_shader_parameter("foto2", load("res://texturas/cielo_nublado.hdr"))
	var c := Sky.new()
	c.sky_material = cielo
	c.radiance_size = Sky.RADIANCE_SIZE_256   # obligatorio con el proceso en tiempo real
	c.process_mode = Sky.PROCESS_MODE_REALTIME
	entorno.background_mode = Environment.BG_SKY
	entorno.sky = c
	entorno.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	entorno.ambient_light_color = Color(.5, .5, .57) if de_noche else Color(.63, .7, .8)
	entorno.ambient_light_sky_contribution = .15 if de_noche else 1.0
	entorno.ambient_light_energy = 2.4 if de_noche else 1.0
	entorno.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	if bueno:
		entorno.ssao_enabled = true
		entorno.ssao_radius = 1.6
		entorno.ssao_intensity = 2.4
		entorno.ssil_enabled = q >= 2
		entorno.ssr_enabled = q > 0
		entorno.ssr_max_steps = 48
		entorno.volumetric_fog_enabled = q >= 2
		entorno.volumetric_fog_length = 90.0
		entorno.volumetric_fog_albedo = Color(.82, .85, .9)
		entorno.volumetric_fog_sky_affect = .0
		entorno.volumetric_fog_ambient_inject = .25
	entorno.tonemap_mode = Environment.TONE_MAPPER_AGX
	entorno.tonemap_agx_contrast = 1.32
	entorno.glow_enabled = true
	entorno.glow_intensity = 0.7 if de_noche else 0.25
	entorno.glow_bloom = 0.03 if de_noche else 0.0
	entorno.glow_hdr_threshold = 0.95
	entorno.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	entorno.adjustment_enabled = true
	entorno.adjustment_contrast = 1.03
	entorno.adjustment_saturation = 1.14
	entorno.tonemap_exposure = 1.7 if de_noche else (1.2 if ocaso else 1.15)
	entorno.fog_enabled = true
	entorno.fog_light_color = Color(.085, .07, .085) if de_noche else Color(.6, .65, .7)
	entorno.fog_density = niebla
	entorno.fog_sky_affect = 0.15
	entorno.fog_aerial_perspective = 0.0 if de_noche else .35
	var we := WorldEnvironment.new()
	we.environment = entorno
	add_child(we)
	sol.basis = Basis.looking_at(-(SOLES[momento] as Vector3).normalized())
	sol.light_color = Color(.62, .7, .95) if de_noche else Color(1, .95, .88)
	sol.light_energy = 0.7 if de_noche else 3.2
	sol.light_angular_distance = 0.0 if movil else .6
	sol.shadow_enabled = q > 0 and not (movil and de_noche)
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if movil and q < 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sol.directional_shadow_max_distance = 45.0 if movil and q < 2 else (70.0 if movil and q < 3 else 110.0)
	if q == 3:
		sol.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sol.directional_shadow_blend_splits = true
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 3072, 4096][q], movil)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][q])
	add_child(sol)

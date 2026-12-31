# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Nivel extends Node3D
## Base de todos los niveles jugables: colisiones, rejilla de caminos, visión y objetivo.

signal tick                    ## Un pulso por fotograma; muere con el nivel, así ninguna corrutina sobrevive.

const CELDA := 2.0
var jugador: Jugador
var noche := false
var lluvia := false
var ocaso := false
var rejilla := AStarGrid2D.new()
var bloques: Array[Rect2] = []   ## Huellas de paredes y edificios (minimapa).
var estatico := StaticBody3D.new()
var objetivo: Variant = null     ## Node3D, Vector3 o null.
var objetivo_texto := ""
var segundos_despiste := 7.0
var entorno := Environment.new()
var sol := DirectionalLight3D.new()


func _process(_dt: float) -> void:
	tick.emit()


func preparar(medio_x: float, medio_z: float) -> void:
	estatico.collision_layer = 1
	add_child(estatico)
	rejilla.region = Rect2i(int(-medio_x / CELDA), int(-medio_z / CELDA), int(medio_x * 2 / CELDA), int(medio_z * 2 / CELDA))
	rejilla.cell_size = Vector2(CELDA, CELDA)
	rejilla.offset = Vector2(CELDA / 2, CELDA / 2)
	rejilla.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	rejilla.update()
	for s in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var t := Vector3(1, 12, medio_z * 2) if s.x != 0 else Vector3(medio_x * 2, 12, 1)
		colision(Vector3(s.x * (medio_x + .5), 6, s.z * (medio_z + .5)), t)


func colision(centro: Vector3, tam: Vector3) -> CollisionShape3D:
	var f := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = tam
	f.shape = b
	f.position = centro
	estatico.add_child(f)
	return f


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


func celda_libre(p: Vector3) -> Vector2i:
	var c := celda(p)
	for r in 6:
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
		r.append(Vector3(p.x, 0, p.y))
	return r


func paso_directo(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a + Vector3.UP, b + Vector3.UP, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func linea_libre(ojo: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(ojo, jugador.global_position + Vector3.UP * (0.7 if jugador.agachado else 1.4), 1)
	q.hit_from_inside = true   # nadie ve desde dentro de una pared
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## 0 si no ve al jugador; si lo ve, más cuanto más cerca esté.
func visibilidad(ojo: Vector3, frente: Vector3, alcance: float, angulo: float) -> float:
	var dif := jugador.global_position - ojo
	dif.y = 0.0
	var d := dif.length()
	var a := alcance * (0.68 if jugador.agachado and jugador.carga == null else 1.0)
	if d > a or (d > 0.8 and frente.angle_to(dif / d) > angulo):
		return 0.0
	if not linea_libre(ojo):
		return 0.0
	return lerpf(1.8, 0.45, d / a)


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


func cuerpo_soltado() -> void:
	pass


func puede_subir(_c: Coche) -> bool:
	return true


func meter_en_maletero(c: Coche) -> void:
	var n := jugador.quitar_carga()
	c.cuerpo = n
	c.ruta.clear()
	c.rapidez = 0.0
	n.reparent(c, false)
	n.visible = false
	Sonido.tocar("golpe", -10.0)
	UI.aviso("Está en el maletero. Conduce con calma.")


# --- Ayudas de construcción ---
func caja(centro: Vector3, tam: Vector3, mat: Material, padre: Node3D = self) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Recursos.malla_caja(tam, mat)
	m.position = centro
	padre.add_child(m)
	return m


func muro(centro: Vector3, ancho: float, fondo: float, alto: float, mat: Material) -> Array:
	return [caja(Vector3(centro.x, alto / 2, centro.z), Vector3(ancho, alto, fondo), mat), obstaculo(centro, ancho, fondo, alto)]


## Altura visual del suelo (la acera está unos centímetros por encima de la calzada).
func altura(_p: Vector3) -> float:
	return 0.0


const CIELO := """
shader_type sky;
uniform float noche = 0.0;
uniform float gris = 0.0;
uniform float energia = 1.0;
uniform sampler2D foto : filter_linear, repeat_enable, source_color;
void sky(){
	vec3 c = min(texture(foto, SKY_COORDS).rgb, vec3(12.0)) * energia;
	c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(0.85, 0.92, 1.0), gris);
	// resplandor de la ciudad en el horizonte
	c += noche * vec3(0.115, 0.080, 0.062) * exp(-max(EYEDIR.y, 0.0) * 6.0) * 0.5 + noche * vec3(0.006, 0.008, 0.016);
	COLOR = c;
}"""
## Dirección hacia el sol medida en cada fotografía del cielo.
const SOLES := {"dia": Vector3(-.375, .743, .554), "ocaso": Vector3(-.55, .3, .76), "noche": Vector3(-.45, .75, .48)}


func ambientar(de_noche: bool, niebla := 0.0035) -> void:
	noche = de_noche
	Recursos.poner_noche(de_noche)
	var momento := "noche" if de_noche else ("ocaso" if ocaso else "dia")
	var sh := Shader.new()
	sh.code = CIELO
	var cielo := ShaderMaterial.new()
	cielo.shader = sh
	cielo.set_shader_parameter("noche", 1.0 if de_noche else 0.0)
	cielo.set_shader_parameter("gris", .8 if lluvia else 0.0)
	cielo.set_shader_parameter("energia", {"dia": 1.0, "ocaso": .8, "noche": .06}[momento])
	cielo.set_shader_parameter("foto", load("res://texturas/cielo_%s.hdr" % momento))
	var c := Sky.new()
	c.sky_material = cielo
	c.radiance_size = Sky.RADIANCE_SIZE_128
	entorno.background_mode = Environment.BG_SKY
	entorno.sky = c
	entorno.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	entorno.ambient_light_color = Color(.5, .5, .57) if de_noche else Color(.63, .7, .8)
	entorno.ambient_light_sky_contribution = .15 if de_noche else 1.0
	entorno.ambient_light_energy = 2.7 if de_noche else 1.0
	entorno.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		entorno.ssao_enabled = true
		entorno.ssao_radius = 1.6
		entorno.ssao_intensity = 2.2
		entorno.ssr_enabled = lluvia
		entorno.ssr_max_steps = 48
	entorno.tonemap_mode = Environment.TONE_MAPPER_ACES
	entorno.tonemap_white = 6.0
	entorno.glow_enabled = true
	entorno.glow_intensity = 0.9 if de_noche else 0.35
	entorno.glow_bloom = 0.04 if de_noche else 0.0
	entorno.glow_hdr_threshold = 0.95
	entorno.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	entorno.adjustment_enabled = true
	entorno.adjustment_contrast = 1.05
	entorno.adjustment_saturation = 1.08
	entorno.tonemap_exposure = 1.35 if de_noche else (1.3 if ocaso else 1.9)
	# el renderizador móvil recorta las altas luces; en Forward+ la misma exposición quema las aceras
	if not de_noche and RenderingServer.get_current_rendering_method() == "forward_plus":
		entorno.tonemap_exposure *= .62
	entorno.fog_enabled = true
	entorno.fog_light_color = Color(.085, .07, .085) if de_noche else Color(.6, .65, .7)
	entorno.fog_density = niebla
	entorno.fog_sky_affect = 0.15
	var we := WorldEnvironment.new()
	we.environment = entorno
	add_child(we)
	sol.basis = Basis.looking_at(-(SOLES[momento] as Vector3).normalized())
	sol.light_color = Color(.62, .7, .95) if de_noche else Color(1, .95, .88)
	sol.light_energy = 0.7 if de_noche else 3.2
	var movil := OS.has_feature("mobile")
	sol.shadow_enabled = not (movil and de_noche)
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if movil else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sol.directional_shadow_max_distance = 45.0 if movil else 90.0
	add_child(sol)


## Lluvia sin partículas: un MultiMesh que envuelve la cámara y cae en el shader.
func llover() -> void:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform;
varying float a;
void vertex(){
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 caja = vec3(26.0, 15.0, 26.0);
	o.y -= TIME * (17.0 + fract(o.x * 3.7) * 6.0);
	o = cam + mod(o - cam, caja) - caja * 0.5;
	vec3 lado = normalize(cross(vec3(0.0, 1.0, 0.0), cam - o));
	vec3 w = o + lado * VERTEX.x + vec3(0.06, 1.0, 0.0) * VERTEX.y;
	a = smoothstep(0.8, 3.0, distance(o, cam)) * step(0.0, w.y);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment(){ ALBEDO = vec3(0.62, 0.70, 0.85); ALPHA = a * 0.20 * (1.0 - abs(UV.y - 0.5) * 2.0); }"""
	var m := ShaderMaterial.new()
	m.shader = s
	var q := QuadMesh.new()
	q.size = Vector2(0.014, 0.75)
	q.material = m
	var r := RandomNumberGenerator.new()
	var t: Array[Transform3D] = []
	for k in (450 if OS.has_feature("mobile") else 900):
		t.append(Transform3D(Basis(), Vector3(r.randf() * 26.0, r.randf() * 15.0, r.randf() * 26.0)))
	var mi := Recursos.multiplicar(self, q, t)
	mi.custom_aabb = AABB(Vector3(-5000, -100, -5000), Vector3(10000, 300, 10000))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

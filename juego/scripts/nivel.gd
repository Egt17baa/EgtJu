# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Nivel extends Node3D
## Base de todos los niveles jugables: colisiones, rejilla de caminos, visión y objetivo.

signal tick                    ## Un pulso por fotograma; muere con el nivel, así ninguna corrutina sobrevive.

const CELDA := 2.0
var jugador: Jugador
var noche := false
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
	var b := BoxMesh.new()
	b.size = tam
	b.material = mat
	m.mesh = b
	m.position = centro
	padre.add_child(m)
	return m


func muro(centro: Vector3, ancho: float, fondo: float, alto: float, mat: Material) -> Array:
	return [caja(Vector3(centro.x, alto / 2, centro.z), Vector3(ancho, alto, fondo), mat), obstaculo(centro, ancho, fondo, alto)]


func ambientar(de_noche: bool, niebla := 0.0035) -> void:
	noche = de_noche
	Recursos.poner_noche(de_noche)
	var cielo := ProceduralSkyMaterial.new()
	if de_noche:
		cielo.sky_top_color = Color(.012, .018, .045)
		cielo.sky_horizon_color = Color(.1, .085, .12)
		cielo.ground_horizon_color = Color(.08, .07, .1)
		cielo.ground_bottom_color = Color(.02, .02, .03)
		cielo.sun_angle_max = 3.0
	else:
		cielo.sky_top_color = Color(.17, .36, .65)
		cielo.sky_horizon_color = Color(.72, .74, .74)
		cielo.ground_horizon_color = Color(.62, .62, .6)
		cielo.ground_bottom_color = Color(.3, .3, .3)
	var c := Sky.new()
	c.sky_material = cielo
	c.radiance_size = Sky.RADIANCE_SIZE_64
	entorno.background_mode = Environment.BG_SKY
	entorno.sky = c
	entorno.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	entorno.ambient_light_color = Color(.42, .5, .78) if de_noche else Color(.62, .7, .82)
	entorno.ambient_light_energy = 0.95 if de_noche else 0.75
	entorno.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	entorno.tonemap_exposure = 1.0 if de_noche else 1.3
	entorno.fog_enabled = true
	entorno.fog_light_color = Color(.07, .07, .11) if de_noche else Color(.66, .76, .88)
	entorno.fog_density = niebla
	entorno.fog_sky_affect = 0.15
	var we := WorldEnvironment.new()
	we.environment = entorno
	add_child(we)
	sol.rotation = Vector3(-0.75, 0.6, 0) if de_noche else Vector3(-0.85, -0.7, 0)
	sol.light_color = Color(.5, .62, 1) if de_noche else Color(1, .93, .8)
	sol.light_energy = 0.55 if de_noche else 1.9
	var movil := OS.has_feature("mobile")
	sol.shadow_enabled = not (movil and de_noche)
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if movil else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sol.directional_shadow_max_distance = 45.0 if movil else 80.0
	add_child(sol)

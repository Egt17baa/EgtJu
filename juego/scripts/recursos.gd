# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Recursos
## Modelos y materiales compartidos. Comparte materiales para reducir cambios de estado en la GPU.

static var _escenas := {}
static var _mats := {}
static var _colores := {}


## Material del modelo -> [textura, metros que cubre, rugosidad]
const TEX := {
	"ladrillo": ["ladrillo", 1.5, .9], "yeso": ["revoco", 3.0, .9], "torre": ["hormigon", 3.3, .7], "hormigon": ["hormigon", 3.0, .85],
	"piedra": ["revoco", 2.0, .8], "techo": ["asfalto", 3.0, .95], "teja": ["teja", 1.6, .8], "madera": ["madera", .7, .7], "tronco": ["madera", 1.0, .95],
	"hoja": ["hierba", 1.6, .9], "hoja2": ["hierba", 1.6, .9], "contenedor": ["revoco", 2.0, .6], "granero": ["madera", 2.4, .85], "tierra": ["asfalto", 1.5, 1.0],
	"camisa": ["tela", .4, .9], "pantalon": ["tela", .4, .9], "capucha": ["tela", .4, .95], "gorra": ["tela", .4, .8], "toldo": ["tela", .8, .9],
}
const MUROS := ["ladrillo", "yeso", "torre", "hormigon"]


static func _ventana() -> ShaderMaterial:
	var s := Shader.new()
	s.code = """
shader_type spatial;
uniform float noche = 0.0;
varying flat float base;
float h(float x){ return fract(sin(x * 91.7) * 4375.85); }
void vertex(){ vec3 o = MODEL_MATRIX[3].xyz; base = floor(dot(o, vec3(1.37, 0.0, 2.91))); }
void fragment(){
	float id = floor(UV.x);
	bool tienda = id >= 1000.0;
	vec2 p = vec2(fract(UV.x), 1.0 - UV.y);          // p.y = 0 abajo
	float r = h(id + base * 0.731);
	float r2 = h(id * 1.7 + base);
	// marco y parteluz
	vec2 b = min(p, 1.0 - p) * (tienda ? vec2(30.0, 14.0) : vec2(13.0, 16.0));
	float marco = 1.0 - smoothstep(0.7, 1.0, min(b.x, b.y));
	if (!tienda) marco = max(marco, 1.0 - smoothstep(0.012, 0.022, abs(p.x - 0.5)));
	// interior: cortinas a los lados, persiana a distinta altura, techo iluminado
	float cort = smoothstep(0.0, 0.03, abs(p.x - 0.5) - mix(0.18, 0.52, r2));
	float pers = step(1.0 - r2 * r2 * 0.75, p.y);
	float enc = tienda ? step(0.35, r) : step(0.62, r);
	vec3 luz = mix(vec3(1.0, 0.60, 0.26), vec3(0.62, 0.80, 1.0), step(0.9, r));
	luz *= 0.35 + 0.65 * p.y;
	luz *= mix(1.0, 0.55, cort) * (1.0 - 0.75 * pers);
	if (tienda) {                                     // estanterias y genero
		float fila = floor(p.y * 5.0);
		float g = h(floor(p.x * 26.0) + fila * 31.0 + id);
		float alto = step(fract(p.y * 5.0), 0.25 + 0.6 * g) * step(p.y, 0.62);
		luz = mix(luz * 1.15, mix(vec3(0.25, 0.12, 0.06), vec3(0.6, 0.55, 0.45), g), alto * 0.75);
	}
	// de dia el cristal refleja un cielo inventado que cambia con la mirada
	vec3 ref = reflect(-VIEW, NORMAL);
	ref = (INV_VIEW_MATRIX * vec4(ref, 0.0)).xyz;
	float f = pow(1.0 - max(dot(VIEW, NORMAL), 0.0), 3.0);
	vec3 cielo = mix(vec3(0.16, 0.19, 0.21), vec3(0.34, 0.47, 0.60), smoothstep(-0.05, 0.5, ref.y + 0.06 * sin(ref.x * 9.0 + r * 6.0)));
	vec3 dia = mix(luz * 0.16, cielo, 0.45 + 0.5 * f);
	vec3 cr = mix(dia, vec3(0.012, 0.016, 0.028) + f * 0.05, noche);
	ALBEDO = mix(cr, vec3(0.09, 0.09, 0.10), marco);
	ROUGHNESS = mix(0.12, 0.6, marco);
	SPECULAR = 0.6;
	EMISSION = luz * enc * noche * (1.0 - marco) * (tienda ? 1.5 : 0.5 + 0.9 * r2);
}"""
	var m := ShaderMaterial.new()
	m.shader = s
	return m


## Material con textura repetida cada [param metros].
static func tex(c: Color, nombre: String, metros := 3.0, rug := 0.9) -> StandardMaterial3D:
	var k := [c, nombre, metros, rug]
	if not _colores.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(c.r * 1.32, c.g * 1.32, c.b * 1.32)
		m.albedo_texture = load("res://texturas/%s.png" % nombre)
		m.normal_enabled = true
		m.normal_texture = load("res://texturas/%s_n.png" % nombre)
		m.roughness = rug
		m.uv1_scale = Vector3.ONE / metros
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC if nombre in ["asfalto", "losa", "hierba"] else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_colores[k] = m
	return _colores[k]


## Asfalto y losa mojados: charcos lisos entre zonas secas.
static func mojado(c: Color, nombre: String, metros: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = tex(c, nombre, metros).duplicate()
	m.roughness = 0.62
	m.roughness_texture = load("res://texturas/nubes.png")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.metallic_specular = 0.75
	m.normal_scale = 0.35
	return m


static func _del_modelo(nombre: String, base: Material) -> Material:
	if nombre == "ventana":
		return _ventana()
	var c: Color = base.albedo_color if base is StandardMaterial3D else Color.WHITE
	var m: StandardMaterial3D
	if TEX.has(nombre):
		m = tex(c, TEX[nombre][0], TEX[nombre][1], TEX[nombre][2]).duplicate()
		m.vertex_color_use_as_albedo = nombre in MUROS
	else:
		m = base.duplicate()
		if nombre in ["metal", "cristal"]:
			m.metallic = 0.65
			m.roughness = 0.12 if nombre == "cristal" else 0.38
	return m


static func material(nombre: String, base: Material) -> Material:
	if not _mats.has(nombre):
		_mats[nombre] = _del_modelo(nombre, base)
	return _mats[nombre]


static func pintura(c: Color) -> StandardMaterial3D:
	var k := ["pintura", c]
	if not _colores.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.metallic = 0.3
		m.roughness = 0.2
		_colores[k] = m
	return _colores[k]


## Mancha oscura de contacto: ancla personajes y coches al suelo sin coste de sombras.
static func sombra(ancho: float, largo: float, fuerza := 0.6) -> MeshInstance3D:
	if not _mats.has("_sombra"):
		var s := Shader.new()
		s.code = "shader_type spatial; render_mode unshaded, depth_draw_never, shadows_disabled; uniform float f = 0.6; void fragment(){ vec2 q = (UV - 0.5) * 2.0; float d = pow(pow(abs(q.x), 3.0) + pow(abs(q.y), 3.0), 0.333); ALBEDO = vec3(0.0); ALPHA = (1.0 - smoothstep(0.35, 1.0, d)) * f; }"
		var m := ShaderMaterial.new()
		m.shader = s
		_mats["_sombra"] = m
	var q := PlaneMesh.new()
	q.size = Vector2(ancho, largo)
	q.material = _mats["_sombra"]
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position.y = 0.03
	mi.visibility_range_end = 60.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Luz de los faros pintada en el suelo; vale para todo el tráfico sin luces dinámicas.
static func haz_faros() -> MeshInstance3D:
	if not _mats.has("_haz"):
		var s := Shader.new()
		s.code = "shader_type spatial; render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled; void fragment(){ float y = 1.0 - UV.y; float x = abs(UV.x - 0.5) * 2.0; float a = (1.0 - smoothstep(0.0, 0.3 + y * 0.7, x)) * smoothstep(0.0, 0.3, y) * pow(1.0 - y, 1.1); ALBEDO = vec3(1.0, 0.9, 0.68); ALPHA = a * 0.14; }"
		var m := ShaderMaterial.new()
		m.shader = s
		_mats["_haz"] = m
	var q := PlaneMesh.new()
	q.size = Vector2(7, 15)
	q.material = _mats["_haz"]
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position = Vector3(0, .1, -9.6)
	mi.visibility_range_end = 100.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Caja con coordenadas de textura en metros.
static func malla_caja(t: Vector3, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var u := Vector3.RIGHT if n.x == 0.0 else Vector3.BACK * -signf(n.x)
		if n == Vector3.FORWARD:
			u = Vector3.LEFT
		var v := n.cross(u)
		var tu := absf(u.dot(t)) / 2.0
		var tv := absf(v.dot(t)) / 2.0
		var o := n * absf(n.dot(t)) / 2.0
		for q: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1)]:
			st.set_normal(n)
			st.set_uv(Vector2(q.x * tu, -q.y * tv))
			st.add_vertex(o + u * q.x * tu + v * q.y * tv)
	st.generate_tangents()
	st.set_material(mat)
	return st.commit()


static func color(c: Color, rug := 0.85) -> StandardMaterial3D:
	var k := [c, rug]
	if not _colores.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rug
		_colores[k] = m
	return _colores[k]


static func brillo(c: Color, fuerza := 1.0, alfa := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c.r * fuerza, c.g * fuerza, c.b * fuerza, alfa)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if alfa < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## Reparte las copias en trozos grandes para que la GPU descarte lo que no se ve.
static func repetir_trozos(padre: Node3D, nombre: String, sitios: Array[Transform3D], lado := 168.0) -> void:
	var g := {}
	for s in sitios:
		var k := Vector2i(floori((s.origin.x + 252.0) / lado), floori((s.origin.z + 252.0) / lado))
		if not g.has(k):
			g[k] = [] as Array[Transform3D]
		g[k].append(s)
	for k in g:
		repetir(padre, nombre, g[k])


static func modelo(nombre: String, colores := {}) -> Node3D:
	if not _escenas.has(nombre):
		_escenas[nombre] = load("res://modelos/%s.glb" % nombre)
	var n: Node3D = _escenas[nombre].instantiate()
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if nombre == "coche" or nombre == "persona":
			m.visibility_range_end = 110.0
			m.visibility_range_end_margin = 8.0
		for i in m.mesh.get_surface_count():
			var base := m.mesh.surface_get_material(i)
			var nom := base.resource_name
			m.set_surface_override_material(i, _color_de(nom, colores[nom]) if colores.has(nom) else material(nom, base))
	return n


static func _color_de(nom: String, c: Color) -> Material:
	if nom == "pintura":
		return pintura(c)
	return tex(c, TEX[nom][0], TEX[nom][1], TEX[nom][2]) if TEX.has(nom) else color(c)


## Dibuja muchas copias de un modelo en una sola llamada por superficie.
static func repetir(padre: Node3D, nombre: String, sitios: Array[Transform3D], tintes: Array[Color] = []) -> void:
	if sitios.is_empty():
		return
	var n := modelo(nombre)
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var malla: ArrayMesh = m.mesh.duplicate()
		for i in malla.get_surface_count():
			malla.surface_set_material(i, m.get_surface_override_material(i))
		multiplicar(padre, malla, sitios, m.transform, tintes)
	n.free()


static func multiplicar(padre: Node3D, malla: Mesh, sitios: Array[Transform3D], local := Transform3D.IDENTITY, tintes: Array[Color] = []) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not tintes.is_empty()
	mm.mesh = malla
	mm.instance_count = sitios.size()
	for i in sitios.size():
		mm.set_instance_transform(i, sitios[i] * local)
		if not tintes.is_empty():
			mm.set_instance_color(i, tintes[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	padre.add_child(mi)
	return mi


## Enciende o apaga ventanas, farolas y faros.
static func poner_noche(si: bool) -> void:
	modelo("edificio_a").free()
	modelo("farola").free()
	modelo("coche").free()
	modelo("semaforo").free()
	modelo("edificio_e").free()
	modelo("parada").free()
	(_mats["ventana"] as ShaderMaterial).set_shader_parameter("noche", 1.0 if si else 0.0)
	for k in ["luz", "faro", "piloto", "ambar", "neon", "rojo", "azul"]:
		var m: StandardMaterial3D = _mats[k]
		m.emission_enabled = si or k in ["ambar", "luz"]
		m.emission = m.albedo_color
		m.emission_energy_multiplier = {"luz": 3.0, "faro": 4.0, "piloto": 2.5, "ambar": 2.0, "neon": 3.0}.get(k, 0.6) * (1.0 if si else 0.4)

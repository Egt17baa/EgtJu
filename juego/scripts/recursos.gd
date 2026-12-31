# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Recursos
## Modelos y materiales compartidos. Comparte materiales para reducir cambios de estado en la GPU.

static var _escenas := {}
static var _mats := {}
static var _colores := {}


static func _ventana() -> ShaderMaterial:
	var s := Shader.new()
	s.code = """
shader_type spatial;
uniform float noche = 0.0;
varying flat float h;
void vertex(){ vec3 o = MODEL_MATRIX[3].xyz; h = fract(UV.x + fract(dot(o, vec3(0.137, 0.0, 0.291)))); }
void fragment(){
	float r = h;
	float on = step(0.70, r) * noche * (0.45 + 0.55 * fract(r * 37.0));
	ALBEDO = mix(vec3(0.10,0.15,0.21), vec3(0.02,0.03,0.05), noche);
	ROUGHNESS = 0.18; METALLIC = 0.3;
	EMISSION = mix(vec3(1.0,0.62,0.28), vec3(0.55,0.75,1.0), step(0.93, r)) * on * 0.75;
}"""
	var m := ShaderMaterial.new()
	m.shader = s
	return m


static func material(nombre: String, base: Material) -> Material:
	if not _mats.has(nombre):
		_mats[nombre] = _ventana() if nombre == "ventana" else base.duplicate()
	return _mats[nombre]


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
			m.set_surface_override_material(i, color(colores[nom], 0.3 if nom == "pintura" else 0.85) if colores.has(nom) else material(nom, base))
	return n


## Dibuja muchas copias de un modelo en una sola llamada por superficie.
static func repetir(padre: Node3D, nombre: String, sitios: Array[Transform3D]) -> void:
	if sitios.is_empty():
		return
	var n := modelo(nombre)
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var malla: ArrayMesh = m.mesh.duplicate()
		for i in malla.get_surface_count():
			malla.surface_set_material(i, m.get_surface_override_material(i))
		multiplicar(padre, malla, sitios, m.transform)
	n.free()


static func multiplicar(padre: Node3D, malla: Mesh, sitios: Array[Transform3D], local := Transform3D.IDENTITY) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = malla
	mm.instance_count = sitios.size()
	for i in sitios.size():
		mm.set_instance_transform(i, sitios[i] * local)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	padre.add_child(mi)
	return mi


## Enciende o apaga ventanas, farolas y faros.
static func poner_noche(si: bool) -> void:
	modelo("edificio_a").free()
	modelo("farola").free()
	modelo("coche").free()
	(_mats["ventana"] as ShaderMaterial).set_shader_parameter("noche", 1.0 if si else 0.0)
	for k in ["luz", "faro", "piloto"]:
		var m: StandardMaterial3D = _mats[k]
		m.emission_enabled = si
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 2.5

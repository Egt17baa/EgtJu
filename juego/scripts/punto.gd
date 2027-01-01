# SPDX-License-Identifier: AGPL-3.0-or-later
class_name Punto extends Node3D
## Punto de interacción. Si [member duracion] > 0 hay que mantener pulsado.

signal usado

var texto := ""
var radio := 2.2
var duracion := 0.0
var ilegal := false            ## Hacerlo a la vista de un policía levanta sospechas.
var en_coche := false
var prioridad := 0             ## Con varios al alcance gana el mayor; luego, el más cercano.
var condicion := Callable()
var haz: MeshInstance3D
static var _sh: Shader


static func crear(txt: String, r := 2.2, d := 0.0, c := Color(1, .75, .2)) -> Punto:
	var q := Punto.new()
	q.texto = txt
	q.radio = r
	q.duracion = d
	q.add_to_group("puntos")
	if c.a > 0.0:
		q.haz = MeshInstance3D.new()
		var m := CylinderMesh.new()
		m.top_radius = 0.7
		m.bottom_radius = 0.7
		m.height = 5.0
		m.cap_top = false
		m.cap_bottom = false
		if _sh == null:
			_sh = Shader.new()
			_sh.code = "shader_type spatial; render_mode unshaded, cull_disabled, shadows_disabled, blend_add, depth_draw_never; uniform vec4 c : source_color; void fragment(){ ALBEDO = c.rgb; ALPHA = pow(UV.y * 2.0 < 1.0 ? UV.y * 2.0 : 1.0, 3.0) * (0.35 + 0.1 * sin(TIME * 4.0)); }"
		var mat := ShaderMaterial.new()
		mat.shader = _sh
		mat.set_shader_parameter("c", c)
		m.material = mat
		q.haz.mesh = m
		q.haz.position.y = 2.5
		q.haz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.add_child(q.haz)
	return q


func disponible(jug: Jugador) -> bool:
	return is_visible_in_tree() and (jug.coche == null or en_coche) and (not condicion.is_valid() or condicion.call())


func usar() -> void:
	usado.emit()

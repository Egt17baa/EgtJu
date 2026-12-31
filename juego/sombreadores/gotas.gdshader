// SPDX-License-Identifier: AGPL-3.0-or-later
// Lluvia sin partículas: cada raya envuelve la cámara, cae en el shader y se inclina con el viento.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform, fog_disabled;
#include "clima.gdshaderinc"
uniform float rayo = 0.0;
varying float a;
void vertex(){
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 caja = vec3(26.0, 15.0, 26.0);
	float az = fract(o.x * 3.7);
	vec3 cae = normalize(vec3(viento * 0.42, -1.0, viento * 0.2));
	o += cae * TIME * (17.0 + az * 6.0);
	o = cam + mod(o - cam, caja) - caja * 0.5;
	vec3 lado = normalize(cross(cae, cam - o));
	vec3 w = o + lado * VERTEX.x - cae * VERTEX.y;
	a = smoothstep(0.8, 3.0, distance(o, cam)) * step(0.0, w.y) * step(fract(o.z * 0.0 + az * 13.7), lluvia);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment(){ ALBEDO = vec3(0.62, 0.70, 0.82) * (mix(0.85, 0.42, es_noche) + rayo); ALPHA = a * 0.22 * (1.0 - abs(UV.y - 0.5) * 2.0); }

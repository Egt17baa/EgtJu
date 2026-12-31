// SPDX-License-Identifier: AGPL-3.0-or-later
// Coronas de gotas donde pega la lluvia. Adaptado de Overcast (Alan Fischer, licencia MIT).
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform, fog_disabled;
#include "clima.gdshaderinc"
varying float vive;
varying float edad;
varying float semilla;
void vertex(){
	vec3 o = MODEL_MATRIX[3].xyz;
	float h = fract(o.x * 5.31 + o.z * 2.17);
	float t = TIME / 0.6 + h;
	float ciclo = mod(floor(t), 991.0);
	edad = fract(t) * 0.6 / 0.24;
	semilla = azar12(vec2(ciclo, h * 91.0));
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec2 r = vec2(azar12(o.xz + ciclo), azar12(o.zx + ciclo * 1.7)) * 16.0;
	vec2 xz = cam.xz + mod(r - cam.xz, 16.0) - 8.0;
	vec2 b = abs(mod(xz + 28.0, 56.0) - 28.0);
	vec3 p = vec3(xz.x, max(b.x, b.y) < 22.0 ? 0.075 : 0.005, xz.y);
	vive = step(edad, 1.0) * step(semilla, lluvia) * smoothstep(8.0, 5.0, distance(xz, cam.xz));
	vec3 lado = normalize(cross(vec3(0.0, 1.0, 0.0), cam - p + vec3(0.0001, 0.0, 0.0)));
	vec3 w = p + lado * VERTEX.x + vec3(0.0, VERTEX.y + 0.06, 0.0);
	VERTEX = vive > 0.0 ? (VIEW_MATRIX * vec4(w, 1.0)).xyz : vec3(0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment(){
	vec2 q = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float a = 0.0;
	for (int i = 0; i < 6; i++) {
		float f = float(i);
		float x = (azar12(vec2(f, semilla * 57.0)) * 2.0 - 1.0) * 0.85;
		float v = 1.4 + 1.6 * azar12(vec2(semilla * 31.0, f));
		vec2 c = vec2(x * edad, v * edad - 2.6 * edad * edad);
		a += smoothstep(0.13, 0.03, length((q - c) * vec2(1.0, 0.8)));
	}
	ALBEDO = vec3(0.7, 0.78, 0.9) * mix(0.8, 0.4, es_noche);
	ALPHA = min(a, 1.0) * vive * (1.0 - edad) * 0.55;
}

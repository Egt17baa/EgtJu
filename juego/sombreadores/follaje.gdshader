// SPDX-License-Identifier: AGPL-3.0-or-later
// Copas de los árboles: ramilletes fotografiados que dejan pasar la luz y se mueven con el viento.
// Sin brillo directo y con la normal vuelta hacia la cámara: en GPU de móvil (precisión de 16 bits) una hoja
// vista de canto podía dar un valor no válido y salir negra.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, alpha_to_coverage, specular_disabled;
#include "clima.gdshaderinc"
uniform sampler2D foto : source_color, filter_linear_mipmap_anisotropic;
varying vec3 tono;
varying vec3 nm;
void vertex(){
	float a = azar12(floor(MODEL_MATRIX[3].xz * 3.0));
	tono = mix(vec3(1.0), mix(vec3(1.35, 1.12, 0.62), vec3(0.78, 0.95, 0.72), step(0.35, a)), 0.55 * fract(a * 7.3));
	float f = mod(TIME, 600.0) * (3.0 + viento * 5.0);
	vec3 v = VERTEX;
	nm = NORMAL;
	VERTEX += balanceo(v, mod(TIME, 600.0));
	VERTEX += vec3(sin(f + dot(v, vec3(2.1, 1.3, 2.7))), sin(f * 1.3 + dot(v, vec3(1.7, 2.3, 1.1))) * 0.6, cos(f * 0.9 + dot(v, vec3(2.9, 1.1, 1.9)))) * (0.012 + 0.055 * viento);
}
void fragment(){
	vec4 t = texture(foto, UV);
	float luz = clamp(COLOR.r, 0.35, 1.0);
	vec3 c = clamp(t.rgb * luz * tono * mix(1.55, 1.05, mojado), vec3(0.004), vec3(0.95));
	ALBEDO = c;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(1024.0);
	vec3 n = (VIEW_MATRIX * vec4(nm + vec3(0.0, 0.25, 0.0), 0.0)).xyz;
	n = n / max(length(n), 0.05);
	n += VIEW * (max(0.0, 0.2 - dot(n, VIEW)) + 0.02);
	NORMAL = n / max(length(n), 0.05);
	ROUGHNESS = 0.8;
	SPECULAR = 0.15;
	BACKLIGHT = clamp(t.rgb * tono * vec3(0.75, 0.95, 0.35) * luz, vec3(0.0), vec3(1.0));
}

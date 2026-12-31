// SPDX-License-Identifier: AGPL-3.0-or-later
// Copas de los árboles: ramilletes fotografiados que dejan pasar la luz y se mueven con el viento.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, alpha_to_coverage;
#include "clima.gdshaderinc"
uniform sampler2D foto : source_color, filter_linear_mipmap_anisotropic;
varying vec3 tono;
void vertex(){
	float a = azar12(floor(MODEL_MATRIX[3].xz * 3.0));
	tono = mix(vec3(1.0), mix(vec3(1.35, 1.12, 0.62), vec3(0.78, 0.95, 0.72), step(0.35, a)), 0.55 * fract(a * 7.3));
	float f = TIME * (3.0 + viento * 5.0);
	vec3 v = VERTEX;
	VERTEX += balanceo(v, TIME);
	VERTEX += vec3(sin(f + dot(v, vec3(2.1, 1.3, 2.7))), sin(f * 1.3 + dot(v, vec3(1.7, 2.3, 1.1))) * 0.6, cos(f * 0.9 + dot(v, vec3(2.9, 1.1, 1.9)))) * (0.012 + 0.055 * viento);
}
void fragment(){
	vec4 t = texture(foto, UV);
	ALBEDO = t.rgb * COLOR.rgb * tono * mix(1.55, 1.05, mojado);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(1024.0);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	NORMAL = normalize(NORMAL);
	ROUGHNESS = mix(0.66, 0.52, mojado);
	SPECULAR = 0.22;
	BACKLIGHT = t.rgb * tono * vec3(0.75, 0.95, 0.35) * COLOR.r;
}

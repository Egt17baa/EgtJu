// SPDX-License-Identifier: AGPL-3.0-or-later
// Agua que cae o corre deprisa. UV.y avanza con la corriente, en metros; COLOR.r = espuma.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
#include "clima.gdshaderinc"
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform float rapidez = 5.0;
uniform float cae = 1.0;
void fragment(){
	float t = TIME * rapidez;
	vec2 u = UV;
	float a = texture(ruido, vec2(u.x * 0.16, (u.y - t) * 0.035)).r;
	float b = texture(ruido, vec2(u.x * 0.45 + 0.3, (u.y - t * 1.35) * 0.075)).g;
	float c = texture(ruido, vec2(u.x * 1.1, (u.y - t * 1.7) * 0.16)).b;
	float e = clamp(a * 0.5 + b * 0.45 + c * 0.35 - 0.32, 0.0, 1.0);
	float espuma = smoothstep(0.55 - COLOR.r * 0.5, 0.95 - COLOR.r * 0.45, e + COLOR.r * 0.22);
	ALBEDO = mix(vec3(0.030, 0.062, 0.058), vec3(0.80, 0.86, 0.88), espuma);
	ROUGHNESS = mix(0.08, 0.7, espuma);
	SPECULAR = 0.5;
	float borde = smoothstep(0.0, 0.14, COLOR.g);
	ALPHA = borde * mix(1.0, smoothstep(0.16, 0.42, e + COLOR.r * 0.35), cae);
	BACKLIGHT = vec3(0.3) * espuma * cae;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(b - 0.5, 0.0, c - 0.5, 0.0)).xyz * 0.5);
}

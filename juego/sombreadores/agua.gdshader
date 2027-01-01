// SPDX-License-Identifier: AGPL-3.0-or-later
// Agua de la dársena: oleaje corto con dos capas de ruido y anillos cuando llueve.
shader_type spatial;
render_mode cull_disabled;      // por debajo también se ve
#include "clima.gdshaderinc"
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform float calma = 1.0;      // 1: mar; menos, agua de río o laguna
uniform float verdor = 0.0;
varying vec3 w;
void vertex(){ w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float ola(vec2 p){
	float t = TIME * (0.6 + viento);
	return texture(ruido, p / 9.0 + vec2(t * 0.021, t * 0.013)).r + texture(ruido, p / 4.3 - vec2(t * 0.017, -t * 0.026)).g * 0.6;
}
void fragment(){
	float d = -VERTEX.z;
	float e = 0.12 + d * 0.004;
	float h = ola(w.xz);
	vec2 n = vec2(h - ola(w.xz + vec2(e, 0.0)), h - ola(w.xz + vec2(0.0, e))) / e * (0.16 + viento * 0.22) * calma;
	n *= 1.0 - smoothstep(30.0, 160.0, d) * 0.8;
	if (lluvia > 0.02 && d < 30.0) n += ondas(w.xz, TIME) * 0.22;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(vec3(0.010, 0.024, 0.026), vec3(0.020, 0.036, 0.040), f);
	// playa de Puerto Claro: el fondo clarea el agua y la ola rompe en espuma
	float playa = step(abs(w.z), 149.0) * step(700.0, w.x);
	float hondo = (w.x - 790.5) / 26.0;
	float somero = playa * exp(-max(hondo, 0.0) * 2.6);
	ALBEDO = mix(ALBEDO, mix(vec3(0.03, 0.17, 0.18), vec3(0.30, 0.25, 0.16), smoothstep(0.55, 1.0, somero)), somero * 0.85);
	float borde = w.x - 791.6 - texture(ruido, w.zz / vec2(37.0, 19.0)).r * 2.2;
	float va = fract(TIME * 0.11 + texture(ruido, vec2(w.z / 160.0, 0.3)).g);
	float rompe = exp(-abs(borde - (1.0 - va) * 7.0) * 1.7) * sin(va * 3.14159) + exp(-abs(borde) * 2.6) * 0.8;
	float espuma = playa * clamp(rompe * (0.35 + 1.1 * texture(ruido, w.xz / 2.3).b), 0.0, 1.0);
	ALBEDO = mix(ALBEDO, vec3(0.75, 0.80, 0.82), espuma);
	ALBEDO = mix(ALBEDO, mix(vec3(0.030, 0.050, 0.026), vec3(0.055, 0.075, 0.045), f), verdor);
	ROUGHNESS = espuma * 0.6 + 0.06 + smoothstep(20.0, 200.0, d) * 0.16;
	// a ras de agua el reflejo sería todo cielo claro y el mar desaparecería en blanco
	float ras = smoothstep(0.78, 0.985, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0)) * calma;
	SPECULAR = mix(0.6, 0.17, ras);
	ALBEDO = mix(ALBEDO, vec3(0.018, 0.040, 0.050), ras * 0.8 * (1.0 - espuma) * (1.0 - verdor));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(n.x, 1.0, n.y)), 0.0)).xyz);
}

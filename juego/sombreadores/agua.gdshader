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
// Pendiente del agua: trenes de olas calculados, no sacados de una textura de 8 bits, que dejaba manchas con borde.
vec2 mareja(vec2 p, float d){
	float t = TIME * 0.55 + racha * 0.3;
	vec2 m = texture(ruido, p / 83.0).rg * 9.0 + texture(ruido, p / 29.0).gb * 3.0;      // rompe la repetición
	float alza = 0.5 + 1.0 * viento;
	vec2 g = vec2(0.80, 0.60) * cos(dot(p, vec2(0.80, 0.60)) * 0.62 - t * 1.45 + m.x) * 0.050;
	g += vec2(0.98, -0.20) * cos(dot(p, vec2(0.98, -0.20)) * 1.15 - t * 1.95 + m.y) * 0.055;
	g += vec2(0.42, 0.91) * cos(dot(p, vec2(0.42, 0.91)) * 2.1 - t * 2.6 - m.x) * 0.050 * (1.0 - smoothstep(60.0, 200.0, d));
	g += vec2(-0.55, 0.83) * cos(dot(p, vec2(-0.55, 0.83)) * 3.7 - t * 3.4 + m.y * 1.7) * 0.045 * (1.0 - smoothstep(35.0, 120.0, d));
	g += vec2(0.91, 0.41) * cos(dot(p, vec2(0.91, 0.41)) * 6.3 - t * 4.3 - m.y * 2.1) * 0.040 * (1.0 - smoothstep(18.0, 70.0, d));
	g += vec2(0.16, -0.99) * cos(dot(p, vec2(0.16, -0.99)) * 10.7 - t * 5.4 + m.x * 2.7) * 0.034 * (1.0 - smoothstep(9.0, 38.0, d));
	return g * alza;
}
void fragment(){
	float d = -VERTEX.z;
	vec2 n = mareja(w.xz, d) * mix(0.55, 1.0, step(0.9, calma)) * calma;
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
	ROUGHNESS = espuma * 0.6 + 0.07 + viento * 0.09 * calma + smoothstep(20.0, 200.0, d) * 0.16;
	// a ras de agua el reflejo sería todo cielo claro y el mar desaparecería en blanco
	float ras = smoothstep(0.78, 0.985, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0)) * calma;
	SPECULAR = mix(0.6, 0.17, ras);
	ALBEDO = mix(ALBEDO, vec3(0.018, 0.040, 0.050), ras * 0.8 * (1.0 - espuma) * (1.0 - verdor));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(n.x, 1.0, n.y)), 0.0)).xyz);
}

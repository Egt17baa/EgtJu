// SPDX-License-Identifier: AGPL-3.0-or-later
// Ondas y espuma alrededor de quien nada, con estela por detrás.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
instance uniform float fuerza = 0.0;
instance uniform float marcha = 0.0;
float azar(vec2 p){ return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float ruido(vec2 p){
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(azar(i), azar(i + vec2(1.0, 0.0)), f.x), mix(azar(i + vec2(0.0, 1.0)), azar(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment(){
	vec2 p = (UV - 0.5) * vec2(4.4, 5.6);                 // metros; -y es hacia delante
	float grano = ruido(p * 11.0 + vec2(0.0, -TIME * 2.2 * marcha) + TIME * 0.5) * 0.6 + ruido(p * 27.0 - TIME * 0.8) * 0.4;
	// borde de espuma pegado al cuerpo: redondo si flota, alargado si avanza
	float r = length(p * mix(vec2(1.0), vec2(1.5, 0.62), marcha));
	float cuerpo = exp(-pow((r - 0.42) * 4.5, 2.0));
	float anillos = pow(0.5 + 0.5 * sin(length(p) * 10.0 - TIME * 4.0), 6.0) * exp(-length(p) * 1.1) * 0.55;
	float abre = 0.18 + max(p.y, 0.0) * 0.42;
	float estela = marcha * smoothstep(0.0, 0.5, p.y) * exp(-pow((abs(p.x) - abre) * 5.0, 2.0));
	estela += marcha * smoothstep(0.3, 0.9, p.y) * exp(-p.x * p.x * 9.0) * 0.25;
	float lejos = 1.0 - smoothstep(0.6, 1.0, length((UV - 0.5) * 2.0));
	float e = (cuerpo * 0.9 + estela) * smoothstep(0.42, 0.80, grano) + anillos * 0.45;
	ALBEDO = vec3(0.72, 0.78, 0.80);
	ROUGHNESS = 0.7;
	ALPHA = clamp(e * lejos * fuerza * 0.8, 0.0, 0.7);
}

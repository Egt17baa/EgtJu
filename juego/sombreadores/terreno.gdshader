// SPDX-License-Identifier: AGPL-3.0-or-later
// Valle del Salto: prado, hojarasca, tierra, cantos, roca en las laderas y asfalto, según la máscara pintada en los vértices.
shader_type spatial;
#include "clima.gdshaderinc"
uniform sampler2D prado : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D prado_n : hint_normal, filter_linear_mipmap;
uniform sampler2D hojas : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D tierra : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D cantos : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D cantos_n : hint_normal, filter_linear_mipmap;
uniform sampler2D roca : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D roca_n : hint_normal, filter_linear_mipmap;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 t_prado; uniform vec3 t_hojas; uniform vec3 t_tierra; uniform vec3 t_cantos; uniform vec3 t_roca;
varying vec3 w;
varying vec3 nw;
void vertex(){ w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; nw = NORMAL; }
vec3 girada(sampler2D f, vec2 u, float m){ return mix(texture(f, u).rgb, texture(f, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * u * 0.83 + 0.37).rgb, m); }
void fragment(){
	vec2 p = w.xz;
	vec3 lento = texture(ruido, p / 73.0).rgb;
	vec3 medio = texture(ruido, p / 13.7).rgb;
	vec3 fino = texture(ruido, p / 3.1).rgb;
	float m = smoothstep(0.42, 0.58, medio.g);
	vec4 k = COLOR;
	vec3 c = girada(prado, p / 2.0, m) * t_prado * mix(vec3(0.78, 0.86, 0.7), vec3(1.25, 1.1, 1.0), lento.r);
	vec2 n = texture(prado_n, p / 2.0).rg * 2.0 - 1.0;
	float mezcla = (fino.r - 0.5) * 0.5;
	c = mix(c, girada(hojas, p / 2.0, m) * t_hojas, 0.8 * smoothstep(0.45, 0.85, k.g + mezcla + (medio.b - 0.5) * 0.9));
	c = mix(c, girada(tierra, p / 1.3, m) * t_tierra, smoothstep(0.35, 0.65, k.r + mezcla * 0.7));
	float q = smoothstep(0.3, 0.6, k.b + mezcla * 0.6);
	c = mix(c, girada(cantos, p / 2.0, m) * t_cantos, q);
	n = mix(n, texture(cantos_n, p / 2.0).rg * 2.0 - 1.0, q);
	// roca donde la ladera es fuerte, proyectada de lado
	vec3 a = pow(abs(nw), vec3(4.0)); a /= a.x + a.y + a.z;
	float r = smoothstep(0.80, 0.70, nw.y + mezcla * 0.10);
	if (r > 0.01) {
		// dos escalas giradas y cruzadas por ruido: así no se ve el azulejo
		vec3 f = texture(roca, w.zy / vec2(6.5, -6.5)).rgb * a.x + texture(roca, p / 6.5).rgb * a.y + texture(roca, w.xy / vec2(6.5, -6.5)).rgb * a.z;
		vec2 lar = (abs(nw.x) > abs(nw.z) ? w.zy : w.xy) + (lento.rb - 0.5) * 9.0;
		vec3 g = texture(roca, lar.yx / vec2(17.0, 23.0) + 0.31).rgb;
		float cruce = smoothstep(0.35, 0.65, texture(ruido, lar / 31.0).g);
		f = mix(f, g, 0.25 + cruce * 0.6);
		f *= t_roca;
		f = mix(vec3(dot(f, vec3(0.5, 0.4, 0.1))) * vec3(1.06, 1.0, 0.90), f, 0.25);   // la foto mezcla vetas azules y ocres
		c = mix(c, f * mix(0.65, 1.2, medio.r) * mix(vec3(1.0), vec3(0.72, 0.86, 0.62), smoothstep(0.55, 0.9, nw.y + lento.g * 0.35)), r);
		vec2 b = (texture(roca_n, w.zy / vec2(4.5, -4.5)).rg * a.x + texture(roca_n, p / 4.5).rg * a.y + texture(roca_n, w.xy / vec2(4.5, -4.5)).rg * a.z) * 2.0 - 1.0;
		n = mix(n, b * 1.6, r);
	}
	float s = smoothstep(0.42, 0.58, k.a + mezcla * 0.25);
	c = mix(c, girada(cantos, p / 0.9, m) * t_cantos * 0.8, s);
	c *= mix(0.80, 1.16, medio.b);
	// orilla húmeda y fondo del agua
	float agua = max(mojado * 0.9, smoothstep(0.34, 0.06, w.y) * step(w.y, 0.5) * step(w.x, -262.0) * q);
	c *= mix(1.0, 0.55, agua);
	ALBEDO = c;
	ROUGHNESS = mix(0.92, 0.45, agua);
	SPECULAR = mix(0.25, 0.5, agua);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(nw + vec3(n.x, 0.0, -n.y) * 0.75), 0.0)).xyz);
}

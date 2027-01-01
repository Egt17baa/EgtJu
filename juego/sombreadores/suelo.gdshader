// SPDX-License-Identifier: AGPL-3.0-or-later
// Suelos fotografiados con desgaste: baches, parches, rodadas, manchas, y agua cuando llueve.
shader_type spatial;
#include "clima.gdshaderinc"
uniform sampler2D foto : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relieve : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D datos : hint_default_white, filter_linear_mipmap;
uniform sampler2D foto2 : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relieve2 : hint_normal, filter_linear_mipmap;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 tinte = vec3(1.0);
uniform vec3 tinte2 = vec3(1.0);
uniform float metros = 2.0;
uniform float metros2 = 2.0;
uniform float roto = 0.0;       // fracción del suelo que enseña la segunda foto
uniform float girar = 0.0;      // 1: mezcla la foto girada para que no se vea repetida
uniform float via = 0.0;        // 1: calzadas de la ciudad (rodadas, parches, cuneta)
uniform float charcos = 1.0;
uniform float brillo_mojado = 1.0;    // la hierba casi no brilla al mojarse
uniform float contraste = 1.0;
uniform float zocalo = 0.0;     // aceras: sombra de contacto junto a las fachadas y en los callejones
varying vec3 w;
varying vec3 nw;
float cuad(float x) { return x * x; }
void vertex(){ w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; nw = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; }
void fragment(){
	//FOSA
	vec2 p = nw.y > 0.5 ? w.xz : vec2(w.x + w.z, -w.y);
	vec2 u = p / metros;
	vec3 lento = texture(ruido, p / 61.0).rgb;
	vec3 medio = texture(ruido, p / 13.7).rgb;
	vec3 fino = texture(ruido, p / 3.1).rgb;
	vec3 c = texture(foto, u).rgb;
	vec2 n = texture(relieve, u).rg * 2.0 - 1.0;
	vec2 d = texture(datos, u).rg;
	if (girar > 0.5) {
		vec2 v = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * u * 0.83 + 0.37;
		float m = smoothstep(0.42, 0.58, medio.g);
		c = mix(c, texture(foto, v).rgb, m);
		n = mix(n, (texture(relieve, v).rg * 2.0 - 1.0) * mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)), m);
	}
	c = pow(c, vec3(contraste)) * tinte;
	// zonas agrietadas o de tierra
	float g = smoothstep(1.0 - roto, 1.0 - roto + 0.10, lento.g * 0.62 + medio.r * 0.38 + (fino.r - 0.5) * 0.10) * step(0.001, roto);
	c = mix(c, texture(foto2, p / metros2).rgb * tinte2, g);
	n = mix(n, texture(relieve2, p / metros2).rg * 2.0 - 1.0, g);
	// el sol, la suciedad y los años no son uniformes
	c *= mix(0.72, 1.24, lento.r) * mix(0.84, 1.14, medio.b);
	c = mix(c, c * vec3(0.52, 0.49, 0.46), smoothstep(0.80, 1.0, fino.g * 0.55 + medio.g * 0.45) * 0.45);
	float rug = clamp(d.g * 0.55 + 0.42, 0.0, 1.0);
	float bajo = 0.0;
	if (via > 0.5) {
		vec2 e = abs(mod(w.xz, 56.0) - 28.0);          // distancia a los ejes de las calles
		float eje = min(e.x, e.y);
		float recto = smoothstep(6.0, 9.0, max(e.x, e.y));
		float rod = exp(-cuad((eje - 2.2) / 0.34)) + exp(-cuad((eje - 3.8) / 0.34));
		c *= 1.0 - rod * recto * 0.17 * (0.4 + medio.r);
		rug -= rod * recto * 0.10;
		c *= 1.0 - exp(-cuad((eje - 3.0) / 0.38)) * recto * smoothstep(0.45, 0.9, medio.g) * 0.42;   // aceite
		float cuneta = smoothstep(4.9, 5.95, eje) * recto;
		c = mix(c, c * vec3(0.66, 0.60, 0.52), cuneta * (0.4 + 0.6 * fino.r));
		bajo = cuneta * 0.22 + rod * recto * 0.05;
		// parches de reparación
		vec2 q = w.xz / vec2(8.7, 7.3); vec2 k = floor(q);
		if (azar12(k + 4.7) < 0.17 && eje < 5.6) {
			vec2 t = vec2(azar12(k + 1.3), azar12(k + 9.1)) * 0.26 + 0.12;
			vec2 b = abs(fract(q) - 0.5) - t;
			float x = max(b.x * 8.7, b.y * 7.3) + (fino.r - 0.5) * 0.10;
			c *= mix(1.0, 0.62 + 0.2 * azar12(k), smoothstep(0.02, -0.02, x));
			c *= 1.0 - 0.5 * smoothstep(0.05, 0.0, abs(x));
		}
	}
	if (zocalo > 0.0) {
		vec2 e = abs(mod(w.xz + 28.0, 56.0) - 28.0);
		float m = max(e.x, e.y) - 17.0;
		c *= 1.0 - zocalo * (m < 0.0 ? 0.62 : 0.85 * exp(-m / 0.42) + 0.16 * exp(-m / 2.2));
	}
	// agua: el poro se oscurece y pierde relieve; en lo hondo se forma charco
	float lejos = smoothstep(14.0, 40.0, -VERTEX.z);
	float agua = 0.0;
	if (mojado > 0.01 && nw.y > 0.5) {
		float nivel = 1.0 - mojado * charcos * 0.40;
		agua = smoothstep(nivel, nivel + 0.11, medio.r * 0.55 + lento.b * 0.45 + bajo + (fino.b - 0.5) * 0.06);
	}
	c *= mix(1.0, 0.46, mojado * (1.0 - agua * 0.35)) * mix(1.0, 0.74, agua);
	rug = mix(rug, mix(0.42, 0.24, fino.r), mojado * 0.92 * mix(0.25, 1.0, max(brillo_mojado, agua)));
	rug = mix(rug, 0.035 + lejos * 0.05, agua);
	n *= mix(1.0, 0.45, mojado) * (1.0 - agua);
	if (agua > 0.05 && lluvia > 0.02) n += ondas(w.xz, TIME) * 0.17 * agua * (1.0 - lejos);
	ALBEDO = c;
	ROUGHNESS = rug;
	SPECULAR = mix(0.35, mix(0.18, 0.55, max(brillo_mojado, agua)), mojado);
	AO = mix(d.r, 1.0, agua);
	AO_LIGHT_AFFECT = 0.35;
	if (nw.y > 0.5) NORMAL = normalize((VIEW_MATRIX * vec4(n.x, sqrt(max(1.0 - dot(n, n), 0.05)), -n.y, 0.0)).xyz);
}

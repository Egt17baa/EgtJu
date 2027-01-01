// SPDX-License-Identifier: AGPL-3.0-or-later
// Fachadas: foto a tamaño real, chorretones, zócalo sucio y piedra que se oscurece al mojarse.
shader_type spatial;
#include "clima.gdshaderinc"
uniform sampler2D foto : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relieve : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D datos : hint_default_white, filter_linear_mipmap;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 tinte = vec3(1.0);
uniform float metros = 2.0;
varying vec3 w;
void vertex(){ w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	vec2 u = UV / metros;
	vec2 d = texture(datos, u).rg;
	float s = w.x + w.z;
	vec3 r1 = texture(ruido, vec2(s / 47.0, w.y / 39.0)).rgb;
	float chorro = texture(ruido, vec2(s / 6.3, w.y / 71.0)).g;
	vec3 c = texture(foto, u).rgb * tinte * COLOR.rgb;
	c *= mix(0.80, 1.13, r1.r);
	c = mix(c, c * vec3(0.55, 0.52, 0.48), smoothstep(0.62, 0.98, chorro) * (0.35 + 0.4 * r1.b));
	c = mix(c, c * vec3(0.50, 0.47, 0.43), (1.0 - smoothstep(0.1, 2.3, w.y - r1.g * 1.6)) * 0.7);
	c *= mix(0.60, 1.0, smoothstep(0.0, 0.8, w.y));        // luz que se pierde junto al suelo
	float agua = mojado * smoothstep(0.25, 0.75, chorro * 0.6 + r1.b * 0.4 + 0.15);
	ALBEDO = c * mix(1.0, 0.60, agua);
	ROUGHNESS = mix(d.g, 0.38, agua * 0.8);
	SPECULAR = 0.4;
	NORMAL_MAP = texture(relieve, u).rgb;
	AO = d.r;
	AO_LIGHT_AFFECT = 0.4;
}

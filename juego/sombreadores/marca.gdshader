// SPDX-License-Identifier: AGPL-3.0-or-later
// Pintura de la calzada, gastada por los coches y brillante cuando está mojada.
shader_type spatial;
#include "clima.gdshaderinc"
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying vec3 w;
void vertex(){ w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	vec3 a = texture(ruido, w.xz / 1.9).rgb;
	vec3 b = texture(ruido, w.xz / 17.0).rgb;
	if (a.b * 0.6 + a.r * 0.4 > 1.02 - b.g * 0.62) discard;
	ALBEDO = vec3(0.50, 0.50, 0.47) * mix(0.62, 1.05, a.g) * mix(1.0, 0.62, mojado);
	ROUGHNESS = mix(0.8, 0.22, mojado);
	SPECULAR = 0.4;
}

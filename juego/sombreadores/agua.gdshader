// SPDX-License-Identifier: AGPL-3.0-or-later
// Agua de la dársena: oleaje corto con dos capas de ruido y anillos cuando llueve.
shader_type spatial;
#include "clima.gdshaderinc"
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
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
	vec2 n = vec2(h - ola(w.xz + vec2(e, 0.0)), h - ola(w.xz + vec2(0.0, e))) / e * (0.16 + viento * 0.22);
	n *= 1.0 - smoothstep(30.0, 160.0, d) * 0.8;
	if (lluvia > 0.02 && d < 30.0) n += ondas(w.xz, TIME) * 0.22;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(vec3(0.010, 0.024, 0.026), vec3(0.020, 0.036, 0.040), f);
	ROUGHNESS = 0.06 + smoothstep(20.0, 200.0, d) * 0.16;
	SPECULAR = 0.6;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(n.x, 1.0, n.y)), 0.0)).xyz);
}

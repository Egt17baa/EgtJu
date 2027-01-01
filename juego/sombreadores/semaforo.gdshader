// SPDX-License-Identifier: AGPL-3.0-or-later
// Cara de un semáforo. La fase sale de la posición del cruce, igual que en Ciudad.fase().
shader_type spatial;
uniform float reloj = 0.0;
varying flat float t;
void vertex(){
	vec2 k = floor(MODEL_MATRIX[3].xz / 56.0 + 4.5 + 0.5);
	bool eje_x = abs(MODEL_MATRIX[2].x) > 0.5;
	t = mod(reloj + mod(k.x + k.y, 2.0) * 13.0 + (eje_x ? 13.0 : 0.0), 26.0);
}
void fragment(){
	vec2 p = (UV - 0.5) * vec2(0.28, 0.9);
	vec3 c = vec3(0.008);
	float on = 0.0;
	for (int k = 0; k < 3; k++) {
		float d = length(p - vec2(0.0, float(k - 1) * 0.3));
		bool si = k == 0 ? t >= 12.5 : (k == 1 ? t >= 10.0 && t < 12.5 : t < 10.0);
		vec3 q = k == 0 ? vec3(1.0, 0.05, 0.02) : (k == 1 ? vec3(1.0, 0.45, 0.03) : vec3(0.05, 1.0, 0.38));
		float m = smoothstep(0.1, 0.088, d);
		c += m * q * (si ? 2.6 * (1.15 - d * 5.0) : 0.03);
	}
	ALBEDO = vec3(0.01);
	EMISSION = c;
	ROUGHNESS = 0.35;
}

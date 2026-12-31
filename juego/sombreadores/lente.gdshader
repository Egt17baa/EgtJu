// SPDX-License-Identifier: AGPL-3.0-or-later
// Agua en el objetivo: gotas quietas y otras que resbalan, deformando lo que hay detrás.
// Adaptado de Godot-Experiments (PelvisBass, licencia MIT; ver CREDITOS.md).
shader_type canvas_item;
uniform sampler2D pantalla : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float cantidad : hint_range(0.0, 1.0) = 0.0;
vec3 h3(vec2 p){ vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yxz + 33.33); return fract((q.xxy + q.yzz) * q.zyx); }
vec3 perlas(vec2 uv, float celdas, float s, float t){
	vec2 g = uv * celdas;
	vec3 h = h3(floor(g) + s);
	float vida = fract(t * (0.05 + 0.06 * h.z) + h.x);
	vec2 a = fract(g) - 0.5 - (h.xy - 0.5) * 0.6;
	float r = 0.07 + 0.15 * h.z * h.y;
	float si = step(h.z, cantidad * 0.30) * smoothstep(0.0, 0.03, vida) * smoothstep(1.0, 0.6, vida);
	float c = smoothstep(1.0, 0.75, length(a * vec2(1.0, 0.88 + 0.2 * h.x)) / r) * si;
	return vec3(a / r * c, c);
}
vec3 regueros(vec2 uv, float t){
	vec2 g = uv * vec2(13.0, 2.2);
	float col = floor(g.x);
	vec3 h = h3(vec2(col, 71.0));
	g.y -= t * (0.10 + 0.22 * h.x) + h.y * 7.0;
	vec3 k = h3(vec2(col, floor(g.y) + 13.0));
	float y = fract(g.y);
	vec2 a = vec2(fract(g.x) - 0.5 - 0.18 * sin(uv.y * 19.0 + h.z * 40.0) * (0.4 + h.x), (y - 0.72) * 5.9);
	float si = step(k.x, cantidad * 0.18);
	float cab = smoothstep(1.0, 0.7, length(a) / 0.14) * si;
	float cola = smoothstep(0.07, 0.02, abs(a.x)) * smoothstep(0.1, 0.65, y) * step(y, 0.72) * si * 0.4;
	return vec3(a / 0.14 * cab + vec2(a.x * 6.0 * cola, 0.0), max(cab, cola));
}
void fragment(){
	float ratio = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 uv = vec2(SCREEN_UV.x * ratio, SCREEN_UV.y);
	float t = mod(TIME, 4000.0);
	vec3 d = perlas(uv, 9.0, 1.0, t);
	d += perlas(uv + 3.7, 19.0, 9.0, t) * (1.0 - d.z);
	d += regueros(uv, t) * (1.0 - d.z);
	if (d.z < 0.01) discard;
	vec3 c = textureLod(pantalla, SCREEN_UV - d.xy * vec2(1.0 / ratio, 1.0) * 0.06, 1.6).rgb;
	c *= 1.0 - 0.28 * smoothstep(0.55, 1.0, length(d.xy)) * smoothstep(-0.2, 0.7, -d.y);
	COLOR = vec4(c, clamp(d.z * 1.2, 0.0, 1.0) * 0.85);
}
